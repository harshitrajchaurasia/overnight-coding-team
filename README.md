# An AI factory that codes overnight

You leave a list of tasks in the evening. A boss agent plans them, worker agents build them side by side, a script tests every result, a second AI reviews it, and only the boss can merge. By morning the finished work is in your app.

**[Watch a simulated night in your browser](https://harshitrajchaurasia.github.io/overnight-coding-team/)**

![The factory in the middle of a night](docs/preview.png)

I built this for a web app of my own and ran it around the clock: about 100 tasks, most of them merged with a score of 4 or 5 out of 5. This is the project-neutral version, with the lessons from 18 things that went wrong.

## How the parts work together

This is the orchestrator and workers pattern (one agent leads, many build), with separate parts that judge the work.

```mermaid
flowchart TB
  You([You leave a list]) --> Boss[Superboss writes clear tasks]
  Boss --> Queue[(Queue)]
  Auto((Autopilot)) -. every 10 min .-> Queue
  Queue --> W1[Worker 1] & W2[Worker 2] & W8[Worker ... 8]
  W1 & W2 & W8 --> V{Verifier runs the tests}
  V -- pass --> R{Reviewer, a different AI}
  R -- complete --> Final[Superboss reads every change]
  Final -- merge and deploy --> App[(The app)]
```

When the tests fail or the reviewer finds a gap, a fresh worker session gets the task again with the report.

| Part | What it is | Its job | Where |
|---|---|---|---|
| Superboss | Claude Code session that never ends | Writes tasks, reads every diff, merges, deploys. The only one that touches the real app | `factory/AUTOPILOT.md` |
| Workers | Up to 8 Cursor agents at once | Build one task each, in a private copy with its own database. Cannot merge or deploy | `factory/run-task.sh` |
| Guard | Python hook beside every worker | Refuses "TODO", stubs and skipped tests before they are saved | `.cursor/hooks/factory_guard.py` |
| Verifier | Bash script, no AI | Runs all tests again. The worker never decides it is done | `factory/gate.sh` |
| Reviewer | A different AI model, read only | Marks every point of the task as met or not met | `factory/run-task.sh` |
| Autopilot | Linux timer, every 10 minutes | Starts tasks, restarts crashes, waits out usage limits, sends free workers on inspections | `factory/autopilot.sh` |
| You | The owner | Answer real business questions. Nothing stops while it waits | `factory/ask-owner.sh` |

## Which model behind which agent

You do not need the best model everywhere. Pay for judgement at the start and the end, use an affordable model for the typing in between, and no AI where a script can decide.

| Part | Model to put behind it | Why | In my factory |
|---|---|---|---|
| Superboss | The strongest you have | Vague tasks in, bad code out. Its judgement decides everything | `opus` |
| Worker | Fast and affordable | It does most of the typing, and the checks catch a weak first draft | `auto` |
| Last try | One size stronger than the worker | You pay for the better model only on the hard tasks | `claude-sonnet-5-5-high` |
| Reviewer | Strong, from another maker than the worker | Two models from different makers are less likely to miss the same mistake | `gpt-5.3-codex-high` |
| Inspector | The cheapest that can read code | It is often wrong, so the boss confirms every finding | `auto` |
| Verifier, guard, autopilot | No AI | Scripts give the same answer every time, for free | |

Models change every few months, the roles do not. Run `agent models` to see what your plan offers today.

## Start tonight, grow when it works

1. **One long session.** Write your tasks in one file, start Claude Code in tmux on a machine that stays on, and give it a loop: `/loop Take the next task from docs/TRACKER.md. Finish it, run the tests, commit, then update "Resume here" in that file. Never deploy.`
2. **One worker and two judges.** Install the kit and send one small task through by hand: `bash factory/run-task.sh T1-my-task auto`
3. **The whole factory.** Turn on the timer, fill the queue, add workers one by one and go to bed.

**[Build your own factory](https://harshitrajchaurasia.github.io/overnight-coding-team/#build)**: choose the number of workers and the models, and copy the commands, the prompt and the settings.

It needs a Linux machine, Claude Code and the Cursor CLI. Several agents use far more AI than one chat, so run it on plans with a fixed price and give it work that is worth it.

**To set it up with an LLM:** open `START-HERE-PROMPT.md`, paste it into Claude Code (or another coding agent) running in your other
project, and point it at this folder. It does the steps below with you.

## What is inside
```
README.md                  this file
START-HERE-PROMPT.md       the prompt to paste into the other project's LLM
install.sh                 copies the kit into a project (never overwrites), checks prerequisites, optional systemd timer
docs/FACTORY.md            THE design doc: roles, Cursor facts, quality harness, operating loop, spec rules, autopilot
docs/LESSONS.md            18 incidents from running it 24/7, and the fix for each
factory/
  AUTOPILOT.md             what the superboss does every /loop tick (review, feed, triage, deploy train, never block)
  factory.env.example      ALL configuration: paths, CI/E2E commands, models, capacity, tmux/session, alerts
  lib.sh                   shared helpers (config, alerts, flock queue lock, script snapshot, run counting)
  run-task.sh              one task: worktree → sandbox → fresh-session passes → verifier → independent reviewer
  gate.sh                  the verifier: CI, shortcut scan, deleted/weakened tests, migration rule, checklist, E2E on the sandbox
  sandbox.sh               sandbox slot bookkeeping; calls your adapters in factory/project/
  autopilot.sh             the 10-minute timer job (limits, crashes, cleanup, dispatch, audits, keep Claude alive); `status`
  ask-owner.sh             non-blocking questions to the owner (Kuma / ntfy alert + list)
  run-audit.sh             read-only audits on idle capacity → findings for the superboss to triage
  queue.sh                 safe queue edits (add / front / rm / list)
  queue.txt.example        queue line format
  audits/*.md              7 audit briefs (security, accessibility, copy honesty, test gaps, performance, code quality, UX/theme)
  tasks/TEMPLATE.md        task spec template, plus two examples (UI feature, pure logic)
  results/TEMPLATE.md      the worker's results file (Done-when checklist with evidence)
  project/README.md        what YOUR adapters must do
  examples/nextjs-postgres/  working adapters from the original project (Docker Postgres + Valkey, Drizzle, next dev,
                           Better Auth sign-in, Playwright + axe page checker)
.cursor/
  rules/factory-quality.mdc  the always-on worker rule
  hooks.json, hooks/factory_guard.py  refuses shortcut edits, logs every hook event incl. context summaries; --scan for the verifier
templates/                 CLAUDE.md section, TRACKER, DEPLOY outline, feature brief, costs ledger, .gitignore lines
systemd/                   factory-autopilot.service/.timer templates (install.sh renders them)
claude/settings.example.json  Claude Code settings for a 24/7 session
```

## How a task flows
1. The superboss writes `factory/tasks/<id>.md` (≤ 6 checkable "Done when" items, allowed files, facts) and queues it: `factory/queue.sh add "<id> auto 90"`.
2. `autopilot.sh` (every 10 min) starts `run-task.sh <id> auto` when a run and a sandbox slot are free.
3. The runner makes a worktree + sandbox, then runs passes: each pass is a **fresh** Cursor session with the whole spec in the prompt.
   The worker writes its checklist first, ticks items only with evidence, and the hook refuses lazy edits.
4. `gate.sh` re-runs CI and the changed E2E specs itself. Fail → a new pass gets the report. Pass → a different model reviews the diff
   read-only; INCOMPLETE → another pass. The last pass of an `auto` task uses a stronger model.
5. The superboss reviews (verifier/critic reports, CI, the whole diff, screenshots), saves the patch, applies it in the main tree, commits,
   marks the run reviewed and frees the sandbox. The deploy train ships main to production within ~2 h after a full staging E2E.

## Setup (what START-HERE-PROMPT.md walks the LLM through)
1. **Prerequisites** on a Linux box: git, bash, python3, tmux, flock, curl, the Cursor CLI (`agent`, logged in), Claude Code (`claude`).
   Sizing: about 1.5 GB RAM per sandboxed run with a Node dev server; 2 CPU / 12 GB handled 8 runs (6 sandboxed).
2. `bash install.sh /path/to/project`.
3. Edit `factory/factory.env` (paths, `CI_CMD`, E2E command, migrations glob, models from `agent models`, capacity, alerts).
4. Write `factory/project/{worktree-setup,sandbox-up,sandbox-down}.sh` from `factory/examples/` (or queue everything `nosandbox`).
5. Adapt `factory/audits/*.md` and add `templates/CLAUDE-factory-section.md` to CLAUDE.md; create the tracker from `templates/TRACKER.md`.
6. Smoke test: one small spec, `FACTORY_RUNS=1 bash factory/run-task.sh <id> auto` by hand; read the log, gate and critic reports.
7. Timer: `bash install.sh /path/to/project --timer` (asks before enabling). Check `bash factory/autopilot.sh status`.
8. In tmux, in the project: `claude --name superboss` then `/loop Autopilot tick: read factory/AUTOPILOT.md and follow it.`
Off switch: `touch ~/.config/factory-autopilot/off`.

## Costs
Uses the subscriptions you already have: Cursor (Pro+ in our case; workers default to `auto`) and a Claude plan. Alerts use self-hosted
Uptime Kuma or ntfy.sh (free). Nothing in the kit turns on usage-based billing; keep it that way unless the owner decides otherwise.

## Improvements over the original setup (added while packaging)
- **Crashed-run reaper:** a runner that dies (OOM, killed, script error) no longer holds a slot forever; it is re-queued, or kept for review if it did work.
- **Script snapshots:** runners execute a private copy, so editing `run-task.sh` mid-run is safe.
- **flock on queue edits** + `queue.sh`: no lost lines when the dispatcher and the superboss edit at once.
- **Project adapters:** the core scripts no longer know the stack; everything project-specific is in `factory.env` and `factory/project/`.
- **ntfy.sh** as a no-server alternative to Uptime Kuma; Docker build-cache prune when the disk runs low; stale slot cleanup.

## License
MIT. It gives AI agents permission to run commands and change code, so start it on a machine and a project where that is fine.
