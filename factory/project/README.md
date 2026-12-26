# factory/project/: your project's adapters (the only factory files that know your stack)
The core scripts (run-task.sh, gate.sh, sandbox.sh, autopilot.sh) are stack-neutral. These small scripts connect them to your app.
Start from `factory/examples/<stack>/` and adapt; delete what you do not need.

| File | Called by | Arguments | Must do |
|------|-----------|-----------|---------|
| `worktree-setup.sh` (optional) | run-task.sh after `git worktree add` | `<worktree>` | Make the worktree runnable fast, e.g. hard-link `node_modules` (`cp -al`, instant, no disk), copy git-ignored config the app needs (never production secrets). |
| `sandbox-up.sh` | sandbox.sh up | `<worktree> <slot> <port>` | Give this worktree its own database (and cache DB), write `<wt>/<app>/.env` pointing at them (mode 600, no secret printed), migrate + seed demo data, start the dev server on `127.0.0.1:<port>` in the background (write its process-group id to `<wt>/.sandbox/pid`), wait until it answers, create signed-in test users (one per role) and write `<wt>/.sandbox/README.md` telling the worker how to look at pages and run E2E against the port. Exit non-zero on failure. |
| `sandbox-down.sh` | sandbox.sh down | `<worktree> <slot> <port>` | Drop the slot's database, flush its cache DB. The core already kills the pid file's process group and anything on the port. |

Rules: never point a sandbox at staging or production data; never print secrets (rewrite connection strings in a script, write them only to the worktree's .env);
the first request to a cold dev server can take minutes under load, so give the readiness wait and the first sign-up generous timeouts and retries.
Projects without a UI or database can skip sandboxes entirely: queue every task with `nosandbox`.
