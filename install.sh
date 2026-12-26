#!/usr/bin/env bash
# Install the development factory into a project checkout.
#   bash install.sh <project-root>            → copies the kit files in (never overwrites existing files), checks prerequisites
#   bash install.sh <project-root> --timer    → also renders and installs the systemd timer (asks before enabling)
# Safe to re-run. It does NOT start anything without asking, and it changes nothing outside <project-root> except the systemd units with --timer.
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"; root="$(cd "${1:?usage: install.sh <project-root> [--timer]}" && pwd)"; mode="${2:-}"
say() { printf '%s\n' "$*"; }
copy() { # <src rel to kit> <dst rel to root>
  local s="$kit/$1" d="$root/$2"
  if [ -e "$d" ]; then say "  keep   $2 (exists)"; else mkdir -p "$(dirname "$d")"; cp -a "$s" "$d"; say "  add    $2"; fi
}
say "== prerequisites"
miss=0
for c in git bash python3 tmux flock curl; do command -v "$c" >/dev/null && say "  ok     $c" || { say "  MISSING $c"; miss=1; }; done
command -v agent >/dev/null && say "  ok     agent (Cursor CLI)" || { say "  MISSING agent: install the Cursor CLI (curl https://cursor.com/install -fsS | bash) and run 'agent login'"; miss=1; }
command -v claude >/dev/null && say "  ok     claude (Claude Code)" || { say "  MISSING claude: install Claude Code and log in"; miss=1; }
command -v node >/dev/null && say "  ok     node" || say "  note   node not found (only needed by the Next.js example adapters)"
git -C "$root" rev-parse --git-dir >/dev/null 2>&1 || { say "  $root is not a git repository"; exit 1; }

say "== files"
for f in factory/lib.sh factory/run-task.sh factory/gate.sh factory/sandbox.sh factory/autopilot.sh factory/ask-owner.sh factory/run-audit.sh \
         factory/queue.sh factory/AUTOPILOT.md factory/factory.env.example factory/queue.txt.example factory/project/README.md \
         factory/results/TEMPLATE.md factory/tasks/TEMPLATE.md .cursor/rules/factory-quality.mdc .cursor/hooks/factory_guard.py; do copy "$f" "$f"; done
[ -e "$root/.cursor/hooks.json" ] && say "  MERGE  .cursor/hooks.json exists: add the entries from $kit/.cursor/hooks.json by hand" || copy .cursor/hooks.json .cursor/hooks.json
for f in "$kit"/factory/audits/*.md; do copy "factory/audits/$(basename "$f")" "factory/audits/$(basename "$f")"; done
copy docs/FACTORY.md docs/FACTORY.md; copy docs/LESSONS.md docs/FACTORY-LESSONS.md
[ -e "$root/factory/factory.env" ] || { cp "$kit/factory/factory.env.example" "$root/factory/factory.env"
  sed -i "s|^PROJECT_ROOT=.*|PROJECT_ROOT=$root   # the main checkout|" "$root/factory/factory.env"; say "  add    factory/factory.env (EDIT IT)"; }
touch "$root/factory/queue.txt"; chmod +x "$root"/factory/*.sh "$root/.cursor/hooks/factory_guard.py"
if [ -f "$root/.gitignore" ]; then
  while read -r l; do [ -z "$l" ] || [[ "$l" == \#* ]] || grep -qxF "$l" "$root/.gitignore" || { echo "$l" >>"$root/.gitignore"; say "  .gitignore += $l"; }; done <"$kit/templates/gitignore-additions.txt"
else cp "$kit/templates/gitignore-additions.txt" "$root/.gitignore"; fi
say "  adapters: write factory/project/{worktree-setup,sandbox-up,sandbox-down}.sh (examples: $kit/factory/examples/)"

if [ "$mode" = --timer ]; then
  say "== systemd timer"
  name="$(. "$root/factory/factory.env" 2>/dev/null; echo "${PROJECT_NAME:-app}")-factory-autopilot"
  tmp="$(mktemp -d)"
  for u in service timer; do sed -e "s#@USER@#$(id -un)#g" -e "s#@ROOT@#$root#g" -e "s#@HOME@#$HOME#g" "$kit/systemd/factory-autopilot.$u" >"$tmp/$name.$u"; done
  sed -i "s#factory-autopilot.service#$name.service#" "$tmp/$name.timer"
  say "  rendered $tmp/$name.service and .timer"
  read -r -p "  install and enable $name.timer now (needs sudo)? [y/N] " a
  if [ "$a" = y ]; then sudo cp "$tmp/$name.service" "$tmp/$name.timer" /etc/systemd/system/; sudo systemctl daemon-reload; sudo systemctl enable --now "$name.timer"; say "  enabled. Status: systemctl list-timers $name.timer"
  else say "  skipped. Later: sudo cp $tmp/$name.* /etc/systemd/system/ && sudo systemctl daemon-reload && sudo systemctl enable --now $name.timer"; fi
fi
[ "$miss" = 0 ] || say "== some prerequisites are missing (see above)"
say "== next: read README.md 'Setup' steps 3-8 (edit factory/factory.env, write the adapters, smoke task, timer, /loop)"
