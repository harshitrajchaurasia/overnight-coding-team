#!/usr/bin/env bash
# Ask the owner for input without blocking the 24/7 loop (an interactive question would stall the session until someone looks).
#   factory/ask-owner.sh "Which price for the Pro plan?"   → the "needs input" alert goes DOWN (Kuma mail / ntfy push) with the question
#   factory/ask-owner.sh --clear                           → all answered: alert UP again
#   factory/ask-owner.sh --status                          → print open questions
#   factory/ask-owner.sh --heartbeat                       → re-send the state (autopilot.sh does this every 10 min)
# Also add each question to the "Owner to-do" in your tracker, and keep working on something else meanwhile.
set -uo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
f="$STATE_DIR/needs-input"
summary() { local n; n=$(grep -c . "$f"); printf '%s open question(s). Latest: %s' "$n" "$(tail -1 "$f" | cut -c1-600)"; }
case "${1:-}" in
  --clear) rm -f "$f"; alert input up "No open questions"; echo "cleared" ;;
  --status) [ -s "$f" ] && cat "$f" || echo "no open questions" ;;
  --heartbeat) if [ -s "$f" ]; then KUMA_ONLY=1 alert input down "$(summary)"; else alert input up "No open questions"; fi ;;
  "") echo 'usage: ask-owner.sh "question" | --clear | --status | --heartbeat'; exit 2 ;;
  *) printf '%s  %s\n' "$(date -u +%Y-%m-%dT%H:%MZ)" "$(tr '\n' ' ' <<<"$*")" >>"$f"; alert input down "$(summary)"; echo "asked: the owner gets an alert" ;;
esac
