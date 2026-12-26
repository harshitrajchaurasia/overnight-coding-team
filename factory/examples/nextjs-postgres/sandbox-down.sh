#!/usr/bin/env bash
# Example adapter: drop the slot's database and flush its Redis DB (the core already stopped the dev server).
set -uo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"; . "$FACTORY_DIR/lib.sh"
wt="${1:?worktree}"; slot="${2:?slot}"
PG_CONTAINER="${PG_CONTAINER:-myapp-postgres-1}"; PG_USER="${PG_USER:-app}"; DB_PREFIX="${DB_PREFIX:-app_sbx}"
REDIS_CONTAINER="${REDIS_CONTAINER:-myapp-valkey-1}"; REDIS_CLI="${REDIS_CLI:-valkey-cli}"; MAIN_ENV="$PROJECT_ROOT/$APP_DIR/.env"
sudo docker exec -i "$PG_CONTAINER" psql -qAt -U "$PG_USER" -d postgres -c "DROP DATABASE IF EXISTS ${DB_PREFIX}${slot} WITH (FORCE)"
pw="$(python3 -c 'import re,sys,urllib.parse as u;m=re.search(r"^REDIS_URL=(.*)$",open(sys.argv[1]).read(),re.M);print(u.urlparse(m.group(1)).password or "" if m else "")' "$MAIN_ENV")"
sudo docker exec -e REDISCLI_AUTH="$pw" "$REDIS_CONTAINER" "$REDIS_CLI" -n "$((slot + 1))" FLUSHDB >/dev/null 2>&1
exit 0
