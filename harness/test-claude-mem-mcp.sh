#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  T=$(mktemp -d)
  export HOME=$T/home
  C=$HOME/.claude/plugins/cache/thedotmack/claude-mem
  mkdir -p "$HOME/.claude-mem" "$T/bin"
  printf '#!/bin/sh\necho "NODE $*"\n' >"$T/bin/node"
  chmod +x "$T/bin/node"
  export PATH=$T/bin:$PATH
}

plugin() {
  mkdir -p "$C/$1/scripts"
  : >"$C/$1/scripts/mcp-server.cjs"
}

worker() { printf '{"pid":%s}' "$1" >"$HOME/.claude-mem/worker.pid"; }

run() { bash "$here/claude-mem-mcp.sh" 2>"$T/err"; }

test_picks_newest() {
  plugin 9.9.0; plugin 12.1.0; plugin 12.0.5; worker $$
  [ "$(run)" = "NODE $C/12.1.0/scripts/mcp-server.cjs" ]
}

test_skips_orphaned() {
  plugin 1.0.0; plugin 2.0.0; : >"$C/2.0.0/.orphaned_at"; worker $$
  [ "$(run)" = "NODE $C/1.0.0/scripts/mcp-server.cjs" ]
}

test_missing_exits_1() {
  mkdir -p "$C/3.0.0"; worker $$
  run >/dev/null; [ $? = 1 ] && grep -qx 'claude-mem: not installed' "$T/err"
}

test_no_worker_exits_1() {
  plugin 1.0.0
  run >/dev/null; [ $? = 1 ] && grep -qx 'claude-mem: worker not running; start a Claude session first' "$T/err"
}

test_dead_pid_exits_1() {
  plugin 1.0.0; worker 99999999
  run >/dev/null; [ $? = 1 ] && grep -qx 'claude-mem: worker not running; start a Claude session first' "$T/err"
}

test_pretty_json_pid_not_first() {
  plugin 1.0.0
  printf '{\n  "port": 37777,\n  "startToken": "x",\n  "pid": %s,\n  "startedAt": "now"\n}\n' $$ >"$HOME/.claude-mem/worker.pid"
  [ "$(run)" = "NODE $C/1.0.0/scripts/mcp-server.cjs" ]
}

test_invalid_json_exits_1() {
  plugin 1.0.0; echo 'not json {' >"$HOME/.claude-mem/worker.pid"
  run >/dev/null; [ $? = 1 ] && [ "$(cat "$T/err")" = 'claude-mem: worker not running; start a Claude session first' ]
}

for t in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
  ( setup; "$t" ) || fails+=("$t")
done
for t in "${fails[@]}"; do echo "FAIL $t"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
