#!/usr/bin/env bash
# Usage: factory/run-task.sh <task-id> <model>   e.g. R3-studio-pages auto   (spec: factory/tasks/<task-id>.md)
# Runs ONE task headless in a throwaway git worktree with its own sandbox (factory/sandbox.sh). Never touches the main tree,
# staging or production; never deploys. NO_SANDBOX=1 skips the sandbox (pure-logic tasks). TIME_CAP_SEC caps all passes together.
#
# Quality harness (docs/FACTORY.md §3): Cursor summarises long chats lossily and workers like to stop early, so
#  - each pass is a FRESH Cursor session: a summarised chat is never carried into the next round;
#  - the whole spec is pasted into the prompt (the latest user message survives a summary word for word);
#  - .cursor/rules/factory-quality.mdc is always on; .cursor/hooks.json refuses shortcut edits and logs every summary (preCompact);
#  - factory/gate.sh, not the worker, decides "done" (CI, the changed E2E specs, a shortcut scan, the Done-when checklist);
#    a failed gate starts another fresh pass with the verifier's report, up to MAX_PASSES, inside the time cap;
#  - then an independent reviewer (CRITIC_MODEL, read-only ask mode, different model family) checks the diff against the spec;
#    "VERDICT: INCOMPLETE" also starts another pass. CRITIC=0 turns it off.
set -euo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
snapshot_self "$@"
id="${1:?task id}"; model="${2:-$WORKER_MODEL_DEFAULT}"
root="$PROJECT_ROOT"; spec="factory/tasks/${id}.md"
[ -f "$root/$spec" ] || { echo "no spec $spec"; exit 1; }
cap="${TIME_CAP_SEC:-600}"; max_passes="${MAX_PASSES:-$([ "$model" = auto ] && echo 4 || echo 3)}"; critic="${CRITIC:-1}"
stamp=$(date +%s); wt="$FACTORY_WT_DIR/${id}-${stamp}"
echo "pid: $$"   # autopilot.sh uses this to tell a crashed runner from a running one
git -C "$root" worktree add -q -b "factory/${id}-${stamp}" "$wt" HEAD
echo "worktree: $wt"
cd "$wt"; mkdir -p .factory
[ -x "$root/factory/project/worktree-setup.sh" ] && bash "$root/factory/project/worktree-setup.sh" "$wt"

sandbox=""; slot=""; port=""
if [ "${NO_SANDBOX:-0}" != 1 ]; then
  for s in $(seq 1 "$FACTORY_SLOTS"); do [ -f "$SLOTS/$s" ] || { slot=$s; break; }; done
  [ -n "$slot" ] || { echo "all $FACTORY_SLOTS sandbox slots busy: review and run 'factory/sandbox.sh down <wt> <slot>' first"; echo "elapsed: 0s"; exit 4; }
  bash "$root/factory/sandbox.sh" up "$wt" "$slot"; port="${SANDBOX_PORT_PREFIX}${slot}0"
  sandbox="You have a private sandbox: read .sandbox/README.md. Look at EVERY page you created or changed the way it describes (screenshots on desktop and phone, accessibility check) and fix every problem it reports. Run the E2E tests you add against your sandbox. Report the final check output in your results file."
fi

res="factory/results/${id}-${model}.md"
method="WORKING METHOD (all of it, in order):
1. Before writing code, create ${res} from factory/results/TEMPLATE.md and fill its '## Done-when checklist': one '- [ ]' line per requirement in the spec's Goal, Done when and Acceptance (split compound requirements so each line is one checkable thing). This file is your memory: whenever your context has been summarized, re-read the spec file and this results file before doing anything else.
2. Read every file under 'Context files to read' in full before changing code.
3. Work through the checklist one item at a time. Tick an item ('- [x]') only after verifying it, and add ' — evidence: <command and result | test name | screenshot path>' on that line.
4. Follow .cursor/rules/factory-quality.mdc (always on). Complete code only; the edit hook refuses shortcuts.
5. ${sandbox}
6. Finish with: ${FORMAT_HINT:-your formatter on changed files}, 'cd ${APP_DIR} && ${CI_CMD}' (read all of it), your E2E specs on the sandbox, then re-read the spec line by line against your diff.
After you stop, an independent verifier re-runs the checks and your E2E specs, scans the diff for shortcuts and reads the checklist. Anything unfinished comes back to you in a new session, so stopping early saves nothing."

summarize_pass() { # <jsonl>: one line of stats for the log (tokens, tool calls), plus the final text and any non-JSON (error) lines
  python3 - "$1" <<'PY'
import json, sys
tools = 0; usage = {}; text = ""; raw = []
for line in open(sys.argv[1], errors="replace"):
    try: o = json.loads(line)
    except ValueError:
        if line.strip(): raw.append(line.strip()[:300])
        continue
    if o.get("type") == "tool_call" and o.get("subtype") == "started": tools += 1
    if o.get("type") == "result":
        usage = o.get("usage") or {}; text = o.get("result") or ""
        if o.get("is_error"): raw.append("result error: " + str(text)[:300])
print(f"stats: tool calls {tools}; tokens in {usage.get('inputTokens',0)} out {usage.get('outputTokens',0)} cache-read {usage.get('cacheReadTokens',0)} cache-write {usage.get('cacheWriteTokens',0)}")
for r in raw[-5:]: print(r)
print("--- final message ---"); print(text[-3000:])
PY
}

set +e   # from here on a grep that finds nothing must not end the run
cnt() { local n; n="$(grep -c "$1" .factory/events.jsonl 2>/dev/null)"; echo "${n:-0}"; }
mig_exclude=""; [ -n "${MIGRATIONS_GLOB:-}" ] && mig_exclude=":!$(app_path "$(dirname "$MIGRATIONS_GLOB")")/meta"
start=$(date +%s); pass=0; verdict="not run"; feedback=""; gate=""
while [ "$pass" -lt "$max_passes" ]; do
  pass=$((pass + 1)); left=$(( cap - ($(date +%s) - start) ))
  # Keep ~8 min for the verifier; a pass shorter than 10 min is not worth starting.
  [ "$pass" -gt 1 ] && [ "$left" -lt 1080 ] && { echo "pass $pass skipped: only ${left}s of the time cap left"; pass=$((pass - 1)); break; }
  budget=$(( left - 480 )); [ "$budget" -lt 300 ] && budget=300
  if [ "$pass" = 1 ]; then
    prompt="You are a factory worker on task ${id}. The full spec is below (also in ${spec}). Do exactly that.

${method}

===== TASK SPEC (${spec}) =====
$(cat "$spec")
===== END OF SPEC ====="
  else
    prompt="You are a factory worker CONTINUING task ${id} in a new session; earlier sessions already did part of the work in this worktree. First: read ${spec}, your results file ${res}, and run 'git status' and 'git diff HEAD --stat' to see what exists. Then fix EVERY problem below, keep the checklist honest, and finish as in the working method. Do not start over and do not undo working parts.

===== PROBLEMS FOUND AFTER THE LAST SESSION (fix all) =====
${feedback}
===== END OF PROBLEMS =====

${method}

===== TASK SPEC (${spec}) =====
$(cat "$spec")
===== END OF SPEC ====="
  fi
  pass_model="$model"
  [ "$model" = auto ] && [ "$pass" -gt 1 ] && [ "$pass" -eq "$max_passes" ] && pass_model="$ESCALATE_MODEL"   # last try: a stronger model
  echo "=== pass $pass ($(date -u +%T), budget ${budget}s, model $pass_model) ==="
  timeout "$budget" agent -p --force --trust --model "$pass_model" --output-format stream-json "$prompt" >".factory/pass-$pass.jsonl" 2>&1 \
    || echo "agent exited non-zero (time budget ${budget}s?)"
  summarize_pass ".factory/pass-$pass.jsonl"
  # A Cursor usage limit: stop at once (no verifier) so the dispatcher sees a short run, re-queues it and pauses.
  if [ "$(grep -c '"tool_call"' ".factory/pass-$pass.jsonl")" -lt 4 ] && grep -qiE "$LIMIT_RE" ".factory/pass-$pass.jsonl"; then
    echo "Cursor usage limit hit in pass $pass"; echo "elapsed: $(( $(date +%s) - start ))s"; exit 0
  fi
  echo "=== verifier, pass $pass ==="
  if bash "$root/factory/gate.sh" "$wt" "$id" "$model" "$pass" "$port"; then
    gate="PASS"
    if [ "$critic" = 1 ]; then
      git diff HEAD -- . ${mig_exclude:+"$mig_exclude"} >".factory/diff-$pass.patch"
      for f in $(git ls-files --others --exclude-standard | grep -vE '^\.factory/|^\.sandbox/'); do git diff --no-index /dev/null "$f" >>".factory/diff-$pass.patch" || true; done
      echo "=== independent review ($CRITIC_MODEL, read-only), pass $pass ==="
      timeout 900 agent -p --trust --mode ask --model "$CRITIC_MODEL" --output-format text \
"You are a strict, skeptical code reviewer for task ${id}. Do not edit anything. Read ${spec} in full, then .factory/diff-${pass}.patch (the complete change), and open any repository file you need to judge it.
Already verified by the factory's own verifier, which ran the commands itself (do NOT mark these NOT MET for lack of evidence; trust this report):
$(cat ".factory/gate-$pass.md")
The results file factory/results/${id}-*.md and the .factory/ folder are REQUIRED factory outputs, never scope violations.
1. For EVERY requirement in the spec's Goal, Done when and Acceptance that is about the code, tests or behaviour: one line 'MET' or 'NOT MET' with file:line evidence. Half-done counts as NOT MET.
2. List real gaps only: stubs or hard-coded data, missing states (loading, empty, error, signed out, no permission, phone), missing server-side access checks or validation, logic without tests, tests that would still pass without the new code, invented facts in copy, changes to source files outside 'Allowed to change'.
3. Do not praise. Do not list style nits or things the spec puts out of scope.
End with exactly one line: 'VERDICT: COMPLETE' (every requirement MET, no real gap) or 'VERDICT: INCOMPLETE'." >".factory/critic-$pass.md" 2>&1 || true
      tail -60 ".factory/critic-$pass.md"
      if grep -q "VERDICT: INCOMPLETE" ".factory/critic-$pass.md"; then
        verdict="INCOMPLETE (pass $pass)"
        feedback="An independent reviewer found these gaps:
$(grep -vE '^\s*$' ".factory/critic-$pass.md" | grep -E 'NOT MET|^- |^[0-9]+\.|VERDICT' | head -60)"
        continue
      elif grep -q "VERDICT: COMPLETE" ".factory/critic-$pass.md"; then verdict="COMPLETE (pass $pass)"
      else verdict="no verdict (pass $pass)"; fi
    fi
    break
  else
    gate="FAIL"; verdict="not run (verifier failed)"; feedback="$(cat ".factory/gate-$pass.md")"
  fi
done
gate="${gate:-FAIL}"

# Leave the verifier's view in the results file for the reviewer (superboss).
if [ -f "$res" ]; then
  { echo; echo "## Verifier (factory/run-task.sh, $(date -u +%F))"
    echo "- passes: $pass of $max_passes; final gate: $gate; independent review ($CRITIC_MODEL): $verdict"
    echo "- context summaries during the run (preCompact events): $(cnt '"preCompact"'); shortcut edits refused: $(cnt '"guardBlocked"')"
    echo "- full reports: .factory/gate-*.md, .factory/critic-*.md, raw runs .factory/pass-*.jsonl (in the worktree)"; } >>"$res"
fi
echo "factory: verifier $gate (last pass), independent review $verdict, after $pass pass(es)"
echo "elapsed: $(( $(date +%s) - start ))s"
echo "Owner review: git -C $wt diff HEAD ; cat $wt/.factory/gate-$pass.md ; cd $wt/$APP_DIR && $CI_CMD"
[ -n "$sandbox" ] && echo "Sandbox kept for review: http://localhost:${port} ; when done: bash $root/factory/sandbox.sh down $wt $slot"
exit 0
