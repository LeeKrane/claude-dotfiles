#!/usr/bin/env bash
exec 2>/dev/null
in=$(cat)
text='If this task is non-trivial (three or more edits, several files, or an approach you have not settled), call advisor before your first tool call and again before you finish. Skip it for typo-sized or purely reactive work.'
event=$(jq -r '.hook_event_name // empty' <<<"$in")
case $event in
  UserPromptSubmit|SubagentStart) ;;
  *) exit 0 ;;
esac
case $(jq -r '.agent_type // ""' <<<"$in") in
  Explore|Plan|claude-code-guide|statusline-setup|*investigator|*reviewer|*builder) exit 0 ;;
esac
jq -nc --arg e "$event" --arg t "$text" '{hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'
exit 0
