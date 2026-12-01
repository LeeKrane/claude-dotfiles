#!/usr/bin/env bash
hook="$(dirname "$0")/log-advisor.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export ADVISOR_METRICS_LOG="$tmp/log" ADVISOR_RECHECK_SECS=0
prompt='{"type":"user","uuid":"p1","message":{"content":"do x"}}'
slash='{"type":"user","uuid":"p2","message":{"content":"<command-message>x</command-message>"}}'
notif='{"type":"user","uuid":"n1","message":{"content":"<task-notification>done</task-notification>"}}'
meta='{"type":"user","isMeta":true,"message":{"content":"Another session said hi"}}'
toolres='{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}'
adv='{"type":"assistant","message":{"content":[{"type":"server_tool_use","name":"advisor","input":{}}]}}'
vwrite='{"type":"assistant","isVirtual":true,"message":{"content":[{"type":"tool_use","name":"Write","input":{}}]}}'
tool() { jq -nc --arg n "$1" '{type:"assistant",message:{content:[{type:"tool_use",name:$n,input:{}}]}}'; }
mk() { local n=$1; shift; printf '%s\n' "$@" > "$tmp/$n.jsonl"; }
fail=0
expect() {
  local tr=$1 assertion=$2 extra=$3
  [ -n "$extra" ] || extra='{}'
  : > "$ADVISOR_METRICS_LOG"
  jq -n --arg t "$tmp/$tr.jsonl" --argjson e "$extra" '{hook_event_name:"Stop",session_id:"s1",transcript_path:$t} + $e' | bash "$hook" 2>/dev/null
  [ $? = 0 ] || { echo "FAIL exit: $tr"; fail=1; return; }
  jq -e "$assertion" "$ADVISOR_METRICS_LOG" >/dev/null 2>&1 || { echo "FAIL $tr: $assertion"; cat "$ADVISOR_METRICS_LOG"; fail=1; }
}
mk adv_first "$prompt" "$adv" "$(tool Edit)"
mk adv_last "$prompt" "$(tool Edit)" "$adv"
mk three "$prompt" "$(tool Read)" "$(tool Read)" "$(tool Edit)" "$(tool Write)" "$(tool NotebookEdit)"
mk reads "$prompt" "$(tool Read)"
mk prev "$adv" "$prompt" "$(tool Edit)"
mk notif "$prompt" "$(tool Edit)" "$notif" "$(tool Edit)"
mk meta "$prompt" "$(tool Edit)" "$meta" "$(tool Edit)"
mk toolres "$prompt" "$(tool Edit)" "$toolres" "$(tool Edit)"
mk slash "$prompt" "$(tool Edit)" "$slash" "$(tool Edit)"
mk virt "$prompt" "$vwrite"
mk noprompt "$(tool Edit)"
mk lag "$prompt" "$(tool Edit)"
mk noisy "$prompt" "$(tool Edit)"; echo 'not json' >> "$tmp/noisy.jsonl"
: > "$tmp/empty.jsonl"
expect adv_first '.advisor == 1 and .mutations == 1 and .advisor_before_first_mutation == true'
expect adv_last '.advisor == 1 and .advisor_before_first_mutation == false'
expect three '.mutations == 3 and .tools == 5 and .advisor == 0 and .advisor_before_first_mutation == false'
expect reads '.mutations == 0 and .tools == 1 and .advisor_before_first_mutation == null'
expect prev '.advisor == 0 and .mutations == 1'
expect notif '.mutations == 2 and .turn == "p1"'
expect meta '.mutations == 2'
expect toolres '.mutations == 2'
expect slash '.mutations == 1 and .turn == "p2"'
expect virt '.mutations == 1'
expect noisy '.mutations == 1'
expect noprompt '.mutations == 1 and .turn == null'
expect adv_first '.event == "Stop" and .session_id == "s1" and .agent_id == null and has("ts") and .turn == "p1"'
expect adv_first '.agent_id == "a1" and .agent_type == "general-purpose"' '{"agent_id":"a1","agent_type":"general-purpose"}'
expect empty '.mutations == 0'
mk main "$prompt"
expect adv_first '.mutations == 1 and .advisor == 1' "$(jq -nc --arg t "$tmp/main.jsonl" --arg a "$tmp/adv_first.jsonl" '{transcript_path:$t, agent_transcript_path:$a}')"
(sleep 0.3; printf '%s\n' "$adv" >> "$tmp/lag.jsonl") &
ADVISOR_RECHECK_SECS=1 expect lag '.advisor == 1 and .advisor_before_first_mutation == false'
wait
: > "$ADVISOR_METRICS_LOG"
out=$(echo '{"transcript_path":"/nonexistent/t.jsonl"}' | bash "$hook" 2>&1); rc=$?
{ [ $rc = 0 ] && [ -z "$out" ] && [ ! -s "$ADVISOR_METRICS_LOG" ]; } || { echo "FAIL: missing transcript must be silent exit 0 with no row"; fail=1; }
out=$(echo 'not json' | bash "$hook" 2>&1); rc=$?
{ [ $rc = 0 ] && [ -z "$out" ]; } || { echo "FAIL: bad stdin must be silent exit 0: $out"; fail=1; }
out=$(jq -n --arg t "$tmp/adv_first.jsonl" '{transcript_path:$t}' | ADVISOR_METRICS_LOG=/nonexistent/dir/log bash "$hook" 2>&1); rc=$?
{ [ $rc = 0 ] && [ -z "$out" ]; } || { echo "FAIL: unwritable log must be silent exit 0: rc=$rc out=$out"; fail=1; }
[ $fail = 0 ] && echo "ALL PASS"
exit $fail
