#!/usr/bin/env bash
# Usage: factory/gate.sh <worktree> <task-id> <model> <pass> [sandbox-port]
# The factory's verifier. Runs in the worker's worktree AFTER the agent stops and never trusts the agent's own report: re-runs CI and
# the changed E2E specs, scans the diff for shortcuts, checks tests were not weakened, and reads the results file's Done-when checklist.
# Writes <wt>/.factory/gate-<pass>.md; first line "GATE PASS" or "GATE FAIL". Exit 0 = pass.
set -uo pipefail
FACTORY_DIR="${FACTORY_DIR:-$(cd "$(dirname "$0")" && pwd)}"
# shellcheck source=lib.sh
. "$FACTORY_DIR/lib.sh"
wt="${1:?worktree}"; id="${2:?task id}"; model="${3:?model}"; pass="${4:?pass}"; port="${5:-}"
cd "$wt" || exit 2
mkdir -p .factory; rep=".factory/gate-$pass.md"; body="$(mktemp)"; fail=0
add() { printf '%s\n' "$@" >>"$body"; }
bad() { fail=1; add "- ❌ $*"; }
ok() { add "- ✅ $*"; }

# 1. CI (lint + typecheck + unit tests), run by us.
if (cd "$APP_DIR" && timeout 900 bash -c "$CI_CMD") >".factory/ci-$pass.log" 2>&1; then ok "$CI_CMD passed (verifier run)"
else
  bad "$CI_CMD FAILED (verifier run). The errors:"
  add '```' "$(grep -nE "error|Error|✖|failed|not ok|FAIL" ".factory/ci-$pass.log" | grep -v "^.*0 errors" | head -40)" '```'
fi

# 2. Shortcuts in added code (also catches writes made through the shell, which the edit hook cannot see).
guard="$PROJECT_ROOT/.cursor/hooks/factory_guard.py"   # the main repo's copy: older worktrees may not have the latest
sc="$(python3 "$guard" --scan HEAD 2>&1)"
if [ -n "$sc" ]; then bad "shortcuts in the added code (write the real code instead):"; add "$sc"; else ok "no shortcuts (TODO, any, suppressions, stubs, skipped/focused tests, ellipsis comments)"; fi

# 3. Tests not weakened: deleted test files fail; fewer assertions in a test file is flagged for the reviewer.
test_specs=()
for g in ${UNIT_TEST_GLOBS:-} ${E2E_GLOB:-}; do test_specs+=("$(app_path "$g")"); done
if [ "${#test_specs[@]}" -gt 0 ]; then
  del="$(git diff --name-only --diff-filter=D HEAD -- "${test_specs[@]}" 2>/dev/null)"
  [ -n "$del" ] && bad "test files deleted (restore them; fix the code instead): $(echo $del)"
  weak=""
  for f in $(git diff --name-only --diff-filter=M HEAD -- "${test_specs[@]}" 2>/dev/null); do
    r="$(git diff HEAD -- "$f" | grep -cE '^-[^-].*(expect\(|assert[.(]|should\.)')"; a="$(git diff HEAD -- "$f" | grep -cE '^\+[^+].*(expect\(|assert[.(]|should\.)')"
    [ "$r" -gt "$a" ] && weak="$weak $f(-$r/+$a)"
  done
  [ -n "$weak" ] && add "- ⚠️ fewer assertions than before (reviewer will check this was justified in the results file):$weak"
fi

# 4. Migrations: at most one new one per task (parallel runs each creating several makes merging a mess).
if [ -n "${MIGRATIONS_GLOB:-}" ]; then
  nm="$(git ls-files --others --exclude-standard -- "$(app_path "$MIGRATIONS_GLOB")" | wc -l)"
  [ "$nm" -gt 1 ] && bad "$nm new migrations; the rule is one per task (delete them and generate one)"
fi

# 5. The worker's checklist: every requirement listed, ticked, with evidence.
res="factory/results/${id}-${model}.md"
if [ ! -f "$res" ]; then bad "results file $res is missing (create it from factory/results/TEMPLATE.md)"
else
  cl="$(awk '/^## Done-when checklist/{f=1;next} /^## /{f=0} f' "$res")"
  total="$(grep -cE '^\s*- \[[ xX]\]' <<<"$cl")"; open="$(grep -cE '^\s*- \[ \]' <<<"$cl")"
  noev="$(grep -E '^\s*- \[[xX]\]' <<<"$cl" | grep -viE 'evidence:' | head -5)"
  if [ "$total" -lt 3 ]; then bad "the Done-when checklist in $res has $total items; list every requirement of the spec's Goal and Done when (split compound ones)"
  else
    [ "$open" -gt 0 ] && { bad "$open checklist items are not done:"; add "$(grep -E '^\s*- \[ \]' <<<"$cl")"; }
    [ -n "$noev" ] && { bad "ticked items without '— evidence: …' (say how you verified each):"; add "$noev"; }
    [ "$open" -eq 0 ] && [ -z "$noev" ] && ok "checklist: $total items, all ticked with evidence"
  fi
fi

# 6. E2E specs the worker added or changed, run by us against the worker's sandbox.
if [ -n "${E2E_GLOB:-}" ] && [ -n "${E2E_CMD:-}" ]; then
  eg="$(app_path "$E2E_GLOB")"
  specs="$( { git diff --name-only HEAD -- "$eg"; git ls-files --others --exclude-standard -- "$eg"; } | sort -u | sed "s#^$APP_DIR/##")"
  if [ -n "$specs" ] && [ -n "$port" ]; then
    if (cd "$APP_DIR" && PORT="$port" SPECS="$(echo $specs)" timeout 1200 bash -c "$E2E_CMD") >".factory/e2e-$pass.log" 2>&1; then
      ok "E2E passed on the sandbox (verifier run): $(echo $specs)"
      grep -qE "[0-9]+ skipped" ".factory/e2e-$pass.log" && add "- ⚠️ some E2E tests skipped: $(grep -oE '[0-9]+ skipped' ".factory/e2e-$pass.log" | tail -1) (check they are the production-only ones)"
    else
      bad "E2E FAILED on the sandbox (verifier run):"
      add '```' "$(grep -E "^\s+[0-9]+\) |Error:|Expected|Received|›" ".factory/e2e-$pass.log" | head -30)" '```'
    fi
  elif [ -n "$specs" ]; then add "- ⚠️ E2E specs changed but no sandbox (nosandbox run): $(echo $specs) not run"
  fi
fi

# 7. Context compression and guard blocks so far (information for the reviewer; not a failure by itself).
ev=".factory/events.jsonl"
if [ -f "$ev" ]; then
  nc="$(grep -c '"preCompact"' "$ev")"; nb="$(grep -c '"guardBlocked"' "$ev")"
  add "- ℹ️ so far: context summaries (preCompact) $nc, shortcut edits refused by the guard $nb"
fi

{ [ "$fail" = 0 ] && echo "GATE PASS" || echo "GATE FAIL"; echo; echo "Verifier report, pass $pass ($(date -u +%FT%TZ))"; cat "$body"; } >"$rep"
rm -f "$body"; cat "$rep"; exit "$fail"
