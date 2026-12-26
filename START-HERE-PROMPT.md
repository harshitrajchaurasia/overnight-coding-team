# Paste everything below the line into Claude Code (or another coding agent) started in your project's folder.
# First clone the kit somewhere on the same machine and put its path where it says <KIT PATH>.
# https://harshitrajchaurasia.github.io/overnight-coding-team/#build writes a shorter version with your choices filled in.

---

I want this project to be developed by an autonomous "development factory": you (this Claude Code session) are the **superboss**, and
headless Cursor CLI agents are the **workers**. A working kit from another project is at `<KIT PATH>`. Set it up here,
adapted to THIS project, and then start running it.

**Read first, in this order, all of each:** `<KIT PATH>/README.md`, `<KIT PATH>/docs/FACTORY.md`, `<KIT PATH>/factory/AUTOPILOT.md`,
`<KIT PATH>/docs/LESSONS.md`, `<KIT PATH>/factory/factory.env.example`, `<KIT PATH>/factory/project/README.md`, and the scripts in
`<KIT PATH>/factory/`. Then study this project: its README/CLAUDE.md, stack, how it is built, tested, run locally and deployed, the
database and migrations, the test frameworks, and the CI command.

**Then do this, step by step, verifying each step before the next:**
1. **Questions first, in ONE batch** (do not drip them): budget rules (may anything cost money? which Cursor and Claude plans do I have?),
   which models `agent models` offers and which to use as worker / escalation / reviewer, how production is deployed and who may deploy,
   whether there is a staging environment, any facts or rules workers must never get wrong (prices, legal text, brand), where alerts should go
   (Uptime Kuma push URLs or an ntfy.sh topic, or none), and the machine's CPU/RAM (to size `FACTORY_RUNS` / `FACTORY_SLOTS`).
   For anything you can find out yourself, find it out instead of asking.
2. Check prerequisites (`git bash python3 tmux flock curl agent claude`); tell me exact install commands for anything missing.
3. Run `bash <KIT PATH>/install.sh <this project root>` (without `--timer`). Read what it added.
4. Fill `factory/factory.env` for this project: `APP_DIR`, `CI_CMD` (must fail non-zero on lint/type/test errors; create a `ci:checks`-style
   script if none exists), `FORMAT_HINT`, `UNIT_TEST_GLOBS`, `E2E_GLOB` + `E2E_CMD` (run against `$PORT` with `$SPECS`), `MIGRATIONS_GLOB`,
   models, capacity, tmux/session names, alerts. Secrets (push URLs) go in a git-ignored `secrets/factory.env` (mode 600), never in git.
5. Write the adapters in `factory/project/` (`worktree-setup.sh`, `sandbox-up.sh`, `sandbox-down.sh`, plus a login/page-check helper if the
   app has a UI) using `<KIT PATH>/factory/examples/` as the model. Each sandbox needs its own database and port and must never touch
   staging or production data. Test them by hand: `bash factory/sandbox.sh up <a scratch worktree> 1`, open the port, `down`.
   If the project has no UI or database, skip sandboxes and say tasks will be queued `nosandbox`.
6. Adapt `.cursor/rules/factory-quality.mdc` (formatter, any project rule workers must follow; keep it short, it rides on every request),
   check `.cursor/hooks/factory_guard.py` patterns fit this language (it targets TS/JS; extend it for other languages), and rewrite the
   seven `factory/audits/*.md` briefs with this project's real paths, users and risks.
7. Add the factory section from `<KIT PATH>/templates/CLAUDE-factory-section.md` to this project's CLAUDE.md; create `docs/TRACKER.md` from the
   template (fill "Resume here" and a first work queue from what the project needs next); create `docs/DEPLOY.md` from the outline if no deploy
   doc exists; add a costs ledger if the budget is tight.
8. **Smoke test:** write one small real task spec from `factory/tasks/TEMPLATE.md` (≤ 6 Done-when items), run it by hand
   (`TIME_CAP_SEC=3600 bash factory/run-task.sh <id> auto`), and read the log, `.factory/gate-*.md` and `.factory/critic-*.md`. Fix whatever in
   the setup broke (not the worker's code). Review the diff like FACTORY.md §5 says and merge it only if it is good.
9. Show me the rendered systemd units and **ask before** running `bash <KIT PATH>/install.sh <project root> --timer`. Apply the Claude Code
   settings from `<KIT PATH>/claude/settings.example.json` that fit (show me the diff first).
10. Commit the factory files (explicit paths; no secrets). Then write 8+ real task specs from the tracker's work queue (contracts first for
    anything parallel), queue them with `factory/queue.sh`, and start the loop: `/loop Autopilot tick: read factory/AUTOPILOT.md and follow it.`

**Rules from the start:** follow `docs/FACTORY.md` and `factory/AUTOPILOT.md`. Workers never deploy, push or merge; you review every diff.
Never spend money or turn on usage-based billing without my explicit OK. Never put secrets or my personal details in prompts, logs, commits
or external requests. During the loop, never block on me: ask with `bash factory/ask-owner.sh "<question>"`, note it in the tracker, and
keep working on something else. Improve the kit where this project needs it, and record what you changed and why in `docs/FACTORY.md` §9.
