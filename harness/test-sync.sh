#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  export HOME=$(mktemp -d)
  R=$HOME/repo
  C=$HOME/.codex
  B=$HOME/bin
  T=$C/hooks.json
  MG=$R/harness/codex/hooks.json
  B2=$HOME/bin2
  mkdir -p "$R/harness/codex" "$C" "$B" "$B2"
  ln -s "$(type -aP rm | tail -n1)" "$B2/rm"
  for c in bash jq ln rm mv mkdir readlink mktemp cmp dirname grep cat awk cp; do
    ln -s "$(command -v $c)" "$B/$c"
  done
  echo '{}' >"$R/settings.json"
  echo rules >"$R/harness/AGENTS.md"
  printf 'a\nb\n' >"$R/harness/skills.allow"
  mk a '' body
  mk b 'disable-model-invocation: true' body
  gate b
  printf '%s\n' '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"$HOME/.claude/hooks/adapt.sh guard","timeout":10}]}]}}' >"$MG"
}

mk() {
  mkdir -p "$R/skills/$1"
  printf -- '---\nname: %s\n%s\n---\n%s\n' "$1" "$2" "$3" >"$R/skills/$1/SKILL.md"
}

gate() {
  mkdir -p "$R/skills/$1/agents"
  printf 'policy:\n  allow_implicit_invocation: false\n' >"$R/skills/$1/agents/openai.yaml"
}

run() { PATH=$B:$B2 REPO=$R CODEX_HOME=$C "$BASH" "$here/sync.sh" "$@" 2>&1; }
mj() { PATH=$B:$B2 "$BASH" "$here/merge-json.sh" "$@" 2>&1; }
old() { touch -h -d @946684800 "$@"; }
mtime() { stat -c %Y "$1"; }

test_links() {
  run >/dev/null
  [ "$(readlink "$C/AGENTS.md")" = "$R/harness/AGENTS.md" ] &&
    [ "$(readlink "$HOME/.agents/skills/a")" = "$R/skills/a" ] &&
    [ "$(readlink "$HOME/.agents/skills/b")" = "$R/skills/b" ]
}

test_idempotent() {
  run >/dev/null
  old "$T" "$C/AGENTS.md" "$HOME/.agents/skills/a"
  out=$(run); rc=$?
  [ $rc = 0 ] && [ -z "$out" ] &&
    [ "$(mtime "$T")" = 946684800 ] && [ "$(mtime "$C/AGENTS.md")" = 946684800 ] &&
    [ "$(mtime "$HOME/.agents/skills/a")" = 946684800 ]
}

test_check_readonly() {
  out=$(run --check); rc=$?
  [ $rc = 1 ] && [ ! -e "$HOME/.agents" ] && [ ! -e "$T" ] && [ ! -e "$C/AGENTS.md" ]
}

test_check_reports_drift() {
  run >/dev/null
  [ -z "$(run --check)" ] || return 1
  rm "$HOME/.agents/skills/a"
  out=$(run --check); rc=$?
  [ $rc = 1 ] && grep -q "$HOME/.agents/skills/a" <<<"$out" && [ ! -e "$HOME/.agents/skills/a" ]
}

test_skip_without_codex() {
  rm -rf "$C"
  out=$(run); rc=$?
  [ $rc = 0 ] && [ "$out" = "sync: codex not installed, skipped" ] && [ ! -e "$HOME/.agents" ]
}

test_missing_source_skipped() {
  rm "$MG"
  out=$(run); rc=$?
  [ $rc = 0 ] && grep -q 'sync: harness/codex/hooks.json: source missing, skipped' <<<"$out"
}

test_no_clobber() {
  echo mine >"$C/AGENTS.md"
  out=$(run); rc=$?
  [ $rc = 1 ] && grep -q 'refusing to replace' <<<"$out" && [ "$(cat "$C/AGENTS.md")" = mine ]
}

test_prune_own_only() {
  mk c '' body
  printf 'a\nb\nc\n' >"$R/harness/skills.allow"
  run >/dev/null
  [ -L "$HOME/.agents/skills/c" ] || return 1
  ln -s /elsewhere/x "$HOME/.agents/skills/x"
  mkdir "$HOME/.agents/skills/real"
  printf 'a\nb\n' >"$R/harness/skills.allow"
  out=$(run); rc=$?
  [ $rc = 0 ] && [ ! -e "$HOME/.agents/skills/c" ] && [ ! -L "$HOME/.agents/skills/c" ] &&
    [ -L "$HOME/.agents/skills/x" ] && [ -d "$HOME/.agents/skills/real" ] && [ -L "$HOME/.agents/skills/a" ]
}

test_lint_failure_unlinks() {
  run >/dev/null
  rm "$R/skills/b/agents/openai.yaml"
  out=$(run); rc=$?
  [ $rc = 1 ] && grep -q '^sync: b: lint failed, unlinked' <<<"$out" &&
    [ ! -L "$HOME/.agents/skills/b" ] && [ -L "$HOME/.agents/skills/a" ]
}

test_merge_keeps_foreign_entry() {
  echo '{"model":"m","hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"caveman start"}]}]}}' >"$T"
  mj "$T" "$MG" >/dev/null
  jq -e '.model == "m" and .hooks.SessionStart[0].hooks[0].command == "caveman start" and (.hooks.PreToolUse | length) == 1' "$T" >/dev/null
}

test_merge_managed_first() {
  echo '{"hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"other"}]}]}}' >"$T"
  mj "$T" "$MG" >/dev/null
  jq -e '.hooks.PreToolUse[0].hooks[0].command | endswith("adapt.sh guard")' "$T" >/dev/null &&
    jq -e '.hooks.PreToolUse[1].hooks[0].command == "other"' "$T" >/dev/null
}

test_merge_replaces_old_managed() {
  echo '{"hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"/x/.claude/hooks/adapt.sh","timeout":5}]}]}}' >"$T"
  mj "$T" "$MG" >/dev/null
  jq -e '(.hooks.PreToolUse | length) == 1 and .hooks.PreToolUse[0].hooks[0].timeout == 10' "$T" >/dev/null
}

test_merge_idempotent() {
  [ "$(mj "$T" "$MG")" = changed ] || return 1
  old "$T"
  out=$(mj "$T" "$MG")
  [ -z "$out" ] && [ "$(mtime "$T")" = 946684800 ]
}

test_merge_expands_home() {
  mj "$T" "$MG" >/dev/null
  ! grep -qF '$HOME' "$T" && grep -qF "$HOME/.claude/hooks/adapt.sh guard" "$T"
}

test_merge_refuses_symlink() {
  ln -s "$HOME/real.json" "$T"
  out=$(mj "$T" "$MG"); rc=$?
  [ $rc = 1 ] && [ -n "$out" ] && [ ! -e "$HOME/real.json" ] && [ -L "$T" ]
}

test_merge_refuses_invalid_json() {
  echo '{' >"$T"
  out=$(mj "$T" "$MG"); rc=$?
  [ $rc = 1 ] && [ -n "$out" ] && [ "$(cat "$T")" = '{' ]
}

test_trust_reminder() {
  out=$(run)
  [ "$(grep -c 'open /hooks and trust them' <<<"$out")" = 1 ] || return 1
  [ -z "$(run)" ]
}

test_unlink_own_only() {
  run >/dev/null
  [ -L "$HOME/.agents/skills/a" ] || return 1
  ln -s /elsewhere/x "$HOME/.agents/skills/x"
  ln -s "$R/harness" "$HOME/.agents/skills/h"
  mkdir "$HOME/.agents/skills/real"
  touch "$C/harness-verified"
  out=$(run --unlink); rc=$?
  [ $rc = 0 ] && [ ! -L "$C/AGENTS.md" ] && [ ! -L "$HOME/.agents/skills/a" ] && [ ! -L "$HOME/.agents/skills/b" ] &&
    [ -L "$HOME/.agents/skills/x" ] && [ -L "$HOME/.agents/skills/h" ] && [ -d "$HOME/.agents/skills/real" ] && [ ! -e "$C/harness-verified" ]
}

test_merge_remove_keeps_foreign_hook_in_group() {
  echo '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"/x/.claude/hooks/adapt.sh guard"},{"type":"command","command":"foreign"}]},{"hooks":[{"type":"command","command":"/y/.claude/hooks/adapt.sh"}]}]}}' >"$T"
  mj --remove "$T" "$MG" >/dev/null
  jq -e '(.hooks.PreToolUse | length) == 1 and .hooks.PreToolUse[0].matcher == "Bash" and (.hooks.PreToolUse[0].hooks | length) == 1 and .hooks.PreToolUse[0].hooks[0].command == "foreign"' "$T" >/dev/null
}

test_unlink_removes_managed_entries() {
  echo '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"caveman start"}]}]}}' >"$T"
  run >/dev/null
  grep -q adapt.sh "$T" || return 1
  run --unlink >/dev/null
  jq -e '.hooks.SessionStart[0].hooks[0].command == "caveman start"' "$T" >/dev/null &&
    ! grep -q adapt.sh "$T"
}

test_unlink_reports_merge_failure() {
  run >/dev/null
  rm "$T"
  echo '{' >"$T"
  out=$(run --unlink); rc=$?
  [ $rc = 1 ] && grep -q "^sync: $T: " <<<"$out" && [ "$(cat "$T")" = '{' ]
}

test_remove_without_source_uses_marker() {
  echo '{"hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"other"}]}]}}' >"$T"
  mj "$T" "$MG" >/dev/null
  rm "$MG"
  out=$(mj --remove "$T" "$MG"); rc=$?
  [ $rc = 0 ] && ! grep -q adapt.sh "$T" && jq -e '.hooks.PreToolUse[0].hooks[0].command == "other"' "$T" >/dev/null
}

test_prune_skills_only() {
  run >/dev/null
  ln -s "$R/harness" "$HOME/.agents/skills/h"
  run >/dev/null
  [ -L "$HOME/.agents/skills/h" ]
}

test_unknown_arg() {
  out=$(run --chek); rc=$?
  [ $rc = 1 ] && grep -q 'usage' <<<"$out" && [ ! -e "$HOME/.agents" ] && [ ! -e "$T" ]
}

test_missing_allowlist() {
  run >/dev/null
  rm "$R/harness/skills.allow"
  out=$(run); rc=$?
  [ $rc = 1 ] && grep -q '^sync: harness/skills.allow: missing' <<<"$out" && [ -L "$HOME/.agents/skills/a" ]
}

test_lint_failure_not_ours() {
  mkdir -p "$HOME/.agents/skills/b"
  rm "$R/skills/b/agents/openai.yaml"
  out=$(run); rc=$?
  [ $rc = 1 ] && grep -q '^sync: b: lint failed$' <<<"$out" && ! grep -q unlinked <<<"$out" && [ -d "$HOME/.agents/skills/b" ]
}

test_link_failure_exits_1() {
  touch "$HOME/.agents"
  out=$(run); rc=$?
  [ $rc = 1 ]
}

test_check_reports_merge_failure() {
  run >/dev/null
  rm "$T"
  echo '{' >"$T"
  out=$(run --check); rc=$?
  [ $rc = 1 ] && grep -q "^sync: $T: invalid JSON" <<<"$out" && ! grep -q differs <<<"$out"
}

for t in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
  ( setup; "$t" ) || fails+=("$t")
done
for t in "${fails[@]}"; do echo "FAIL $t"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
