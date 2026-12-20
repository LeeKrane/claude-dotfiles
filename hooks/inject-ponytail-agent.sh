#!/usr/bin/env bash
in=$(cat)
message='Follow ponytail: smallest complete change, reuse existing code, no unrequested features, abstractions or comments, one small check for new logic; end by naming what you skipped unless the task fixes the reply format.'
case $(jq -r 'if .hook_event_name == "SubagentStart" then .agent_type else .tool_input.subagent_type end' <<<"$in") in
  Explore|explorer|Plan|plan|claude-code-guide|statusline-setup|*investigator|*reviewer) exit 0 ;;
esac
if jq -e '.hook_event_name == "SubagentStart"' <<<"$in" >/dev/null; then
  printf '%s\n' "$message"
  exit 0
fi
[ "$(jq -r '.tool_input.isolation // ""' <<<"$in")" = remote ] && exit 0
jq -e '.tool_input.prompt | test("follow ponytail"; "i")' <<<"$in" >/dev/null && exit 0
jq -c --arg message "$message" '{hookSpecificOutput:{hookEventName:"PreToolUse",updatedInput:(.tool_input | .prompt += ("\n\n" + $message))}}' <<<"$in"
