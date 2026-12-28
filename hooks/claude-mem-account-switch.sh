#!/usr/bin/env bash
# SessionStart and UserPromptSubmit hook: when teamclaude's Claude account changes, clear
# claude-mem's quota pause (cooldown file, stale quota_exhausted health) and restart the
# worker once so it forgets the old account's rate-limit windows. Silent; no-op when
# teamclaude does not answer.

dir="${CLAUDE_MEM_DIR:-$HOME/.claude-mem}"
mkdir -p "$dir/state"
exec 9>"$dir/state/account.lock"
flock -n 9 || exit 0

id=$(timeout 2 teamclaude status --json 2>/dev/null | jq -r '.currentAccounts.anthropic // empty' 2>/dev/null)
[ -n "$id" ] || exit 0
[ "$id" = "$(command cat "$dir/state/last-account" 2>/dev/null)" ] && exit 0

rm -f "$dir/quota-cooldown.json"
h="$dir/observer-health.json"
if [ -f "$h" ]; then
  tmp=$(mktemp) && jq 'with_entries(
    if .key == "consecutiveFailures" then .value = 0
    elif (.key | startswith("lastError")) or .key == "quotaCooldown" or .key == "failingSinceAt" then .value = null
    else . end)' "$h" > "$tmp" && command cat "$tmp" > "$h"
  rm -f "$tmp"
fi
printf '%s' "$id" > "$dir/state/last-account"

if [ -z "$CLAUDE_MEM_PATCH_NO_RESTART" ]; then
  port=$(jq -r '.CLAUDE_MEM_WORKER_PORT // "37700"' "$dir/settings.json" 2>/dev/null || echo 37700)
  curl -s -m 3 -X POST "http://127.0.0.1:${port:-37700}/api/admin/restart" >/dev/null 2>&1
fi
exit 0
