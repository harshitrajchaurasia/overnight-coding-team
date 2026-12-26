#!/usr/bin/env bash
# Usage: factory/run-audit.sh <area>     (area = a file factory/audits/<area>.md holding the audit brief)
# Read-only audit of the main tree by the cheap model on idle capacity. `--mode ask` cannot edit files or run state-changing commands,
# so it is safe in the shared main tree. Findings go to $FACTORY_WT_DIR/findings/<area>-<UTC stamp>.md; the superboss triages them
# into specs or direct fixes (factory/AUTOPILOT.md step 3b) and then touches <findings file>.triaged.
set -uo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
snapshot_self "$@"
area="${1:?area}"; brief="$PROJECT_ROOT/factory/audits/$area.md"
[ -f "$brief" ] || { echo "no audit brief $brief"; exit 1; }
out="$FACTORY_WT_DIR/findings/$area-$(date -u +%Y%m%dT%H%M).md"
running="$FACTORY_WT_DIR/findings/.running-$area"; echo $$ >"$running"; trap 'rm -f "$running"' EXIT   # autopilot counts these
cd "$PROJECT_ROOT" || exit 1
{ echo "# Audit: $area ($(date -u +%FT%TZ), $AUDIT_MODEL, read-only, commit $(git rev-parse --short HEAD))"; echo; } >"$out"
timeout "${AUDIT_CAP_SEC:-2400}" agent -p --trust --mode ask --model "$AUDIT_MODEL" --output-format text \
"You are auditing ${PROJECT_NAME} (read ${WORKER_BRIEF:-CLAUDE.md} and the project CLAUDE.md first). Read-only: do not try to edit.
$(cat "$brief")
Rules for your report: at most 10 findings, most severe first. Each finding: a title line, severity (high/medium/low), the exact file:line,
what is wrong and why it matters, and a concrete fix. Verify each finding by reading the code; drop anything you are not sure of. No style nits,
no praise, nothing already listed in the tracker as a known limitation. If you find nothing real, say 'No findings.'" >>"$out" 2>&1
echo "audit $area → $out"
