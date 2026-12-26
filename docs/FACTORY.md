# FACTORY.md: single source of truth for the Claude + Cursor development factory

Every other note, prompt or agent config about the factory must point here. If two documents disagree, this one wins; fix the other.
Built and run 24/7 on a production project in Nov 2026 (about 100 tasks, most of them merged with a score of 4 or 5 out of 5). Model names and
Cursor behaviour are **as of 2026-11**: re-check §3 against the current docs before you rely on them.

## 1. What it is
- **Superboss:** one long-running Claude Code session (strongest model, e.g. Opus) under `/loop`. It plans, writes the contracts and task
  specs, reviews every diff, merges, deploys and keeps the tracker. It is the only one that touches the main branch or production.
- **Workers:** headless Cursor CLI agents (`agent -p`), one per task, each in a throwaway **git worktree** with its own **sandbox** (a private
  copy of the app with its own database, on its own port). Up to `FACTORY_RUNS` at once (we ran 8, 6 of them with sandboxes, on 2 CPU / 12 GB).
- **Harness (§4):** fresh sessions, the spec pasted into the prompt, an always-on quality rule, a shortcut-refusing hook, a mechanical
  verifier, and an independent reviewer from another model family. The worker never decides it is done.
- **Autopilot (§7):** a systemd timer runs `factory/autopilot.sh` every 10 minutes. It dispatches the queue, recovers from usage limits and
  crashes, cleans up, runs read-only audits on idle capacity, and keeps the superboss session alive (restart, resume after a limit, nudge).
- **Owner:** the human. Gets alerts only for real questions (`factory/ask-owner.sh`) and reads the tracker. Never blocks the loop.

## 2. Constraints (set these with the owner on day one)
- **Budget:** subscriptions only; never turn on usage-based billing, Max mode or on-demand usage without the owner's explicit OK.
  `auto` on Cursor Pro+ had its own unlimited pool in 2026-11, so workers default to it. Log every service in a costs ledger (templates/COSTS-ledger.md).
- **Secrets:** never in prompts, specs, rules, logs or commits. Sandboxes get dev credentials only.
- **Workers never deploy, push or merge.** Only the superboss follows the deploy doc.
- **No extras:** add nothing (tool, doc, script, role) unless it directly speeds up shipping the product. Every effort has a cap; when it is hit, stop and move on.
- **No spec, no run** (§6): one goal, a time cap, a numbered "Done when", allowed files.

## 3. Facts about Cursor that shaped the design (verified 2026-11, CLI 2026.11.x, Pro+ plan)
| # | Finding | Consequence |
|---|---------|-------------|
| V1 | Chat auto-summary starts at ~90% of the window, server-side, and cannot be turned off. It is lossy; the **latest user message survives word for word**. | Paste the whole spec + method into the prompt; keep memory in files. |
| V2 | Headless named models run with a ~300K window; 1M needs Max mode (paid). | Small specs (§6) so a pass rarely reaches the summary point. |
| V3 | Hooks in `-p` mode: `sessionStart/End`, `preToolUse`, `postToolUse`, `afterFileEdit`, `beforeShellExecution`, `preCompact` fire; **`stop` does not**. A `preToolUse` deny blocks the write and the agent obeys the message. | The guard hook refuses shortcut edits; no Cursor-side "keep going" loop, so the runner loops instead. |
| V4 | `.cursor/rules/*.mdc` with `alwaysApply: true` goes with every request; referenced files are NOT inlined. | Must-know rules go in the rule body; keep it short. |
| V5 | Long shell output is cut **from the top** (the first errors vanish). | The rule says: read the whole CI output, rerun the failing part alone. |
| V6 | `--mode ask` is read-only (no edits, no state-changing shell). | Safe for the reviewer and for audits in the shared main tree. |
| V7 | A stronger summarizer barely helps; fresh contexts do. | Every pass is a new session; never resume a summarized chat. |
| V8 | `auto` picks the model for you: quality varies, and it once rewrote a page and invented content. | auto only behind the full harness, with the last pass escalated to a named model and a strong reviewer. |

## 4. The quality harness (`factory/run-task.sh`, `factory/gate.sh`)
Principle: **compression is unavoidable inside one chat, so no chat is trusted to remember, and no worker is trusted to say "done".**
1. **Spec inlined in the prompt** (V1), with the working method.
2. **Memory in files:** the worker writes `## Done-when checklist` in `factory/results/<id>-<model>.md` FIRST (one line per requirement),
   ticks lines only with `— evidence: …`, and re-reads spec + results after any summary (`.cursor/rules/factory-quality.mdc`, always on).
3. **Shortcut guard** (`.cursor/hooks/factory_guard.py` via `.cursor/hooks.json`): refuses edits that ADD `// ...`/"rest of the code",
   TODO/FIXME, stubs, `any`, `@ts-ignore`, unexplained `eslint-disable`, `.only`, unconditional `.skip`, lorem ipsum. It logs every hook
   event (incl. `preCompact`) to `<wt>/.factory/events.jsonl`, so you can SEE when a run was summarized. It has a `--scan <rev>` mode the verifier uses.
4. **Verifier** (`gate.sh`) after the agent stops: re-runs `CI_CMD`, the changed/new E2E specs on the sandbox, the shortcut scan over the
   diff (catches shell writes the hook cannot see), deleted/weakened tests, the one-migration rule, and the checklist. It decides done.
5. **Fresh-session passes:** a failed gate starts a NEW session with the verifier's report + the spec (V7). `MAX_PASSES` 3 (4 for auto);
   the time cap covers all passes and ~8 min is kept for the verifier.
6. **Independent reviewer** (`CRITIC_MODEL`, another model family, `--mode ask`): reads spec + full diff + the verifier report, marks every
   requirement MET/NOT MET, ends with `VERDICT: COMPLETE|INCOMPLETE`; INCOMPLETE starts another pass. Doer and judge must differ: agents
   grade their own work too kindly. Give the reviewer the verifier's report (it cannot run commands) and tell it the results/.factory files are
   required outputs, otherwise it never says COMPLETE.
7. **Model tiers:** passes run on `WORKER_MODEL_DEFAULT` (auto); the LAST pass escalates to `ESCALATE_MODEL` if auto has not passed. The
   reviewer and the superboss are strong models, so a weak first draft can only be improved, never shipped as is.
8. **Superboss review stays** (§5). The results file ends with a "Verifier" section (passes, gate, verdict, summaries, refused edits). A run
   that was summarized or needed 3+ passes gets a closer read.
Raw runs are kept as `.factory/pass-N.jsonl` (stream-json: every tool call + token usage) for diagnosis.

## 5. Operating loop (the superboss)
1. **Contracts first.** The superboss writes the security-critical core itself (permissions, server handlers, migrations) and the contracts
   workers build on: exact function signatures, shared components, placeholder files with final props. Workers never invent an API.
2. **Shared brief per feature** (`templates/FEATURE-BRIEF.md`) holds product context, contracts, patterns to copy and the quality bar. Each
   task spec owns a **disjoint set of files**, so parallel runs never conflict.
3. **Queue** (`factory/queue.sh add "<id> auto 90"`); the autopilot dispatches. Keep **8+ ready tasks** queued (match `FACTORY_RUNS`).
4. **Review every finished run** (`bash factory/autopilot.sh status`):
   read the results file's Verifier section and `.factory/gate-*.md` / `critic-*.md`; re-run CI in the worktree; read the WHOLE diff
   against the spec and quality bar; look at the sandbox screenshots / open the sandbox URL. Then: merge (save a patch to
   `$FACTORY_WT_DIR/patches/<id>.patch`, `git apply` it in the main tree, renumber/regenerate a migration if another merge took its number,
   CI, commit explicit paths), fix small things yourself, or send back once with notes (a new spec version, re-queued).
   Score 1-5 in the results file. **Only then** `touch <log>.reviewed` and `factory/sandbox.sh down <wt> <slot>`.
5. **Escalation:** one send-back, then the superboss does it itself (or with a stronger model). Record why in the results file.
6. **Ship:** staging E2E on the merged result, then deploy per the deploy doc (deploy train, §7 AUTOPILOT step 5).
7. **Audits:** idle capacity runs read-only audits (`factory/audits/*.md`, each area every `AUDIT_EVERY_SEC`). The superboss verifies each
   finding in the code (cheap models are often wrong), turns real ones into specs or direct fixes, and touches `<findings>.triaged`.
Use Claude sub-agents for parallel merges, spec writing and reviews when the superboss has several at once.

## 6. Task specs (`factory/tasks/TEMPLATE.md`; examples T1, T2)
- **Size:** at most 6 Done-when items and about 25 minutes of work. Bigger features are split into phases, each its own spec (A: schema +
  pure logic + unit tests, B: UI + page checks, C: E2E), queued in order or in parallel when files are disjoint. Queue cap 60-90 min.
- **Done when** items are observable: something a test, a page check or a command can show. No "clean code" or "good UX".
- **Context files** = the files to change, the files whose API they use, and ONE similar finished feature to copy patterns from.
- **Allowed to change / Must not touch** is the scope fence; the reviewer flags changes outside it.
- **Facts:** every number, price, name, date or legal fact the copy needs, from the owner. Workers invent facts when a spec leaves a gap.
- **One migration per task** at most; the superboss renumbers at merge when parallel runs collide.

## 7. Autopilot (`factory/autopilot.sh`, systemd timer every 10 min; the superboss follows `factory/AUTOPILOT.md` each tick)
- **A1 limit:** a finished run that is short (< 4 min) and mentions a usage limit is re-queued at the front, its worktree removed, dispatch paused 1 h.
- **A2 crash:** a run whose log has no `elapsed:` line and whose runner pid is gone: no work → free slot + worktree, re-queue (max 2 retries);
  work present → kept, renamed `.log.crashed`, alert, listed in status for review.
- **A3 housekeeping:** reviewed runs lose their worktree (once their sandbox is down); stale slot files are freed; Docker build cache pruned when the disk is low.
- **A4 dispatch:** first queue line that can start (nosandbox always, sandboxed only with a free slot), up to `FACTORY_RUNS`. Queue edits use `flock`.
- **A5 audits:** stalest audit area first, at most `AUDITS_MAX` at once, only on idle capacity.
- **B session:** restart the superboss in tmux if it died (max 3 per 6 h, then alert); after a usage-limit reset, press Escape (never Enter:
  a limit menu may offer paid extra usage) and type the continue prompt; nudge with the loop prompt when idle > `IDLE_NUDGE_SEC`; dismiss a
  dialog left open 2 h (Escape = decline) and tell the session to ask the owner instead.
- **Alerts:** Uptime Kuma push monitors (one for "autopilot", one for "needs input") and/or ntfy.sh; both optional and free.
- **Scripts snapshot themselves** (`snapshot_self` in lib.sh): the superboss can edit `run-task.sh` while 8 runs use it.
Status: `bash factory/autopilot.sh status`. Off switch: `touch $STATE_DIR/off`.

## 8. Claude Code settings for a 24/7 session (`claude/settings.example.json`)
`autoCompactWindow` (~200k: compact before the window is full, cheaper turns), `idleCompaction`, `autoContinueAtUsageLimit` (resume a turn
after a limit reset), a strong default model, and a permission mode that does not stop for every command (auto mode). Run it in tmux.
Before any long step the superboss updates the tracker's "Resume here", so a compaction or restart loses nothing.

## 9. Change log
- v1.0 (kit): generalized from the production setup; added the crashed-run reaper, `flock` queue edits, script snapshots, project adapters, `queue.sh`.
