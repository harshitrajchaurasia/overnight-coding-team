#!/usr/bin/env bash
# Isolated app sandbox for ONE factory worktree (workers test their own UI before the superboss reviews).
#   factory/sandbox.sh up   <worktree> <slot 1-9>   → claims the slot, calls factory/project/sandbox-up.sh <wt> <slot> <port>
#   factory/sandbox.sh down <worktree> <slot>       → calls factory/project/sandbox-down.sh <wt> <slot> <port>, frees the slot
# The slot files ($FACTORY_WT_DIR/.slots/<n>, content = worktree path) are how the dispatcher counts free sandboxes.
# The project adapter does the real work (own DB, seed, dev server on the port, signed-in test users, .sandbox/README.md for the worker).
set -euo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
cmd="${1:?up|down}"; wt="$(cd "${2:?worktree}" 2>/dev/null && pwd || echo "$2")"; slot="${3:?slot 1-9}"
[[ "$slot" =~ ^[1-9]$ ]] || { echo "slot must be 1-9"; exit 2; }
port="${SANDBOX_PORT_PREFIX}${slot}0"; adapters="$PROJECT_ROOT/factory/project"

stop_port() { # anything still listening on the slot's port (a crashed dev server)
  local p; p="$(ss -ltnpH "sport = :$port" 2>/dev/null | grep -oP 'pid=\K[0-9]+' | head -1 || true)"
  [ -n "$p" ] && kill "$p" 2>/dev/null || true
}

if [ "$cmd" = down ]; then
  [ -f "$wt/.sandbox/pid" ] && { kill -- "-$(cat "$wt/.sandbox/pid")" 2>/dev/null || true; rm -f "$wt/.sandbox/pid"; }
  [ -x "$adapters/sandbox-down.sh" ] && bash "$adapters/sandbox-down.sh" "$wt" "$slot" "$port" || true
  stop_port
  rm -f "$SLOTS/$slot"
  echo "sandbox $slot down"
  exit 0
fi
[ "$cmd" = up ] || { echo "usage: sandbox.sh up|down <worktree> <slot>"; exit 2; }
if [ -f "$SLOTS/$slot" ] && [ "$(cat "$SLOTS/$slot")" != "$wt" ]; then echo "slot $slot is in use by $(cat "$SLOTS/$slot")"; exit 3; fi
echo "$wt" >"$SLOTS/$slot"
mkdir -p "$wt/.sandbox"; chmod 700 "$wt/.sandbox"
stop_port
[ -x "$adapters/sandbox-up.sh" ] || { echo "no factory/project/sandbox-up.sh: write the adapter (factory/project/README.md) or queue tasks with nosandbox"; exit 1; }
if ! bash "$adapters/sandbox-up.sh" "$wt" "$slot" "$port"; then
  echo "sandbox $slot failed to start; freeing the slot"; bash "$0" down "$wt" "$slot" >/dev/null 2>&1 || true; exit 1
fi
echo "sandbox $slot up: http://localhost:$port"
