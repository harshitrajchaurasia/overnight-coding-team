<!-- Paste into the project's CLAUDE.md (the file Claude Code loads every session). Adjust paths. -->
## Development factory (read `docs/FACTORY.md` before using it)
- **Roles:** this Claude session is the *superboss*: it plans, writes task specs, reviews every worker diff, merges, deploys. Cursor CLI workers
  (`factory/run-task.sh`, headless, in throwaway git worktrees with their own sandbox) write code. Workers never merge, push or deploy.
- **Loop:** `/loop Autopilot tick: read factory/AUTOPILOT.md and follow it.` runs 24/7; `systemd` timer `factory-autopilot.timer` runs
  `factory/autopilot.sh` every 10 min (dispatch, crash/limit recovery, audits, restarts this session if it dies, resumes after limits).
- **Queue:** `factory/queue.sh add "<task-id> auto 90"`; spec first (`factory/tasks/TEMPLATE.md`). Status: `bash factory/autopilot.sh status`.
- **Never block on the owner:** ask with `bash factory/ask-owner.sh "<question>"` + the tracker's owner to-do, then work on something else.
- **Review rule:** copy/apply a run's diff (save a patch to `$FACTORY_WT_DIR/patches/`) BEFORE `touch <log>.reviewed` (that deletes the worktree).
- **Shared tree:** other sessions may use this checkout: commit explicit paths (`git commit -- <paths>`), never `git add -A`.
- **Do not edit factory scripts while runs are going** unless they use `snapshot_self` (all runners in this kit do).
