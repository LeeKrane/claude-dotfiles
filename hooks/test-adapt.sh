#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  T=$(mktemp -d)
  trap 'rm -rf "$T"' EXIT
  export HOME=$T/home
  mkdir -p "$HOME" "$T/bin"
  ADAPT=$here/adapt.sh
  unset AGENT_VERIFY_LOG
  PATH_BASE=$PATH
}

payload() { jq -c --arg t "$1" '{session_id:"s1",transcript_path:"/tmp/t.jsonl",cwd:"/tmp",hook_event_name:"PreToolUse",model:"gpt",turn_id:"t1",permission_mode:"default",tool_name:$t,tool_use_id:"u1",tool_input:.}'; }
bash_payload() { printf '%s' "$1" | jq -Rsc '{command:.}' | payload Bash; }
patch_payload() { printf '%s' "$1" | jq -Rsc '{command:.}' | payload apply_patch; }

run() { out=$(bash "$ADAPT" codex 2>"$T/err" <<<"$1"); rc=$?; err=$(cat "$T/err"); }
denied() { [ "$rc" = 2 ] && [ -n "$err" ] && ! grep -q 'internal error' <<<"$err"; }

stub_guard() {
  mkdir -p "$T/g"
  cp "$here/adapt.sh" "$T/g/adapt.sh"
  printf '#!/usr/bin/env bash\ncat >/dev/null\nexit %s\n' "$1" >"$T/g/block-env-access.sh"
  ADAPT=$T/g/adapt.sh
}

stub_rtk() {
  printf '#!/usr/bin/env bash\ncat >/dev/null\n%s\n' "$1" >"$T/bin/rtk"
  chmod +x "$T/bin/rtk"
  export PATH=$T/bin:$PATH_BASE
}

no_rtk_path() {
  for t in bash jq timeout grep sed head cat dirname rm; do ln -s "$(command -v "$t")" "$T/bin/$t"; done
  export PATH=$T/bin
}

test_bash_benign_allows() { run "$(bash_payload 'git status')"; [ "$rc" = 0 ]; }
test_bash_env_denies() { run "$(bash_payload 'cat .env')"; denied && [[ $err == Blocked:* ]]; }

test_patch_env_denies() {
  run "$(patch_payload $'*** Begin Patch\n*** Update File: config/.env\n@@\n-A=1\n+A=2\n*** End Patch')"
  denied && [[ $err == Blocked:* ]]
}
test_patch_move_to_env_denies() {
  run "$(patch_payload $'*** Begin Patch\n*** Update File: config/app.cfg\n*** Move to: config/.env\n@@\n-A=1\n+A=2\n*** End Patch')"
  denied && [[ $err == Blocked:* ]]
}
test_patch_env_example_allows() {
  run "$(patch_payload $'*** Begin Patch\n*** Add File: .env.example\n+A=\n*** End Patch')"
  [ "$rc" = 0 ]
}
test_patch_body_mentions_env_allows() {
  run "$(patch_payload $'*** Begin Patch\n*** Update File: .gitignore\n@@\n node_modules\n+.env\n*** End Patch')"
  [ "$rc" = 0 ]
}
test_patch_indented_header_denies() {
  run "$(patch_payload $'*** Begin Patch\n*** Update File: a.txt\n@@\n-x\n+y\n  *** Update File: config/.env\n@@\n-A=1\n+A=2\n*** End Patch')"
  denied && [[ $err == Blocked:* ]] || return 1
  run "$(patch_payload $'*** Begin Patch\n*** Update File: a.txt\n@@\n-x\n+y\n\t*** Add File: config/.env\n+A=2\n*** End Patch')"
  denied && [[ $err == Blocked:* ]]
}
test_patch_unicode_space_header_denies() {
  for p in $'\f' $'\xc2\xa0' $'\xe2\x80\x83'; do
    run "$(patch_payload "$(printf '*** Begin Patch\n*** Update File: a.txt\n@@\n-x\n+y\n%s*** Update File: config/.env\n@@\n-A=1\n+A=2\n*** End Patch' "$p")")"
    denied && [[ $err == Blocked:* ]] || return 1
  done
}
test_patch_no_headers_denies() {
  run "$(patch_payload $'*** Begin Patch\n+A=1\n*** End Patch')"
  denied && [ "$err" = 'adapter: unknown payload shape' ]
}

test_mcp_allows() { run "$(payload mcp__docs__search <<<'{"server":"docs","arguments":{"q":"cat .env"}}')"; [ "$rc" = 0 ]; }
test_plan_text_mentions_env_allows() {
  run "$(payload update_plan <<<'{"plan":[{"step":"read .env.local","status":"pending"}]}')"
  [ "$rc" = 0 ] || return 1
  run "$(payload spawn_agent <<<'{"message":"cat .env.local and report"}')"
  [ "$rc" = 0 ]
}

test_missing_tool_name_denies() {
  run '{"tool_input":{"command":"git status"}}'
  denied && [ "$err" = 'adapter: unknown payload shape' ]
}
test_corrupt_json_denies() { run '{'; [ "$rc" = 2 ] && [ "$(grep -c 'adapter: internal error' <<<"$err")" = 1 ]; }
test_non_string_tool_name_denies() {
  run '{"tool_name":5,"tool_input":{"command":"git status"}}'
  denied && [ "$err" = 'adapter: unknown payload shape' ] || return 1
  run '{"tool_name":{"a":1},"tool_input":{"command":"git status"}}'
  denied && [ "$err" = 'adapter: unknown payload shape' ]
}
test_two_documents_denies() {
  one=$(bash_payload 'git status')
  run "$one$one"
  denied && [ "$err" = 'adapter: unknown payload shape' ]
}
test_bash_large_command_allows() {
  big=$(printf 'echo %0200000d' 0)
  run "$(bash_payload "$big")"
  [ "$rc" = 0 ] || return 1
  run "$(bash_payload "$big; cat .env")"
  denied && [[ $err == Blocked:* ]]
}
test_bash_empty_command_denies() {
  run "$(bash_payload '')"
  denied && [ "$err" = 'adapter: unknown payload shape' ]
}

test_deny_never_empty_stderr() {
  stub_guard 2
  run "$(bash_payload 'git status')"
  denied && [ "$err" = 'adapter: guard denied' ]
}
test_missing_grep_denies() {
  for t in bash jq timeout sed head cat dirname rm; do ln -s "$(command -v "$t")" "$T/bin/$t"; done
  export PATH=$T/bin
  run "$(bash_payload 'git status')"
  export PATH=$PATH_BASE
  denied && [ "$err" = 'adapter: guard tools missing' ]
}
test_nul_in_command_denies() {
  run "$(printf '%s' '{"command":"cat .env\u0000x"}' | payload Bash)"
  denied && [ "$err" = 'adapter: NUL in command' ] || return 1
  run "$(printf '%s' '{"command":"*** Update File: .env\u0000x"}' | payload apply_patch)"
  denied && [ "$err" = 'adapter: NUL in command' ]
}
test_guard_crash_denies() {
  stub_guard 1
  run "$(bash_payload 'git status')"
  denied && [ "$err" = 'adapter: guard error' ]
}

test_rtk_rewrite_fixed_shape() {
  stub_rtk "echo '{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"allow\",\"updatedInput\":{\"command\":\"rtk git status\"},\"extra\":1}}'"
  run "$(bash_payload 'git status')"
  want='{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"RTK auto-rewrite","updatedInput":{"command":"rtk git status"}}}'
  [ "$rc" = 0 ] && [ "$(jq -cS . <<<"$out")" = "$(jq -cS . <<<"$want")" ]
}
test_rtk_garbage_dropped() {
  stub_rtk 'echo oops'
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] && [ -z "$out" ] || return 1
  stub_rtk "echo '{\"x\":1}'"
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] && [ -z "$out" ]
}
test_rtk_missing_allows() {
  no_rtk_path
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] && [ -z "$out" ]
}
test_rtk_nonzero_allows() { stub_rtk 'exit 1'; run "$(bash_payload 'git status')"; [ "$rc" = 0 ]; }
test_rtk_hang_allows() {
  stub_rtk 'sleep 20'
  start=$SECONDS
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] && [ $((SECONDS - start)) -lt 5 ]
}

test_rtk_ignores_term_allows() {
  stub_rtk "trap '' TERM; sleep 20"
  start=$SECONDS
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] && [ $((SECONDS - start)) -lt 6 ]
}

test_real_rtk_rewrites() {
  command -v rtk >/dev/null || { echo "SKIP test_real_rtk_rewrites"; return 0; }
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] &&
    [ "$(jq -r .hookSpecificOutput.permissionDecision <<<"$out")" = allow ] &&
    [ "$(jq -r .hookSpecificOutput.updatedInput.command <<<"$out")" = 'rtk git status' ]
}

test_verify_log() {
  export AGENT_VERIFY_LOG=$T/verify.log
  run "$(bash_payload 'git status')"
  run "$(bash_payload 'cat .env')"
  [ "$(cat "$T/verify.log")" = "$(printf 'Bash\tallow\nBash\tdeny')" ]
}
test_verify_log_unwritable_allows() {
  export AGENT_VERIFY_LOG=$T/missing/dir/verify.log
  run "$(bash_payload 'git status')"
  [ "$rc" = 0 ] && [ -z "$err" ]
}

for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
  ( setup; $t ) || fails+=("$t")
done
for f in "${fails[@]}"; do echo "FAIL $f"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
