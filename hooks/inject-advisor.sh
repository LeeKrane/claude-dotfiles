#!/usr/bin/env bash
exec 2>/dev/null
in=$(cat)
text='If this task is non-trivial (three or more edits, several files, or an approach you have not settled), call advisor before your first tool call and again before you finish. Skip it for typo-sized or purely reactive work.'
[ "$(jq -r '.hook_event_name // empty' <<<"$in")" = UserPromptSubmit ] || exit 0
jq -nc --arg t "$text" '{hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:$t}}'
exit 0
