#!/usr/bin/env bash
exec 2>/dev/null
in=$(cat)
tp=$(jq -r '.agent_transcript_path // .transcript_path // empty' <<<"$in")
[ -f "$tp" ] || exit 0
log=$ADVISOR_METRICS_LOG
[ -n "$log" ] || log=$HOME/.claude/state/advisor-metrics.jsonl
secs=$ADVISOR_RECHECK_SECS
[ -n "$secs" ] || secs=1
row() { jq -Rnc --argjson in "$in" '[inputs | fromjson?] as $t
  | def real: .type == "user" and .isCompactSummary != true and .isMeta != true and (.message.content | type) == "string" and ((.message.content | startswith("<") | not) or (.message.content | startswith("<command-message>")));
  ($t | to_entries | map(select(.value | real)) | (last.key // -1)) as $s
  | [$t[$s + 1:][] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" or .type == "server_tool_use")] as $calls
  | ($calls | to_entries | map(select(.value.name | IN("Edit", "Write", "NotebookEdit"))) | .[0].key) as $m
  | ($calls | to_entries | map(select(.value.name == "advisor")) | .[0].key) as $a
  | {ts: (now | todate), event: $in.hook_event_name, session_id: $in.session_id, agent_id: $in.agent_id, agent_type: $in.agent_type,
     turn: (if $s >= 0 then $t[$s].uuid else null end),
     mutations: ($calls | map(select(.type == "tool_use" and (.name | IN("Edit", "Write", "NotebookEdit")))) | length),
     tools: ($calls | map(select(.type == "tool_use")) | length),
     advisor: ($calls | map(select(.name == "advisor")) | length),
     advisor_before_first_mutation: (if $m == null then null else ($a != null and $a < $m) end)}' "$tp"; }
r=$(row)
[ -n "$r" ] || exit 0
if jq -e '.mutations >= 1 and .advisor == 0' <<<"$r" >/dev/null; then
  sleep "$secs"
  r=$(row)
  [ -n "$r" ] || exit 0
fi
mkdir -p "$(dirname "$log")"
printf '%s\n' "$r" >> "$log"
exit 0
