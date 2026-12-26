#!/usr/bin/env bash
# Autopilot: the factory and the master Claude session keep running 24/7 and resume after usage limits.
# Runs every 10 min from systemd (systemd/factory-autopilot.timer). Each run:
#   A. factory: re-queue runs that hit a Cursor limit (and pause 1 h); reap runs whose runner crashed; remove reviewed worktrees;
#      dispatch factory/queue.txt (up to FACTORY_RUNS at once, sandboxed ones need one of FACTORY_SLOTS); read-only audits on idle capacity.
#   B. master Claude session (tmux): restart it if it died; resume it after a usage-limit reset; nudge it if idle; dismiss a dialog left
#      open 2 h (Escape = decline, never approve); alert when it needs you.
# Off switch: touch $STATE_DIR/off      Status: bash factory/autopilot.sh status
set -uo pipefail
export PATH="${FACTORY_PATH:-$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin}"   # systemd has a bare PATH; agent/claude live in ~/.local/bin
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
root="$PROJECT_ROOT"; st="$STATE_DIR"; pause="$FACTORY_WT_DIR/.paused-until"; now=$(date +%s)

log_field() { sed -n "s/^$2: //p" "$1" | head -1; }   # <log> <field>: value of a "field: value" line the runner printed
finished() { grep -q '^elapsed:' "$1"; }
runner_alive() { local pid; pid="$(log_field "$1" pid)"; [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; }

if [ "${1:-}" = status ]; then
  echo "autopilot: $([ -f "$st/off" ] && echo OFF || echo on)   session $(cat "$st/session-id" 2>/dev/null)   pane $(cat "$st/pane" 2>/dev/null)"
  echo "claude: $(claude_alive && echo running || echo NOT running)   last nudge: $(cat "$st/last-nudge" 2>/dev/null || echo never)"
  echo "open questions for the owner: $(grep -c . "$st/needs-input" 2>/dev/null || echo 0)"
  [ -f "$pause" ] && [ "$(cat "$pause")" -gt "$now" ] && echo "factory dispatch PAUSED until $(date -d @"$(cat "$pause")" -u +%H:%MZ) (Cursor limit)"
  echo "factory runs running: $(running_runs) of $FACTORY_RUNS   sandbox slots in use: $(ls "$SLOTS" | tr '\n' ' ')(of $FACTORY_SLOTS)"
  echo "audits running: $(running_audits); untriaged findings: $(for f in "$FACTORY_WT_DIR"/findings/*.md; do [ -f "$f" ] && [ ! -f "$f.triaged" ] && echo x; done | wc -l)"
  echo "boot disk free: $(df --output=avail -h / | tail -1 | tr -d ' ')"
  echo "queue:"; grep -v '^\s*\(#\|$\)' "$QUEUE" | sed 's/^/  /'
  echo "finished, awaiting review (log → worktree):"
  for f in "$LOGS"/*.log; do [ -f "$f" ] && finished "$f" && [ ! -f "$f.reviewed" ] && echo "  $(basename "$f") → $(log_field "$f" worktree)"; done
  echo "crashed with work in the worktree, awaiting review:"
  for f in "$LOGS"/*.log.crashed; do [ -f "$f" ] && [ ! -f "${f%.crashed}.reviewed" ] && echo "  $(basename "$f") → $(log_field "$f" worktree)   (after review: touch ${f%.crashed}.reviewed)"; done
  echo "(mark reviewed: touch <log>.reviewed; free its sandbox: factory/sandbox.sh down <wt> <slot>)"
  exit 0
fi
bash "$FACTORY_DIR/ask-owner.sh" --heartbeat   # "Claude needs your input" monitor: down while a question is open
[ -f "$st/off" ] && { alert autopilot up "autopilot switched off by owner"; exit 0; }

free_sandbox_of() { # <worktree>: take down any sandbox slot it holds
  local s; for s in $(seq 1 9); do [ "$(cat "$SLOTS/$s" 2>/dev/null)" = "$1" ] && bash "$FACTORY_DIR/sandbox.sh" down "$1" "$s" >/dev/null 2>&1; done; return 0
}
remove_worktree() { # <worktree>: remove it and its branch
  local br; br="$(git -C "$1" branch --show-current 2>/dev/null)"
  git -C "$root" worktree remove --force "$1" 2>/dev/null || rm -rf -- "$1"
  git -C "$root" worktree prune; [ -n "$br" ] && git -C "$root" branch -D "$br" >/dev/null 2>&1; return 0
}
requeue_front() { queue_lock; { echo "$1"; cat "$QUEUE"; } >"$QUEUE.tmp" && mv "$QUEUE.tmp" "$QUEUE"; queue_unlock; }

# ---------- A1. finished runs that hit a Cursor limit: re-queue, clean up, pause dispatch 1 h ----------
for f in "$LOGS"/*.log; do
  [ -f "$f" ] && finished "$f" && [ ! -f "$f.checked" ] || continue
  touch "$f.checked"
  # A real limit stops the run early with almost no work; only short runs that mention a limit count.
  if grep -qiE "$LIMIT_RE" "$f" && [ "$(sed -n 's/^elapsed: \([0-9]*\)s/\1/p' "$f" | tail -1)" -lt 240 ]; then
    line="$(log_field "$f" queue-line)"; wt="$(log_field "$f" worktree)"
    echo $((now + 3600)) >"$pause"
    [ -n "$line" ] && requeue_front "$line"
    [ -n "$wt" ] && [ -d "$wt" ] && { free_sandbox_of "$wt"; remove_worktree "$wt"; }
    mv "$f" "$f.limit"; touch "$f.limit.reviewed"
  fi
done

# ---------- A2. crashed runners (incident 2026-11-28: a sandbox login timed out under load; another runner died mid-run) ----------
# Log without "elapsed:", runner pid gone, older than 2 min. No work in the worktree → free everything and re-queue (at most 2 retries).
# Work in the worktree → keep it and its sandbox for the superboss to review (log renamed *.log.crashed; status lists it).
for f in "$LOGS"/*.log; do
  [ -f "$f" ] || continue; finished "$f" && continue
  [ $(( now - $(stat -c %Y "$f") )) -lt 120 ] && continue
  runner_alive "$f" && continue
  line="$(log_field "$f" queue-line)"; wt="$(log_field "$f" worktree)"; id="${line%% *}"
  if [ -n "$wt" ] && [ -d "$wt" ] && [ -n "$(git -C "$wt" status --porcelain -- . ':!.factory' ':!.sandbox' 2>/dev/null)" ]; then
    mv "$f" "$f.crashed"; alert autopilot down "factory run $id crashed with work in $wt: review it"
    continue
  fi
  [ -n "$wt" ] && [ -d "$wt" ] && { free_sandbox_of "$wt"; remove_worktree "$wt"; }
  retries="$(ls "$LOGS/$id"-*.log.reaped 2>/dev/null | wc -l)"
  mv "$f" "$f.reaped"
  if [ -n "$line" ] && [ "$retries" -lt 2 ]; then requeue_front "$line"; echo "autopilot: $id crashed before doing work; re-queued (retry $((retries + 1)))"
  else alert autopilot down "factory run $id crashed $((retries + 1)) times before doing any work: see $f.reaped"; fi
done
# Slot files whose worktree is gone (removed by hand) block the queue forever: free them.
for sf in "$SLOTS"/*; do [ -f "$sf" ] && [ ! -d "$(cat "$sf")" ] && bash "$FACTORY_DIR/sandbox.sh" down "$(cat "$sf")" "$(basename "$sf")" >/dev/null 2>&1; done

# ---------- A3. housekeeping: reviewed runs lose their worktree (a disk once filled with 17 GB of old worktrees) ----------
for f in "$LOGS"/*.log "$LOGS"/*.log.crashed; do
  [ -f "$f" ] || continue; [ -f "${f%.crashed}.reviewed" ] || continue
  wt="$(log_field "$f" worktree)"; [ -n "$wt" ] && [ -d "$wt" ] || continue
  grep -qx "$wt" "$SLOTS"/* 2>/dev/null && continue   # sandbox still up: the reviewer takes it down first
  remove_worktree "$wt"
done
free_gb="$(df --output=avail -BG / | tail -1 | tr -dc 0-9)"
if [ "${free_gb:-0}" -lt 12 ] && command -v docker >/dev/null; then
  sudo -n docker builder prune -f --max-used-space 4GB >/dev/null 2>&1 && echo "autopilot: ${free_gb} GB free; pruned the Docker build cache"
fi

# ---------- A4. dispatch queued tasks ----------
paused=0; [ -f "$pause" ] && [ "$(cat "$pause")" -gt "$now" ] && paused=1
while [ "$paused" = 0 ] && [ "$(running_runs)" -lt "$FACTORY_RUNS" ]; do
  slots_used="$(ls "$SLOTS" | wc -l)"
  queue_lock
  # First task that can start now: nosandbox tasks always can; sandboxed ones need a free slot.
  line="$(grep -v '^\s*\(#\|$\)' "$QUEUE" | awk -v free=$(( FACTORY_SLOTS - slots_used )) '$4 == "nosandbox" || free > 0 { print; exit }')"
  [ -n "$line" ] && { grep -vxF "$line" "$QUEUE" >"$QUEUE.tmp"; mv "$QUEUE.tmp" "$QUEUE"; }
  queue_unlock
  [ -n "$line" ] || break
  read -r id model cap opt <<<"$line"
  [ -f "$root/factory/tasks/$id.md" ] || { echo "skip $id: no spec factory/tasks/$id.md" >&2; continue; }
  log="$LOGS/$id-$now.log"; echo "queue-line: $line" >"$log"
  ( cd "$root" && TIME_CAP_SEC=$(( ${cap:-60} * 60 )) NO_SANDBOX=$([ "${opt:-}" = nosandbox ] && echo 1 || echo 0) \
      setsid nohup nice -n 10 bash factory/run-task.sh "$id" "${model:-$WORKER_MODEL_DEFAULT}" >>"$log" 2>&1 </dev/null & )
  sleep 20   # let the runner claim its sandbox slot before counting again
done

# ---------- A5. read-only audits fill idle capacity (stalest area first, each at most every AUDIT_EVERY_SEC) ----------
if [ "$paused" = 0 ] && [ -d "$FACTORY_DIR/audits" ]; then
  audits_running="$(running_audits)"
  while [ "$audits_running" -lt "$AUDITS_MAX" ] && [ "$(running_runs)" -lt "$FACTORY_RUNS" ]; do
    pick=""; oldest=$now
    for b in "$FACTORY_DIR"/audits/*.md; do
      a="$(basename "$b" .md)"
      audit_running "$a" && continue
      last="$(ls -t "$FACTORY_WT_DIR/findings/$a-"*.md 2>/dev/null | head -1)"; t=0; [ -n "$last" ] && t="$(stat -c %Y "$last")"
      [ $(( now - t )) -lt "$AUDIT_EVERY_SEC" ] && continue
      [ "$t" -le "$oldest" ] && { oldest=$t; pick=$a; }
    done
    [ -n "$pick" ] || break
    ( cd "$root" && setsid nohup nice -n 15 bash factory/run-audit.sh "$pick" >>"$LOGS/audit-$pick-$now.out" 2>&1 </dev/null & )
    audits_running=$((audits_running + 1)); sleep 5
  done
fi

# ---------- B. master Claude session ----------
sid="$(cat "$st/session-id" 2>/dev/null)"; pane="$(cat "$st/pane" 2>/dev/null)"
if ! claude_alive; then
  restarts="$(awk -v t=$((now - 21600)) '$1 > t' "$st/restarts" 2>/dev/null | wc -l)"
  [ "$restarts" -ge 3 ] && { alert autopilot down "master Claude keeps dying (3 restarts in 6 h); needs you"; exit 0; }
  echo "$now" >>"$st/restarts"
  tmux has-session -t "$TMUX_SESSION" 2>/dev/null || tmux new-session -d -s "$TMUX_SESSION" -c "$root"
  resume=(--continue); [ -n "$sid" ] && resume=(--resume "$sid")
  tmux new-window -d -t "$TMUX_SESSION" -n claude -c "$root" -P -F '#{pane_id}' \
    "claude ${resume[*]} --permission-mode $CLAUDE_PERMISSION_MODE --name $CLAUDE_SESSION_NAME '$LOOP_PROMPT'" >"$st/pane"
  sleep 60
  claude_alive && alert autopilot up "restarted master Claude (tmux $TMUX_SESSION, window claude)" || alert autopilot down "could not restart master Claude"
  exit 0
fi
[ -n "$pane" ] && tmux display-message -p -t "$pane" '#{pane_current_command}' 2>/dev/null | grep -qx claude \
  || { alert autopilot up "Claude running, pane unknown (the next tick records it)"; exit 0; }
# Claude Code keeps the transcript under ~/.claude/projects/<cwd with / replaced by ->/<session-id>.jsonl
tr="$HOME/.claude/projects/$(sed 's#[/.]#-#g' <<<"$root")/$sid.jsonl"
idle=$(( now - $(stat -c %Y "$tr" 2>/dev/null || echo "$now") ))
screen="$(tmux capture-pane -p -t "$pane" -S -30 2>/dev/null)"
last="$(cat "$st/last-nudge" 2>/dev/null || echo 0)"
type_in() { tmux send-keys -t "$pane" -l "$1"; sleep 1; tmux send-keys -t "$pane" Enter; echo "$now" >"$st/last-nudge"; }
if [ "$idle" -lt "$IDLE_NUDGE_SEC" ]; then alert autopilot up "active (idle $((idle / 60)) min)"
elif grep -qiE "continuing automatically|limit reached|hit your .{0,12}limit|resets (at|in|[0-9])|limit has reset" <<<"$screen"; then
  # A session once sat 2 days behind a limit prompt. Read the reset time from the screen; once it has passed (or after 6 h idle if it
  # cannot be read), dismiss any limit menu with Escape (never Enter: a menu may offer paid extra usage) and type the continue prompt.
  rt="$(grep -oiE 'resets? (at )?[0-9]{1,2}(:[0-9]{2})? ?(am|pm)?' <<<"$screen" | tail -1 | sed -E 's/^resets? (at )?//I')"
  reset=0; [ -n "$rt" ] && reset="$(date -u -d "$rt" +%s 2>/dev/null || echo 0)"
  [ "$reset" -gt 0 ] && [ "$reset" -lt $(( now - 21600 )) ] && reset=$(( reset + 86400 ))   # "1:40am" seen at 23:00 means tomorrow
  due=0; { [ "$reset" -gt 0 ] && [ "$now" -ge $(( reset + 120 )) ]; } && due=1; [ "$idle" -ge 21600 ] && due=1
  if [ "$due" = 1 ] && [ $(( now - last )) -ge 1800 ]; then
    tmux send-keys -t "$pane" Escape; sleep 2
    type_in "Your usage limit has reset. Continue the task you were working on when the limit was reached (factory/AUTOPILOT.md). Do not stop."
    alert autopilot up "usage limit over: resumed master Claude"
  else alert autopilot up "waiting for Claude usage limit reset${rt:+ (resets $rt)}"; fi
elif grep -qiE 'esc to interrupt' <<<"$screen"; then alert autopilot up "busy (long-running step)"
elif grep -qiE 'enter to (select|confirm|submit)|do you want to|\(y/n\)|❯ [0-9]\.' <<<"$screen"; then
  if [ "$idle" -ge 7200 ] && [ $(( now - last )) -ge 3600 ]; then
    tmux send-keys -t "$pane" Escape; sleep 2
    type_in "A dialog was left open for 2 hours and was dismissed (declined). Continue with other work (factory/AUTOPILOT.md); ask the owner via factory/ask-owner.sh if it was needed."
    alert autopilot down "master Claude sat on a dialog 2 h in pane $pane: dismissed it and resumed"
  else alert autopilot down "master Claude waits on a dialog in tmux pane $pane"; fi
else
  if [ $(( now - last )) -lt 3600 ]; then alert autopilot down "master Claude idle $((idle / 60)) min and the last nudge did not take"
  else type_in "$LOOP_PROMPT"; alert autopilot up "nudged idle master Claude"; fi
fi
