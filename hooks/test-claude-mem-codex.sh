#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  T=$(mktemp -d)
  export HOME=$T/home
  C=$HOME/.claude/plugins/cache/thedotmack/claude-mem
  mkdir -p "$HOME/.claude-mem" "$T/bin"
  printf '#!/bin/sh\necho "NODE CODEX_HOOK=$CLAUDE_MEM_CODEX_HOOK $*"\ncat\n' >"$T/bin/node"
  chmod +x "$T/bin/node"
  export PATH=$T/bin:$PATH
  unset CODEX_HOME
}

plugin() {
  mkdir -p "$C/$1/scripts"
  : >"$C/$1/scripts/bun-runner.js"
  : >"$C/$1/scripts/worker-service.cjs"
}

worker() { printf '{"pid":%s}' "$1" >"$HOME/.claude-mem/worker.pid"; }

run() { bash "$here/claude-mem-codex.sh" "$@" 2>"$T/err"; }

test_runs_newest_with_stdin() {
  plugin 9.9.0; plugin 12.1.0; worker $$
  [ "$(echo payload | run observation)" = "NODE CODEX_HOOK=1 $C/12.1.0/scripts/bun-runner.js $C/12.1.0/scripts/worker-service.cjs hook codex observation
payload" ]
}

test_four_commands() {
  plugin 1.0.0; worker $$
  for c in context session-init observation summarize; do
    run $c </dev/null | grep -q "hook codex $c$" || return 1
  done
}

test_unknown_command_silent() {
  plugin 1.0.0; worker $$
  out=$(run file-context </dev/null); [ $? = 0 ] && [ -z "$out" ]
}

test_worker_down_silent() {
  plugin 1.0.0
  out=$(run context </dev/null); [ $? = 0 ] && [ -z "$out" ] || return 1
  worker 99999999
  out=$(run context </dev/null); [ $? = 0 ] && [ -z "$out" ]
}

test_plugin_missing_silent() {
  worker $$
  out=$(run context </dev/null); [ $? = 0 ] && [ -z "$out" ]
}

test_orphaned_skipped() {
  plugin 2.0.0; : >"$C/2.0.0/.orphaned_at"; worker $$
  out=$(run context </dev/null); [ $? = 0 ] && [ -z "$out" ]
}

test_observer_child_silent() {
  plugin 1.0.0; worker $$
  out=$(CODEX_HOME=/tmp/claude-mem-codex-app-server-x/codex-home run context </dev/null); [ $? = 0 ] && [ -z "$out" ] || return 1
  mkdir -p "$T/claude-mem-codex-app-server-x/workspace"
  out=$(cd "$T/claude-mem-codex-app-server-x/workspace" && run context </dev/null); [ $? = 0 ] && [ -z "$out" ]
}

for t in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
  ( setup; "$t" ) || fails+=("$t")
done
for t in "${fails[@]}"; do echo "FAIL $t"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
