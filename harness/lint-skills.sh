#!/usr/bin/env bash
repo=${REPO:-$(cd "$(dirname "$0")/.." && pwd)}
if [ $# = 0 ]; then
  mapfile -t names < <(grep -v '^$' "$repo/harness/skills.allow" 2>/dev/null)
  [ ${#names[@]} -gt 0 ] || { echo "lint: skills.allow: missing, unreadable or empty"; exit 1; }
  set -- "${names[@]}"
fi

rc=0
fail() { echo "lint: $1: $2"; rc=1; }

for n in "$@"; do
  f=$repo/skills/$n/SKILL.md
  [ -f "$f" ] || { fail "$n" "SKILL.md missing"; continue; }
  gated=
  grep -Eq '^[[:space:]]*allow_implicit_invocation:[[:space:]]*false' "$repo/skills/$n/agents/openai.yaml" 2>/dev/null && gated=1
  if awk '/^---$/ {n++; next} n==1' "$f" | grep -q '^disable-model-invocation: true' && [ -z "$gated" ]; then
    fail "$n" "manual-only without agents/openai.yaml gate"
  fi
  if [ "$(jq -r --arg n "$n" '.skillOverrides[$n] // ""' "$repo/settings.json")" = off ]; then
    fail "$n" "off in skillOverrides"
  fi
  if [ -z "$gated" ] && grep -Eq 'git push|gh pr (create|merge)|gh release|npm publish|git tag' "$f"; then
    fail "$n" "ungated skill pushes or publishes"
  fi
done
exit $rc
