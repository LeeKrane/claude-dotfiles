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
check start '{"hook_event_name":"SubagentStart","agent_type":"general-purpose"}' EMPTY
check other-event '{"hook_event_name":"Stop"}' EMPTY
check pretool '{"hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"prompt":"x"}}' EMPTY
check empty-stdin '' EMPTY
check bad-json 'not json' EMPTY
[ $fail = 0 ] && echo "ALL PASS"
exit $fail
