#!/usr/bin/env bash
# Example adapter: Next.js + Postgres + Redis/Valkey running as Docker containers of the dev stack (container names below), Drizzle
# migrations, a demo seed script. Adapt the CONFIG block and the migrate/seed commands to your app.
# Gives slot N: database <db_prefix>N, Redis DB N+1, `next dev` on 127.0.0.1:<port>, signed-in admin/instructor/student sessions.
set -euo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"; . "$FACTORY_DIR/lib.sh"
wt="${1:?worktree}"; slot="${2:?slot}"; port="${3:?port}"
# ---- CONFIG ----
PG_CONTAINER="${PG_CONTAINER:-myapp-postgres-1}"; PG_USER="${PG_USER:-app}"; DB_PREFIX="${DB_PREFIX:-app_sbx}"
REDIS_CONTAINER="${REDIS_CONTAINER:-myapp-valkey-1}"; REDIS_CLI="${REDIS_CLI:-valkey-cli}"
MAIN_ENV="$PROJECT_ROOT/$APP_DIR/.env"     # the dev/staging .env; never production's
MIGRATE_CMD="npx drizzle-kit migrate"; SEED_CMD="npx tsx scripts/seed-demo.ts"; READY_PATH="/"
# ----------------
db="${DB_PREFIX}${slot}"; sbx="$wt/.sandbox"; app="$wt/$APP_DIR"
psql_admin() { sudo docker exec -i "$PG_CONTAINER" psql -v ON_ERROR_STOP=1 -qAt -U "$PG_USER" -d postgres "$@"; }
redis_flush() { local pw; pw="$(python3 -c 'import re,sys,urllib.parse as u;m=re.search(r"^REDIS_URL=(.*)$",open(sys.argv[1]).read(),re.M);print(u.urlparse(m.group(1)).password or "" if m else "")' "$MAIN_ENV")"
  sudo docker exec -e REDISCLI_AUTH="$pw" "$REDIS_CONTAINER" "$REDIS_CLI" -n "$((slot + 1))" FLUSHDB >/dev/null; }

bash "$FACTORY_DIR/project/worktree-setup.sh" "$wt" 2>/dev/null || true
psql_admin -c "DROP DATABASE IF EXISTS $db WITH (FORCE)" -c "CREATE DATABASE $db"
redis_flush || true
# Rewrite the connection strings for this slot without printing them; the result is written only to the worktree's .env (mode 600).
python3 - "$MAIN_ENV" "$app/.env" "$db" "$slot" "$port" <<'PY'
import re, sys, urllib.parse as u
src, dst, db, slot, port = sys.argv[1:]
env = open(src).read()
def repl(key, fn):
    global env
    m = re.search(rf"^{key}=(.*)$", env, re.M)
    if m: env = env[:m.start(1)] + fn(m.group(1)) + env[m.end(1):]
repl("DATABASE_URL", lambda v: u.urlparse(v)._replace(path="/" + db).geturl())
repl("REDIS_URL", lambda v: u.urlparse(v)._replace(path="/" + str(int(slot) + 1)).geturl())
repl("NEXT_PUBLIC_APP_URL", lambda v: f"http://localhost:{port}")
env = re.sub(r"^EMAIL_PROVIDER=.*$", "EMAIL_PROVIDER=console", env, flags=re.M)   # sandboxes never send real email
open(dst, "w").write(env)
PY
chmod 600 "$app/.env"
cd "$app"
$MIGRATE_CMD >"$sbx/migrate.log" 2>&1 || { tail -20 "$sbx/migrate.log"; exit 1; }
$SEED_CMD >"$sbx/seed.log" 2>&1 || { tail -20 "$sbx/seed.log"; exit 1; }
setsid nohup npx next dev --hostname 127.0.0.1 --port "$port" >"$sbx/dev.log" 2>&1 </dev/null &
echo $! >"$sbx/pid"
for _ in $(seq 1 180); do [ "$(curl -s -m 30 -o /dev/null -w '%{http_code}' "http://localhost:$port$READY_PATH")" = 200 ] && break; sleep 1; done
[ "$(curl -s -m 60 -o /dev/null -w '%{http_code}' "http://localhost:$port$READY_PATH")" = 200 ] || { tail -30 "$sbx/dev.log"; exit 1; }
SANDBOX_URL="http://localhost:$port" SANDBOX_DIR="$sbx" node "$FACTORY_DIR/project/sandbox-login.mjs"
cat >"$sbx/README.md" <<MD
# Your sandbox (slot $slot): an isolated copy of the app with its own database. Break anything; it is thrown away after your run.
- App: http://localhost:$port  (next dev, hot reload). Server log: .sandbox/dev.log
- Signed-in sessions: .sandbox/admin.json, .sandbox/instructor.json, .sandbox/student.json (password "correct horse battery";
  emails admin@sbx.test, instructor@sbx.test, student@sbx.test).
- LOOK at a page (screenshots + axe WCAG 2.2 AA + console errors), desktop and 360px phone:
    cd $APP_DIR && node ../factory/project/check-page.mjs /dashboard --as admin
  Prints violations and writes PNGs to .sandbox/shots/ (open them to see your UI).
- Run E2E specs against your sandbox:
    cd $APP_DIR && PLAYWRIGHT_BASE_URL=http://localhost:$port npx playwright test tests/e2e/<spec>.spec.ts --project=desktop-chrome
- Never point anything at staging or production.
MD
