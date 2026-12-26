# Lessons from running the factory 24/7 (Nov 2026). Each one cost real time; the kit already contains the fix.

| # | What happened | Fix (where in the kit) |
|---|---------------|------------------------|
| 1 | The boot disk filled with 17 GB of old worktrees (each has a hard-linked node_modules plus build caches). | autopilot A3 removes reviewed worktrees; status shows free disk; build-cache prune when low. |
| 2 | Two finished runs were lost: the reviewer marked them reviewed before copying the diff, and the next tick deleted the worktrees. | Rule: save `patches/<id>.patch` and apply it BEFORE `touch .reviewed` (AUTOPILOT step 2, CLAUDE section). |
| 3 | `auto` rewrote a page it was asked to tweak and invented marketing content. | Scope fence in every spec, "Facts:" field, honesty rule in the always-on rule, reviewer checks scope and invented facts. |
| 4 | The superboss sat 2 days behind a usage-limit prompt. | autopilot B reads the reset time, presses Escape, types the continue prompt; `autoContinueAtUsageLimit`. |
| 5 | The session stalled on a permission/question dialog overnight. | Never use interactive questions in autopilot (`ask-owner.sh`); autopilot dismisses a dialog left open 2 h. |
| 6 | Editing `run-task.sh` while 8 runs used it: one runner died with a syntax error after 3 good passes (bash reads scripts lazily). | `snapshot_self` in lib.sh: runners execute a private copy. |
| 7 | Sandbox sign-up timed out: the first request to a cold dev server took minutes while 6 others were building. | 180 s timeouts + 3 retries in sandbox-login.mjs; autopilot A2 re-queues runs that crashed before doing work. |
| 8 | `pgrep -f run-task.sh` counted prompts and editors that merely mentioned the script, so the dispatcher thought the factory was full. | `running_runs()` anchors on `^bash \S*run-task\.sh `. |
| 9 | A commit silently missed a new file because it was git-ignored (and another left files out because of a path commit during a merge). | Commit explicit paths; `git status --ignored` on new files; finish a merge before partial commits. |
| 10 | Parallel runs each generated migration number N; the second merge collided. | One migration per task (gate); at merge, delete the run's migration and regenerate it with the next number. |
| 11 | The reviewer marked everything NOT MET because it could not run commands. | Feed it the verifier's report and tell it results/.factory files are required outputs. |
| 12 | Two tests passed via an older rule, so they did not test the new code; CI and the worker missed it, the reviewer caught it. | Reviewer prompt asks for "tests that would still pass without the new code". |
| 13 | The status output once showed an empty queue: the dispatcher was rewriting queue.txt at that moment, and an edit by hand would have been lost. | `flock` around every queue rewrite; `factory/queue.sh`. |
| 14 | A glob like `touch ${log%-*}-*.log.reviewed` created literal files, because the log and worktree timestamps differ by a second or two. | Status prints the exact log name; copy it. |
| 15 | Small benchmark tasks never reached the summary point, so "no summaries" proved nothing. | Measure on real tasks; `preCompact` is logged per run (events.jsonl). |
| 16 | Long CI output is cut from the top in Cursor, so workers "fixed" the wrong error. | Rule: read the whole output, rerun the failing part alone; gate.sh greps the real errors into the next pass's prompt. |
| 17 | Specs with an explicit quality/honesty brief and owner-written contracts scored 4-5 with no rework; vague ones needed rounds. | Shared feature brief + contracts first (FACTORY §5). |
| 18 | An E2E test written by a worker created rows on production when run against the public URL. | E2E specs must be read-only against production, or skip there (env flag). Put this in the worker brief. |
