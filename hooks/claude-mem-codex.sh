#!/usr/bin/env bash
case $1 in context|session-init|observation|summarize) ;; *) exit 0 ;; esac
case "$PWD:$CODEX_HOME" in *claude-mem-codex-app-server-*) exit 0 ;; esac
command -v node >/dev/null || exit 0
dir=
for d in $(printf '%s\n' "$HOME"/.claude/plugins/cache/thedotmack/claude-mem/*/ | sort -V); do
  [ -f "$d/scripts/worker-service.cjs" ] && [ -f "$d/scripts/bun-runner.js" ] && [ ! -e "$d/.orphaned_at" ] && dir=${d%/}
done
[ -n "$dir" ] || exit 0
pid=$(jq -r .pid "$HOME/.claude-mem/worker.pid" 2>/dev/null)
[[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null || exit 0
CLAUDE_MEM_CODEX_HOOK=1 node "$dir/scripts/bun-runner.js" "$dir/scripts/worker-service.cjs" hook codex "$1"
exit 0
