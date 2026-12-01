#!/usr/bin/env bash
# SessionStart hook: make claude-mem's quota classifier treat a teamclaude gateway
# "temporarily limiting requests" reply as a quota pause instead of a retry loop.
# claude-mem 17 already has stock thresholds, 30-minute cooldown, quiet libsecret and a
# pinned chroma; claude-mem-account-switch.sh clears the pause when the account changes.
# The pattern matches a value, not a minified name. A build that no longer matches, or a
# result that fails node --check, is left alone. The worker restarts only on a change.

root="${CLAUDE_MEM_PATCH_ROOT:-$HOME/.claude/plugins/cache}"
anchor='(/\^session limit reached\\b/\.test\(([A-Za-z_$][A-Za-z0-9_$]*)\)\|\|)'

changed=0
for f in "$root"/*/claude-mem/*/scripts/worker-service.cjs; do
  [ -f "$f" ] || continue
  grep -q 'temporarily limiting requests' "$f" && continue
  tmp=$(mktemp --suffix=.cjs) || continue
  if sed -E "s#$anchor#\\1/temporarily limiting requests/.test(\\2)||#" "$f" > "$tmp" && ! cmp -s "$f" "$tmp" && node --check "$tmp" 2>/dev/null; then
    command cat "$tmp" > "$f" && changed=1 && echo "patched $f"
  fi
  rm -f "$tmp"
done

if [ "$changed" = 1 ] && [ -z "$CLAUDE_MEM_PATCH_NO_RESTART" ]; then
  port=$(jq -r '.CLAUDE_MEM_WORKER_PORT // "37700"' "$HOME/.claude-mem/settings.json" 2>/dev/null || echo 37700)
  curl -s -m 3 -X POST "http://127.0.0.1:${port:-37700}/api/admin/restart" >/dev/null 2>&1
fi
exit 0
