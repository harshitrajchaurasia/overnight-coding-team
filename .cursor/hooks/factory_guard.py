#!/usr/bin/env python3
"""Factory quality guard for Cursor workers (owner request 2026-11-28: Cursor's laziness and context compression must not cost quality).

Two modes, one list of shortcut patterns:
  hook mode (stdin JSON from Cursor, see .cursor/hooks.json):
    - logs every hook event (incl. preCompact = a context summary) to .factory/events.jsonl, so the runner and reviewer can see compression;
    - preToolUse on a file write: refuses edits that ADD a shortcut (ellipsis "rest of code" comments, TODO, any, ts-ignore, .only, ...).
  scan mode:  factory_guard.py --scan <base-ref>   (run by factory/gate.sh)
    - scans the added lines of `git diff <base-ref>` plus untracked files for the same patterns (catches writes made through the shell).
Verified 2026-11-28 with CLI 2026.11.22: preToolUse/postToolUse/afterFileEdit/beforeShellExecution/sessionStart/sessionEnd fire in
headless `agent -p`; a preToolUse deny blocks the write and the agent sees agent_message. `stop` and `afterAgentResponse` do NOT fire in -p.
"""
import json
import os
import re
import subprocess
import sys
import time

CODE_EXT = (".ts", ".tsx", ".js", ".jsx", ".mjs", ".cjs", ".css", ".sql")
COMMENT = r"(//|/\*|\{/\*|^\s*\*|<!--)"
PATTERNS = [
    (re.compile(COMMENT + r"\s*(\.\.\.|…)"), "an ellipsis comment standing in for code"),
    (
        # Only when the comment STARTS with the phrase ("// rest of the component", "{/* existing fields */}"), not prose that mentions it.
        re.compile(
            COMMENT + r"\s*(\.\.\.\s*|…\s*)?(keep (the )?)?(existing|remaining|rest of( the)?|same as (before|above)|unchanged|other)\s+"
            r"(code|logic|implementation|fields|props|methods|cases|tests|handlers|imports|styles|file|component|functions?)\b",
            re.I,
        ),
        "a comment that points at code instead of writing it",
    ),
    (re.compile(r"\b(TODO|FIXME|XXX|HACK)\b"), "a TODO/FIXME left for later"),
    (re.compile(r"@ts-(ignore|nocheck)|@ts-expect-error\s*(\*/)?\s*$"), "a TypeScript error suppression without a written reason"),
    (re.compile(r"eslint-disable(?!.*--\s*\S.{9,})"), "a lint suppression without a written reason (`-- why`)"),
    (re.compile(r"\bas any\b|:\s*any(\s*[;,)=\]>|{}]|\s*$)|<any>|\bany\[\]"), "an `any` type (use real types or `unknown` + narrowing)"),
    (re.compile(r"\b(test|it|describe)\.only\("), "a focused test (.only)"),
    (re.compile(r"\b(test|it|describe)\.(skip|fixme)\(\s*['\"`]"), "an unconditionally skipped test"),
    (
        re.compile(r"\b(not (yet )?implemented|implement (this |it )?later|placeholder (implementation|logic|data)|stub(bed)? (implementation|out|for now))\b", re.I),
        "an unimplemented stub",
    ),
    (re.compile(r"lorem ipsum", re.I), "lorem ipsum filler"),
]
WRITE_TOOLS = {"Write", "StrReplace", "Edit", "MultiEdit", "ApplyPatch", "EditNotebook", "Delete"}


def hits(text):
    out = []
    for line in text.splitlines():
        for rx, why in PATTERNS:
            if rx.search(line):
                out.append((why, line.strip()[:160]))
    return out


def count(text):
    c = {}
    for why, _ in hits(text):
        c[why] = c.get(why, 0) + 1
    return c


def root_of(payload):
    roots = payload.get("workspace_roots") or []
    return roots[0] if roots else os.getcwd()


def log_event(payload):
    root = root_of(payload)
    d = os.path.join(root, ".factory")
    try:
        os.makedirs(d, exist_ok=True)
        keep = {k: payload[k] for k in payload if k not in ("user_email", "tool_output", "edits", "tool_input", "messages_to_compact")}
        ti = payload.get("tool_input") or {}
        if isinstance(ti, dict) and ti.get("file_path"):
            keep["file_path"] = ti["file_path"]
        keep["t"] = int(time.time())
        with open(os.path.join(d, "events.jsonl"), "a") as f:
            f.write(json.dumps(keep) + "\n")
    except OSError:
        pass


def new_and_old(payload):
    ti = payload.get("tool_input") or {}
    if not isinstance(ti, dict):
        return "", "", ""
    path = ti.get("file_path") or ti.get("path") or ti.get("target_file") or ""
    new, old = [], []
    for k in ("content", "contents", "new_string", "new_str", "code_edit", "patch"):
        if isinstance(ti.get(k), str):
            new.append(ti[k])
    for k in ("old_string", "old_str"):
        if isinstance(ti.get(k), str):
            old.append(ti[k])
    for e in ti.get("edits") or []:
        if isinstance(e, dict):
            new.append(e.get("new_string") or e.get("new_str") or "")
            old.append(e.get("old_string") or e.get("old_str") or "")
    if ti.get("content") is not None and not old and path and os.path.isfile(path):
        try:
            old.append(open(path, encoding="utf-8", errors="replace").read())  # a full rewrite: compare with the file on disk
        except OSError:
            pass
    return path, "\n".join(new), "\n".join(old)


def hook():
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        print("{}")
        return 0
    log_event(payload)
    if payload.get("hook_event_name") != "preToolUse" or payload.get("tool_name") not in WRITE_TOOLS:
        print("{}")
        return 0
    path, new, old = new_and_old(payload)
    if not path.endswith(CODE_EXT) or "/node_modules/" in path:
        print(json.dumps({"permission": "allow"}))
        return 0
    before = count(old)
    added = [(why, line) for why, line in hits(new) if count(new).get(why, 0) > before.get(why, 0)]
    if not added:
        print(json.dumps({"permission": "allow"}))
        return 0
    why, line = added[0]
    msg = (
        f"Factory quality guard refused this edit to {os.path.basename(path)}: it adds {why} (`{line}`). "
        "Write the complete, real code: every line that belongs in the file, real types, no suppressions, no skipped or focused tests, "
        "no notes about work left for later. Re-read the task spec if you are unsure what the code must do."
    )
    log_event({**payload, "hook_event_name": "guardBlocked", "reason": why})
    print(json.dumps({"permission": "deny", "user_message": msg, "agent_message": msg}))
    return 2


def scan(base):
    files = subprocess.run(["git", "diff", "--name-only", base, "--", "."], capture_output=True, text=True).stdout.split()
    files += subprocess.run(["git", "ls-files", "--others", "--exclude-standard"], capture_output=True, text=True).stdout.split()
    problems = []
    for f in sorted(set(files)):
        if not f.endswith(CODE_EXT) or "/node_modules/" in f or "/db/migrations/" in f or not os.path.isfile(f):
            continue
        tracked = subprocess.run(["git", "cat-file", "-e", f"{base}:{f}"], capture_output=True).returncode == 0
        old = subprocess.run(["git", "show", f"{base}:{f}"], capture_output=True, text=True).stdout if tracked else ""
        new = open(f, encoding="utf-8", errors="replace").read()
        before = count(old)
        now = count(new)
        for why, n in now.items():
            if n > before.get(why, 0):
                lines = [line for w, line in hits(new) if w == why][-1 * (n - before.get(why, 0)) :]
                for line in lines:
                    problems.append(f"- `{f}`: {why}: `{line}`")
    print("\n".join(problems))
    return 1 if problems else 0


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "--scan":
        sys.exit(scan(sys.argv[2]))
    sys.exit(hook())
