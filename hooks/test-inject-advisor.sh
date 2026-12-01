#!/usr/bin/env bash
hook="$(dirname "$0")/inject-advisor.sh"
fail=0
check() {
  local name=$1 input=$2 assertion=$3 out rc
  out=$(printf '%s' "$input" | bash "$hook" 2>&1); rc=$?
  [ $rc = 0 ] || { echo "FAIL exit $rc: $name"; fail=1; return; }
  if [ "$assertion" = EMPTY ]; then
    [ -z "$out" ] || { echo "FAIL want empty: $name: $out"; fail=1; }
  else
    jq -e "$assertion" <<<"$out" >/dev/null 2>&1 || { echo "FAIL $name: $assertion: $out"; fail=1; }
  fi
}
check ups '{"hook_event_name":"UserPromptSubmit","prompt":"hi"}' '.hookSpecificOutput | .hookEventName == "UserPromptSubmit" and (.additionalContext | test("call advisor"))'
check start '{"hook_event_name":"SubagentStart","agent_type":"general-purpose"}' '.hookSpecificOutput | .hookEventName == "SubagentStart" and (.additionalContext | test("call advisor"))'
check start-empty-type '{"hook_event_name":"SubagentStart","agent_type":""}' '.hookSpecificOutput.hookEventName == "SubagentStart"'
check start-explore '{"hook_event_name":"SubagentStart","agent_type":"Explore"}' EMPTY
check start-plan '{"hook_event_name":"SubagentStart","agent_type":"Plan"}' EMPTY
check start-investigator '{"hook_event_name":"SubagentStart","agent_type":"caveman:cavecrew-investigator"}' EMPTY
check start-reviewer '{"hook_event_name":"SubagentStart","agent_type":"caveman:cavecrew-reviewer"}' EMPTY
check start-builder '{"hook_event_name":"SubagentStart","agent_type":"caveman:cavecrew-builder"}' EMPTY
check other-event '{"hook_event_name":"Stop"}' EMPTY
check pretool '{"hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"prompt":"x"}}' EMPTY
check empty-stdin '' EMPTY
check bad-json 'not json' EMPTY
[ $fail = 0 ] && echo "ALL PASS"
exit $fail
