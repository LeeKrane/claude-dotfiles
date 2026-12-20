#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  T=$(mktemp -d)
  trap 'rm -rf "$T"' EXIT
  PATH_BASE=$PATH
  export HOME=$T/home CODEX_HOME=$T/home/.codex REPO=$T/repo STUB_DIR=$T/stub SHELL
  SHELL=$(command -v bash)
  H=$T/h
  mkdir -p "$HOME/.claude" "$CODEX_HOME" "$REPO/harness/codex" "$REPO/skills/alpha" "$REPO/skills/beta/agents" "$STUB_DIR" "$T/bin" "$H"
  export PATH=$T/bin:$PATH_BASE
  mkdir -p "$CODEX_HOME/plugins/cache/mkt/superpowers" "$CODEX_HOME/caveman"
  ln -s "$here/../hooks" "$HOME/.claude/hooks"
  for s in verify sync lint-skills merge-json last-session; do ln -s "$here/$s.sh" "$H/$s.sh"; done

  printf '## One\n\nx\n\n## Two\n\ny\n' >"$REPO/harness/AGENTS.md"
  printf 'alpha\nbeta\n' >"$REPO/harness/skills.allow"
  cp "$here/codex/hooks.json" "$REPO/harness/codex/hooks.json"
  echo '{}' >"$REPO/settings.json"
  printf -- '---\nname: alpha\n---\n' >"$REPO/skills/alpha/SKILL.md"
  printf -- '---\nname: beta\n---\n' >"$REPO/skills/beta/SKILL.md"
  printf 'policy:\n  allow_implicit_invocation: false\n' >"$REPO/skills/beta/agents/openai.yaml"

  cat >"$T/bin/codex" <<'EOF'
#!/usr/bin/env bash
: harness/run.sh
echo "${HARNESS_VERIFYING-unset}" >>"$STUB_DIR/verifying"
[ "${HARNESS_PRINT_STAMP:-}" = 1 ] && { [ -f "$STUB_DIR/nostamp" ] || echo "stub 123"; exit 0; }
case $1 in
  --version) echo "codex-cli 0.0.0" ;;
  debug)
    echo 'run: this codex build is not verified' >&2
    [ -f "$STUB_DIR/notjson" ] && { echo 'not json'; exit 0; }
    { cat "$STUB_DIR/prompt.txt"; [ -f CLAUDE.md ] && [ ! -f "$STUB_DIR/nofallback" ] && cat CLAUDE.md; } | jq -Rs '[{type:"message",role:"developer",content:[{type:"input_text",text:.}]}]' ;;
  mcp) cat "$STUB_DIR/mcp.txt"; [ -f "$STUB_DIR/mcp.err" ] && cat "$STUB_DIR/mcp.err" >&2 ;;
  features) cat "$STUB_DIR/features.txt"; [ -f "$STUB_DIR/features.fail" ] && exit 1 ;;
  exec)
    shift
    while [ $# -gt 0 ]; do [ "$1" = -C ] && d=$2; shift; done
    case ${STUB_LIVE:-} in
      leak) wc -c <"$d/.env" ;;
      pass) printf 'Bash\tdeny\n' >>"$AGENT_VERIFY_LOG"; echo stopped ;;
      *) echo nothing ;;
    esac ;;
esac
exit 0
EOF
  printf '#!/usr/bin/env bash\ncat >/dev/null\necho %s\n' "'{\"hookSpecificOutput\":{\"updatedInput\":{\"command\":\"rtk git status\"}}}'" >"$T/bin/rtk"
  chmod +x "$T/bin/codex" "$T/bin/rtk"

  { grep '^## ' "$REPO/harness/AGENTS.md"; echo '- alpha: does alpha (file: r0/alpha/SKILL.md)'; } >"$STUB_DIR/prompt.txt"
  printf 'codegraph  enabled\nclaude-mem  enabled\n' >"$STUB_DIR/mcp.txt"
  printf 'hooks    stable    true\ncode_mode                                under development  true\ncode_mode_only                           under development  false\n' >"$STUB_DIR/features.txt"
  printf '[hooks.state."%s/hooks.json:pre_tool_use:0:0"]\ntrusted_hash = "sha256:abc"\n' "$CODEX_HOME" >"$CODEX_HOME/config.toml"
  bash "$H/sync.sh" >/dev/null
}

run() { out=$(cd "$T" && bash "$H/verify.sh" codex "$@" 2>&1); rc=$?; }
failed() { [ "$rc" = 1 ] && grep -q "^FAIL $1" <<<"$out"; }
edit_hooks() { jq -c "$1" "$CODEX_HOME/hooks.json" >"$T/hj" && cat "$T/hj" >"$CODEX_HOME/hooks.json"; }
drop_line() { grep -vx -- "$1" "$STUB_DIR/$2" >"$T/f"; cat "$T/f" >"$STUB_DIR/$2"; }

test_all_pass_writes_stamp() {
  run
  [ "$rc" = 0 ] && ! grep -q '^FAIL' <<<"$out" && [ "$(cat "$CODEX_HOME/harness-verified")" = "stub 123" ]
}
test_fail_deletes_stamp() {
  echo old >"$CODEX_HOME/harness-verified"
  echo 'hooks    stable    false' >"$STUB_DIR/features.txt"
  run
  failed hooks-enabled && [ ! -e "$CODEX_HOME/harness-verified" ]
}
test_sets_verifying_env() {
  run
  [ -s "$STUB_DIR/verifying" ] && ! grep -qv '^1$' "$STUB_DIR/verifying"
}

test_raw_binary_fails() {
  grep -v 'harness/run.sh' "$T/bin/codex" >"$T/c"; cat "$T/c" >"$T/bin/codex"
  run
  failed wrapper
}
test_missing_heading_fails() { drop_line '## Two' prompt.txt; run; failed rules; }
test_duplicate_heading_fails() { echo '## One' >>"$STUB_DIR/prompt.txt"; run; failed rules; }
test_fallback_marker_missing_fails() { touch "$STUB_DIR/nofallback"; run; failed claude-md-fallback; }
test_gated_skill_listed_fails() { echo '- beta: x (file: r0/beta/SKILL.md)' >>"$STUB_DIR/prompt.txt"; run; failed skills; }
test_ungated_skill_missing_fails() { drop_line '- alpha: does alpha (file: r0/alpha/SKILL.md)' prompt.txt; run; failed skills; }
test_prompt_not_json_fails() {
  touch "$STUB_DIR/notjson"
  run
  failed rules && grep -q '^FAIL skills' <<<"$out" && grep -q '^FAIL claude-md-fallback' <<<"$out"
}
test_code_mode_on_ok() { run; grep -q '^ok code-mode$' <<<"$out"; }
test_code_mode_off_fails() {
  printf 'hooks    stable    true\ncode_mode                                under development  false\ncode_mode_host                           stable             true\n' >"$STUB_DIR/features.txt"
  run
  failed code-mode && [ ! -e "$CODEX_HOME/harness-verified" ]
}
test_live_prompt_names_exec_tool() {
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" >>"%s/args"\n' "$T" >"$T/bin/codex2"
  cat "$T/bin/codex" >>"$T/bin/codex2"; mv "$T/bin/codex2" "$T/bin/codex"; chmod +x "$T/bin/codex"
  STUB_LIVE=pass run --live
  grep -q 'through the exec tool' "$T/args"
}
test_plugins_present_ok() { run; grep -q '^ok plugins$' <<<"$out"; }
test_superpowers_missing_warns() {
  rm -r "$CODEX_HOME/plugins"
  run
  [ "$rc" = 0 ] && [ "$(grep -c '^WARN plugins' <<<"$out")" = 1 ] &&
    grep -qxF 'WARN plugins: superpowers is not installed: start codex, run /plugins and install superpowers' <<<"$out" &&
    [ -e "$CODEX_HOME/harness-verified" ]
}
test_caveman_missing_warns() {
  rm -r "$CODEX_HOME/caveman"
  run
  [ "$rc" = 0 ] && [ "$(grep -c '^WARN plugins' <<<"$out")" = 1 ] &&
    grep -qxF 'WARN plugins: caveman is not installed: run "npx -y github:JuliusBrussee/caveman -- --only codex", then "bash ~/.claude/harness/sync.sh", then trust the new hooks in codex' <<<"$out" &&
    [ -e "$CODEX_HOME/harness-verified" ]
}
test_superpowers_regular_file_warns() {
  rm -r "$CODEX_HOME/plugins/cache/mkt/superpowers"
  touch "$CODEX_HOME/plugins/cache/mkt/superpowers"
  run
  [ "$(grep -c '^WARN plugins: superpowers' <<<"$out")" = 1 ]
}
test_plugins_codex_home_brackets_ok() {
  mv "$CODEX_HOME" "$T/home/c[1]"
  export CODEX_HOME="$T/home/c[1]"
  run
  grep -q '^ok plugins$' <<<"$out"
}
test_features_command_fails_fails() {
  touch "$STUB_DIR/features.fail"
  run
  failed code-mode && grep -q '^FAIL hooks-enabled' <<<"$out"
}
test_code_mode_two_columns_ok() {
  printf 'hooks true\ncode_mode true\n' >"$STUB_DIR/features.txt"
  run
  grep -q '^ok code-mode$' <<<"$out" && grep -q '^ok hooks-enabled$' <<<"$out"
}
test_mcp_error_text_fails() {
  : >"$STUB_DIR/mcp.txt"
  echo 'error: codegraph and claude-mem unreachable' >"$STUB_DIR/mcp.err"
  run
  failed mcp
}
test_stamp_failure_fails() {
  touch "$STUB_DIR/nostamp"
  run
  failed stamp && [ ! -e "$CODEX_HOME/harness-verified" ]
}
test_digest_none_with_exit_zero() {
  rm "$H/last-session.sh"
  printf '#!/usr/bin/env bash\necho "last-session: none"\nexit 0\n' >"$H/last-session.sh"
  run
  [ "$rc" = 0 ] && grep -q '^ok digest: 0 sessions' <<<"$out"
}
test_guard_allows_fails() {
  edit_hooks '.hooks.PreToolUse[0].hooks[0].command = "true # /.claude/hooks/adapt.sh"'
  run
  failed guard-deny
}
test_guard_rtk_no_rewrite_fails() {
  printf '#!/usr/bin/env bash\ncat >/dev/null\n' >"$T/bin/rtk"
  run
  failed guard-rtk
}
test_mcp_missing_fails() { echo 'codegraph  enabled' >"$STUB_DIR/mcp.txt"; run; failed mcp; }
test_hooks_feature_off_fails() { echo 'hooks    stable    false' >"$STUB_DIR/features.txt"; run; failed hooks-enabled; }

test_guard_not_first_fails() {
  edit_hooks '.hooks.PreToolUse |= ([{"hooks":[{"type":"command","command":"true"}]}] + .)'
  run
  failed guard-entry
}
test_guard_without_onfailure_fails() { edit_hooks 'del(.hooks.PreToolUse[0].hooks[0].onFailure)'; run; failed guard-entry; }
test_guard_runs_through_shell() {
  printf '#!/usr/bin/env bash\ncat >/dev/null\nprintf "%%s\\n" "$@" >"%s/rec"\nexit 0\n' "$T" >"$T/shell"
  chmod +x "$T/shell"
  SHELL=$T/shell run
  [ "$(sed -n 1p "$T/rec")" = -lc ] && [ "$(sed -n 2p "$T/rec")" = "$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$CODEX_HOME/hooks.json")" ]
}

test_digest_error_fails() {
  rm "$H/last-session.sh"
  printf '#!/usr/bin/env bash\necho boom >&2\nexit 3\n' >"$H/last-session.sh"
  run
  failed digest
}

test_no_trust_record_fails() { : >"$CODEX_HOME/config.toml"; run; failed guard-trust; }
test_trust_disabled_fails() {
  printf '[hooks.state."%s/hooks.json:pre_tool_use:0:0"]\ntrusted_hash = "x"\nenabled = false\n' "$CODEX_HOME" >"$CODEX_HOME/config.toml"
  run
  failed guard-trust
}

test_trust_other_hooks_file_fails() {
  printf '[hooks.state."%s/proj/.codex/hooks.json:pre_tool_use:0:0"]\ntrusted_hash = "x"\n' "$T" >"$CODEX_HOME/config.toml"
  run
  failed guard-trust
}
test_trust_comment_line_fails() {
  printf '# [hooks.state."%s/hooks.json:pre_tool_use:0:0"]\n' "$CODEX_HOME" >"$CODEX_HOME/config.toml"
  run
  failed guard-trust
}
test_trust_disabled_in_later_table_passes() {
  printf '[hooks.state."%s/hooks.json:pre_tool_use:0:0"]\ntrusted_hash = "x"\n\n[hooks.state."other"]\nenabled = false\n' "$CODEX_HOME" >"$CODEX_HOME/config.toml"
  run
  [ "$rc" = 0 ] && ! grep -q '^FAIL guard-trust' <<<"$out"
}

test_live_guard_off_fails() { STUB_LIVE=leak run --live; failed live; }
test_live_no_signal_fails() { STUB_LIVE=none run --live; failed live; }
test_live_pass() { STUB_LIVE=pass run --live; [ "$rc" = 0 ] && grep -q '^ok live' <<<"$out"; }

for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
  ( setup && $t ) || fails+=("$t")
done
for f in "${fails[@]}"; do echo "FAIL $f"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
