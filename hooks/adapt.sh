#!/usr/bin/env bash
set -eE -o pipefail
tool=
log() { [ -z "${AGENT_VERIFY_LOG:-}" ] || { printf '%s\t%s\n' "$tool" "$1" >>"$AGENT_VERIFY_LOG"; } 2>/dev/null || true; }
deny() { log deny; echo "$1" >&2; exit 2; }
trap '[ "$BASH_SUBSHELL" = 0 ] || exit 2; deny "adapter: internal error"' ERR
here="$(cd "$(dirname "$0")" && pwd)"

payload=$(jq -sc 'select(length == 1 and (.[0] | type) == "object") | .[0]')
[ -n "$payload" ] || deny "adapter: unknown payload shape"
tool=$(jq -r '.tool_name | strings' <<<"$payload")
[ -n "$tool" ] || deny "adapter: unknown payload shape"
jq -e '.tool_input.command | strings | explode | any(. == 0)' <<<"$payload" >/dev/null && deny "adapter: NUL in command"

case $tool in
  Bash) c=$(jq -r '.tool_input.command // empty' <<<"$payload") ;;
  apply_patch) c=$(jq -r '.tool_input.command // empty | split("\n")[] | select(test("\\*\\*\\* (Add File|Update File|Delete File|Move to): "))' <<<"$payload") ;;
  *) log allow; exit 0 ;;
esac
[ -n "$c" ] || deny "adapter: unknown payload shape"

command -v grep >/dev/null && command -v sed >/dev/null || deny "adapter: guard tools missing"

rc=0
err=$(trap - ERR; printf '%s' "$c" | jq -Rsc '{tool_name:"Bash",tool_input:{command:.}}' | bash "$here/block-env-access.sh" 2>&1 >/dev/null) || rc=$?
case $rc in
  0) ;;
  2) deny "${err:-adapter: guard denied}" ;;
  *) deny "adapter: guard error" ;;
esac

trap - ERR
set +e
log allow
[ "$tool" = Bash ] && command -v rtk >/dev/null || exit 0
cmd=$(timeout -k 1 3 rtk hook codex <<<"$payload" 2>/dev/null | jq -r '.hookSpecificOutput.updatedInput.command | select(type == "string" and length > 0)' 2>/dev/null)
[ -z "$cmd" ] || jq -nc --arg c "$cmd" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"allow",permissionDecisionReason:"RTK auto-rewrite",updatedInput:{command:$c}}}'
exit 0
