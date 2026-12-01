#!/usr/bin/env bash
# Refresh audit/baseline.json plugin entries from this machine's installed_plugins.json.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp)
jq --slurpfile ip "$HOME/.claude/plugins/installed_plugins.json" '
  .plugins |= with_entries(
    . as $e
    | ($ip[0].plugins | to_entries | map(select(.key | startswith($e.key + "@"))) | .[0].value[0]) as $i
    | if $i == null then $e
      elif ($e.value | has("sha")) then .value = {sha: $i.gitCommitSha[0:12]}
      else .value = {version: $i.version} end)' "$here/baseline.json" > "$tmp"
mv "$tmp" "$here/baseline.json"
echo "baseline refreshed"
