#!/usr/bin/env bash
# Example: Node app in APP_DIR. Hard-link node_modules from the main checkout (instant, no extra disk). Turbopack rejects a node_modules
# symlinked from outside the project, so hard links, not a symlink.
set -euo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"; . "$FACTORY_DIR/lib.sh"
wt="${1:?worktree}"
[ -d "$wt/$APP_DIR/node_modules" ] || cp -al "$PROJECT_ROOT/$APP_DIR/node_modules" "$wt/$APP_DIR/node_modules"
