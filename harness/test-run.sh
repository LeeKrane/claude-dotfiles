#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  T=$(mktemp -d)
  export HOME=$T/home
  mkdir -p "$HOME" "$T/h/codex" "$T/work"
  cp "$here/run.sh" "$T/h/run.sh"
  printf 'a=1\nb="$HOME/x"\n' >"$T/h/codex/overrides"
  STUB=$T/stub
  printf '#!/bin/sh\nenv\necho ---ARGS---\nfor a in "$@"; do echo "$a"; done\n' >"$STUB"
  chmod +x "$STUB"
  cd "$T/work" || exit 1
}

run() { bash "$T/h/run.sh" codex "$STUB" "$@" 2>"$T/err"; }

test_env_scrub() {
  out=$(ANTHROPIC_BASE_URL=x ANTHROPIC_API_KEY=x CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 CLAUDECODE=1 TC_ACCT=x \
    HTTPS_PROXY=http://127.0.0.1:3456 ALL_PROXY=http://localhost:3456/ run)
  grep -q '^---ARGS---$' <<<"$out" && ! grep -Eq '^(ANTHROPIC_|CLAUDE|TC_ACCT|HTTPS_PROXY|ALL_PROXY)' <<<"$out"
}

test_foreign_proxy_kept() {
  out=$(HTTPS_PROXY=http://corp:8080 NODE_EXTRA_CA_CERTS=/etc/ssl/corp.pem run)
  grep -qx 'HTTPS_PROXY=http://corp:8080' <<<"$out" && grep -qx 'NODE_EXTRA_CA_CERTS=/etc/ssl/corp.pem' <<<"$out"
}

test_ca_paths() {
  for p in "$HOME/.config/teamclaude-ca.pem" "$XDG_CACHE_HOME/claude-teamclaude-ca.pem" "$XDG_RUNTIME_DIR/claude-teamclaude-ca.pem"; do
    out=$(NODE_EXTRA_CA_CERTS=$p run)
    grep -q '^---ARGS---$' <<<"$out" && ! grep -q '^NODE_EXTRA_CA_CERTS' <<<"$out" || return 1
  done
}

test_overrides_passed() {
  out=$(run exec "two words")
  want=$(printf -- '-c\na=1\n-c\nb="%s/x"\nexec\ntwo words' "$HOME")
  [ "$(sed '1,/^---ARGS---$/d' <<<"$out")" = "$want" ]
}

test_claude_mem_observer_isolated() {
  out=$(CODEX_HOME="$T/claude-mem-codex-app-server-ABC123/codex-home" run app-server --listen stdio://)
  [ "$(sed '1,/^---ARGS---$/d' <<<"$out")" = "$(printf '%s\n' app-server --listen stdio://)" ]
}

test_regular_app_server_keeps_overrides() {
  out=$(CODEX_HOME="$T/codex-home" run app-server --listen stdio://)
  grep -qx 'a=1' <<<"$out"
}

test_overrides_no_trailing_newline() {
  printf 'a=1\nb=2' >"$T/h/codex/overrides"
  out=$(run)
  [ "$(sed '1,/^---ARGS---$/d' <<<"$out")" = "$(printf -- '-c\na=1\n-c\nb=2')" ]
}

test_overrides_missing_exits_1() {
  rm "$T/h/codex/overrides"
  out=$(run); rc=$?
  [ $rc = 1 ] && grep -q 'run: harness/codex/overrides missing' "$T/err" && ! grep -q ARGS <<<"$out"
}

test_claude_md_import_warning() {
  msg='run: CLAUDE.md here uses @imports, which Codex does not expand'
  echo plain >CLAUDE.md; run >/dev/null
  ! grep -qF "$msg" "$T/err" || return 1
  echo '@AGENTS.md' >CLAUDE.md; run >/dev/null
  grep -qF "$msg" "$T/err"
}

test_print_stamp() {
  out=$(HARNESS_PRINT_STAMP=1 run); rc=$?
  [ $rc = 0 ] && [ "$out" = "$STUB $(stat -Lc %Y "$STUB")" ]
}

test_stamp_warning() {
  msg='run: this codex build is not verified: run "agent verify codex"'
  export CODEX_HOME=$T/codex-home; mkdir -p "$CODEX_HOME"
  run >/dev/null
  grep -qF "$msg" "$T/err" || return 1
  echo wrong >"$CODEX_HOME/harness-verified"; run >/dev/null
  grep -qF "$msg" "$T/err" || return 1
  HARNESS_VERIFYING=1 run >/dev/null
  ! grep -qF "$msg" "$T/err" || return 1
  HARNESS_PRINT_STAMP=1 run >"$CODEX_HOME/harness-verified"
  run >/dev/null
  ! grep -qF "$msg" "$T/err"
}

for t in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
  ( setup; "$t" ) || fails+=("$t")
done
for t in "${fails[@]}"; do echo "FAIL $t"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
