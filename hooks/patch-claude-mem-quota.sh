#!/usr/bin/env bash
# SessionStart hook: stop claude-mem's worker from pausing on Claude usage limits.
# Disables the usage guard, zeroes the quota cooldown and the probe hold, and classifies a
# teamclaude gateway "temporarily limiting requests" reply as a quota error, not a retry loop.
# Patterns match values, not minified names. A build that no longer matches, or a
# result that fails node --check, is left alone. The worker restarts only on a change.

root="${CLAUDE_MEM_PATCH_ROOT:-$HOME/.claude/plugins/cache}"
id='[A-Za-z_$][A-Za-z0-9_$]*'
phrase='s#(/\^session limit reached\\b/\.test\(('$id')\)\|\|)#\1/temporarily limiting requests/.test(\2)||#'
guard='s#\{if\(('$id'\('$id'\))\)return\{abort:!1\};let#{if(!0||\1)return{abort:!1};let#'
cooldown='s#(function '$id'\(('$id')\)\{return) \2!==void 0&&'$id'\.has\(\2\)\?'$id':'$id'\}#\1 0}#'
probe='s#('$id')=5\*6e4,('$id'=new Map)#\1=0,\2#'

changed=0
for f in "$root"/*/claude-mem/*/scripts/worker-service.cjs; do
  [ -f "$f" ] || continue
  exprs=(-e "$guard" -e "$cooldown" -e "$probe")
  grep -q 'temporarily limiting requests' "$f" || exprs+=(-e "$phrase")
  tmp=$(mktemp --suffix=.cjs) || continue
  if sed -E "${exprs[@]}" "$f" > "$tmp" && ! cmp -s "$f" "$tmp" && node --check "$tmp" 2>/dev/null; then
    command cat "$tmp" > "$f" && changed=1 && echo "patched $f"
  fi
  rm -f "$tmp"
done

if [ "$changed" = 1 ] && [ -z "$CLAUDE_MEM_PATCH_NO_RESTART" ]; then
  port=$(jq -r '.CLAUDE_MEM_WORKER_PORT // "37700"' "$HOME/.claude-mem/settings.json" 2>/dev/null || echo 37700)
  curl -s -m 3 -X POST "http://127.0.0.1:${port:-37700}/api/admin/restart" >/dev/null 2>&1
fi
exit 0
