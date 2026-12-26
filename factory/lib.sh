# factory/lib.sh: sourced by every factory script. Loads factory/factory.env, sets defaults, shared helpers.
# Scripts set FACTORY_DIR before sourcing (run-task.sh / run-audit.sh re-exec from a snapshot copy, so $0 is not the repo path).
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
[ -f "$FACTORY_DIR/factory.env" ] || { echo "missing $FACTORY_DIR/factory.env (copy factory.env.example and edit it)" >&2; exit 1; }
# shellcheck disable=SC1091
. "$FACTORY_DIR/factory.env"
: "${PROJECT_NAME:=app}" "${PROJECT_ROOT:=$(cd "$FACTORY_DIR/.." && pwd)}" "${APP_DIR:=.}"
: "${FACTORY_WT_DIR:=$HOME/factory-wt}" "${STATE_DIR:=$HOME/.config/factory-autopilot}"
: "${FACTORY_RUNS:=8}" "${FACTORY_SLOTS:=6}" "${SANDBOX_PORT_PREFIX:=33}"
: "${WORKER_MODEL_DEFAULT:=auto}" "${ESCALATE_MODEL:=claude-sonnet-5-5-high}" "${CRITIC_MODEL:=gpt-5.3-codex-high}" "${AUDIT_MODEL:=auto}"
: "${AUDITS_MAX:=2}" "${AUDIT_EVERY_SEC:=43200}" "${CI_CMD:=npm run ci:checks}" "${TMUX_SESSION:=dev}" "${CLAUDE_SESSION_NAME:=superboss}"
: "${CLAUDE_PERMISSION_MODE:=auto}" "${IDLE_NUDGE_SEC:=4500}" "${LOOP_PROMPT:=/loop Autopilot tick: read factory/AUTOPILOT.md and follow it.}"
LOGS="$FACTORY_WT_DIR/logs"; SLOTS="$FACTORY_WT_DIR/.slots"; QUEUE="$FACTORY_DIR/queue.txt"
mkdir -p "$LOGS" "$SLOTS" "$STATE_DIR" "$FACTORY_WT_DIR/findings" "$FACTORY_WT_DIR/patches"; touch "$QUEUE"
LIMIT_RE='usage limit|USAGE_LIMIT_EXCEEDED|rate.?limit|hit your .{0,20}limit|resource.?exhausted|out of (fast )?requests|quota'

# Path inside the app folder, as a git pathspec relative to the repo root.
app_path() { if [ "$APP_DIR" = . ]; then printf '%s' "$1"; else printf '%s/%s' "$APP_DIR" "$1"; fi; }

# alert <kind: autopilot|input> <up|down> <message>: Uptime Kuma push and/or ntfy; silent when neither is configured.
alert() {
  local kind="$1" status="$2" msg="$3" url=""
  [ "$kind" = input ] && url="${KUMA_INPUT_PUSH_URL:-}" || url="${KUMA_AUTOPILOT_PUSH_URL:-}"
  [ -n "$url" ] && { curl -fsS -m 15 -o /dev/null -G "${url%%\?*}" --data-urlencode "status=$status" --data-urlencode "msg=$msg" || echo "kuma push failed" >&2; }
  # ntfy: only real events (down, or a new question), not the 10-minute heartbeats (KUMA_ONLY=1).
  if [ -n "${NTFY_TOPIC:-}" ] && [ "$status" = down ] && [ -z "${KUMA_ONLY:-}" ]; then
    curl -fsS -m 15 -o /dev/null -H "Title: $PROJECT_NAME factory ($kind)" -d "$msg" "https://ntfy.sh/$NTFY_TOPIC" || echo "ntfy push failed" >&2
  fi
  return 0
}

# Queue edits are serialised with flock: the dispatcher, the superboss and the limit handler all rewrite queue.txt.
queue_lock() { exec 9>"$QUEUE.lock"; flock -w 30 9; }
queue_unlock() { flock -u 9; exec 9>&-; }

# Runs of THIS factory that are still going: dispatcher logs without "elapsed:" whose runner pid is alive (or that were started
# < 2 min ago and have not printed their pid yet). Counting by log, not by `pgrep run-task.sh`, keeps two factories on one machine apart
# and ignores processes that merely mention the script (a pgrep once counted editors and prompts and stalled the dispatcher).
running_runs() {
  local n=0 f pid
  for f in "$LOGS"/*.log; do
    [ -f "$f" ] || continue; grep -q '^elapsed:' "$f" && continue
    pid="$(sed -n 's/^pid: //p' "$f" | head -1)"
    if [ -n "$pid" ]; then kill -0 "$pid" 2>/dev/null && n=$((n + 1))
    elif [ $(( $(date +%s) - $(stat -c %Y "$f") )) -lt 120 ]; then n=$((n + 1)); fi
  done
  echo "$n"
}
# Audits of THIS factory that are running (run-audit.sh keeps a pid file per area while it runs).
running_audits() { local n=0 f; for f in "$FACTORY_WT_DIR"/findings/.running-*; do [ -f "$f" ] && kill -0 "$(cat "$f")" 2>/dev/null && n=$((n + 1)); done; echo "$n"; }
audit_running() { [ -f "$FACTORY_WT_DIR/findings/.running-$1" ] && kill -0 "$(cat "$FACTORY_WT_DIR/findings/.running-$1")" 2>/dev/null; }
# Is the superboss session alive? Its registered tmux pane runs claude; before it has registered, any claude process counts.
claude_alive() {
  local pane; pane="$(cat "$STATE_DIR/pane" 2>/dev/null)"
  if [ -n "$pane" ] && tmux display-message -p -t "$pane" '#{pane_id}' >/dev/null 2>&1; then
    tmux display-message -p -t "$pane" '#{pane_current_command}' 2>/dev/null | grep -qx claude
  else pgrep -x claude >/dev/null; fi
}

# Re-exec the calling long-running script from a snapshot copy. Bash reads scripts lazily while they run, so editing run-task.sh
# while 8 runs use it made one of them die with a syntax error after 3 good passes (incident 2026-11-28). Call as: snapshot_self "$@"
snapshot_self() {
  [ -n "${FACTORY_SNAPSHOT:-}" ] && return 0
  local snap; snap="$(mktemp -d "${TMPDIR:-/tmp}/factory-snap.XXXXXX")/$(basename "$0")"
  cp "$0" "$snap"
  FACTORY_SNAPSHOT=1 FACTORY_DIR="$FACTORY_DIR" exec bash "$snap" "$@"
}
