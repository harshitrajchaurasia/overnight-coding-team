# Autopilot tick (the superboss Claude session runs this under `/loop`, 24/7)

Speeds up: the product moves forward while nobody is watching; Cursor keeps building while Claude waits for a usage reset.
Machinery: `factory/autopilot.sh` (systemd timer, every 10 min) restarts/nudges this session and dispatches `factory/queue.txt`; Claude Code's
`autoContinueAtUsageLimit` resumes a turn after a usage-limit reset; alerts go to the owner when the session is dead, stuck, or has a question.
Off switch: `touch $STATE_DIR/off` (see factory/factory.env), then stop the loop.

## Every tick, in order
**HOLD check (first):** if the tracker's "Resume here" starts with HOLD, do not deploy, merge or queue factory work; only check health, keep
notes and wait for the owner. The owner lifts the hold by saying so (then delete the HOLD line).

1. **Register:** `echo "$CLAUDE_CODE_SESSION_ID" > $STATE_DIR/session-id; echo "$TMUX_PANE" > $STATE_DIR/pane`
   (STATE_DIR from factory/factory.env; default `~/.config/factory-autopilot`). If `$STATE_DIR/off` exists: stop the loop, do nothing else.
2. **Review the factory first** (`bash factory/autopilot.sh status`): every finished or crashed run gets the docs/FACTORY.md §5 step-4 review
   (Verifier section + gate/critic reports, CI in the worktree, the whole diff, the sandbox screenshots; merge / fix / send back; score).
   **Save the diff as a patch and apply it in the main tree BEFORE `touch <log>.reviewed`** (the next tick deletes the worktree and the
   work is uncommitted). Then `bash factory/sandbox.sh down <wt> <slot>`. Never merge unreviewed work. Watch "boot disk free".
3. **Keep the workers fed:** keep the queue at **FACTORY_RUNS or more ready tasks** (`factory/queue.sh add "<id> auto 90"`). Default model
   `auto` (the runner escalates the last pass); a named model only for hard core work. Spec rules: FACTORY.md §6 (≤ 6 Done-when items, split
   big work into phases, disjoint files, owner facts included). Write contracts before queueing UI that depends on them. Use Claude sub-agents
   for parallel merges, spec writing and reviews. Quality over volume: no spec without a real product need.
3b. **Triage audits:** `$FACTORY_WT_DIR/findings/*.md` without a `.triaged` marker. Verify each finding in the code (cheap models are often
   wrong); real ones become specs or small direct fixes; then `touch <file>.triaged`.
4. **Own work:** the next item of the tracker's "Resume here"/work queue; small verified steps; commit explicit paths after each.
5. **Ship (deploy train):** every tick, compare what runs in production with `main`. If main has merged, reviewed work that prod lacks and no
   merge is half-done in the main tree: run the full staging E2E on that commit; if green, deploy at once per the deploy doc (snapshot,
   deploy script, E2E on the public URL). Batch whatever merged meanwhile; aim for main → prod within ~2 hours of a merge. A red staging run
   blocks the train until fixed (fix it before new merges). Never deploy half-built screens (an honest "coming soon" is fine).
6. **Never block on the owner:** never open an interactive question during autopilot. Run `bash factory/ask-owner.sh "<question>"`, add it to
   the tracker's owner to-do, and continue with other work. When everything is answered: `bash factory/ask-owner.sh --clear`. Never do
   anything that needs the owner's OK (spending, cloud resources, reboots of the host this session runs on, force-push, security policy).
7. **Leave a trail:** before the tick ends, if anything changed, update the tracker's "Resume here" (a restart or compaction must lose nothing).
8. **Pace** (ScheduleWakeup with the same loop prompt): work available → keep working in this tick; waiting for factory runs → 1200-1800 s.
   **"Blocked on the owner" is never a reason to idle:** build the next item with placeholders (config values that render nothing or an
   honest "coming soon" until set) and keep the queue full. Only an empty work queue AND an empty factory queue justify a 3600 s wait, and then
   the tick's job is to write the next work items.

## Context and compaction
Claude Code compacts at `autoCompactWindow`. Before any long step keep "Resume here" current. Prefer short tool outputs (`tail`, `grep`,
`--stat`) over dumping whole files or logs. Spend Claude on contracts, reviews, hard core code and deploys; give bulk implementation to the
workers. Fill the queue BEFORE long own work, so the factory keeps going if this session hits a limit.
