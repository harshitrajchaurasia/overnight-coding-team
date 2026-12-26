#!/usr/bin/env bash
# Edit factory/queue.txt safely (the dispatcher rewrites it every 10 min; flock prevents lost lines).
#   factory/queue.sh add   "<task-id> [model] [minutes] [nosandbox]"   → append
#   factory/queue.sh front "<task-id> [model] [minutes] [nosandbox]"   → run next
#   factory/queue.sh rm    <task-id>                                    → remove
#   factory/queue.sh list
set -euo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
cmd="${1:-list}"; arg="${2:-}"
case "$cmd" in
  list) grep -v '^\s*\(#\|$\)' "$QUEUE" || echo "(queue empty)"; exit 0 ;;
  add|front)
    id="${arg%% *}"; [ -n "$id" ] || { echo "usage: queue.sh $cmd \"<task-id> [model] [minutes] [nosandbox]\""; exit 2; }
    [ -f "$PROJECT_ROOT/factory/tasks/$id.md" ] || { echo "no spec factory/tasks/$id.md: write it first"; exit 1; }
    queue_lock
    if [ "$cmd" = add ]; then
      grep -q "^$id\b" "$QUEUE" && { queue_unlock; echo "$id is already queued"; exit 0; }
      echo "$arg" >>"$QUEUE"
    else { echo "$arg"; grep -v "^$id\b" "$QUEUE" || true; } >"$QUEUE.tmp" && mv "$QUEUE.tmp" "$QUEUE"; fi   # front also moves a queued line
    queue_unlock; echo "queued ($cmd): $arg" ;;
  rm) queue_lock; grep -v "^$arg\b" "$QUEUE" >"$QUEUE.tmp" || true; mv "$QUEUE.tmp" "$QUEUE"; queue_unlock; echo "removed $arg" ;;
  *) echo "usage: queue.sh add|front|rm|list"; exit 2 ;;
esac
