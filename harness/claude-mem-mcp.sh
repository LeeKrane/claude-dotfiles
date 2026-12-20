#!/usr/bin/env bash
dir=
for d in $(printf '%s\n' "$HOME"/.claude/plugins/cache/thedotmack/claude-mem/*/ | sort -V); do
  [ -f "$d/scripts/mcp-server.cjs" ] && [ ! -e "$d/.orphaned_at" ] && dir=${d%/}
done
[ -n "$dir" ] || { echo "claude-mem: not installed" >&2; exit 1; }
pid=$(jq -r .pid "$HOME/.claude-mem/worker.pid" 2>/dev/null)
[[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null || { echo "claude-mem: worker not running; start a Claude session first" >&2; exit 1; }
exec node "$dir/scripts/mcp-server.cjs"
