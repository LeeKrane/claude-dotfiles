#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  export HOME=$(mktemp -d)
  R=$HOME/repo
  mkdir -p "$R/harness"
  echo '{"skillOverrides":{"offskill":"off"}}' >"$R/settings.json"
}

mk() {
  mkdir -p "$R/skills/$1"
  printf -- '---\nname: %s\n%s\n---\n%s\n' "$1" "$2" "$3" >"$R/skills/$1/SKILL.md"
}

gate() {
  mkdir -p "$R/skills/$1/agents"
  printf 'policy:\n  allow_implicit_invocation: false\n' >"$R/skills/$1/agents/openai.yaml"
}

lint() { REPO=$R bash "$here/lint-skills.sh" "$@" 2>&1; }

test_missing_skill() {
  out=$(lint nope); rc=$?
  [ $rc = 1 ] && grep -q '^lint: nope: ' <<<"$out"
}

test_manual_only_without_gate_fails() {
  mk m 'disable-model-invocation: true' body
  out=$(lint m); rc=$?
  [ $rc = 1 ] && grep -q '^lint: m: ' <<<"$out"
}

test_manual_only_with_gate_passes() {
  mk m 'disable-model-invocation: true' body
  gate m
  lint m >/dev/null
}

test_interface_only_yaml_fails() {
  mk m 'disable-model-invocation: true' body
  mkdir -p "$R/skills/m/agents"
  printf 'interface:\n  display_name: M\n' >"$R/skills/m/agents/openai.yaml"
  ! lint m >/dev/null
}

test_off_in_overrides_fails() {
  mk offskill '' body
  out=$(lint offskill); rc=$?
  [ $rc = 1 ] && grep -q '^lint: offskill: ' <<<"$out"
}

test_ungated_push_fails() {
  mk p '' 'run git push now'
  out=$(lint p); rc=$?
  [ $rc = 1 ] && grep -q '^lint: p: ' <<<"$out"
}

test_gated_push_passes() {
  mk p 'disable-model-invocation: true' 'run gh pr create now'
  gate p
  lint p >/dev/null
}

test_default_names_from_allowlist() {
  mk ok '' body
  printf 'ok\nmissing\n' >"$R/harness/skills.allow"
  out=$(lint); rc=$?
  [ $rc = 1 ] && grep -q '^lint: missing: ' <<<"$out" && ! grep -q '^lint: ok: ' <<<"$out"
}

test_missing_allowlist_fails() {
  out=$(lint); rc=$?
  [ $rc = 1 ] && grep -q '^lint: skills.allow: ' <<<"$out" || return 1
  : >"$R/harness/skills.allow"
  out=$(lint); rc=$?
  [ $rc = 1 ] && grep -q '^lint: skills.allow: ' <<<"$out"
}

test_body_only_manual_marker_passes() {
  mk b '' 'disable-model-invocation: true'
  lint b >/dev/null
}

test_real_allowlist_passes() {
  bash "$here/lint-skills.sh" >/dev/null
}

for t in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
  ( setup; "$t" ) || fails+=("$t")
done
for t in "${fails[@]}"; do echo "FAIL $t"; done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
[ ${#fails[@]} = 0 ]
