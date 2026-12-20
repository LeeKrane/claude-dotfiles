#!/usr/bin/env bash
mode=merge
[ "$1" = --remove ] && { mode=remove; shift; }
target=$1 managed=$2

refuse() { echo "sync: $target: $1"; exit 1; }

cur='{}'
if [ -L "$target" ]; then
  refuse "is a symlink, refusing to merge"
elif [ -e "$target" ]; then
  jq -e . "$target" >/dev/null 2>&1 || refuse "invalid JSON, refusing to merge"
  cur=$(cat "$target")
elif [ $mode = remove ]; then
  exit 0
fi

[ -f "$managed" ] || managed=/dev/null
new=$(jq --arg mode $mode --arg home "$HOME" --slurpfile m "$managed" <<<"$cur" '
  (($m[0] // {}) | walk(if type == "string" then split("$HOME") | join($home) else . end)) as $m
  | [$m.hooks[]?[]?.hooks[]?.command] as $cmds
  | def mg: (.command // "") as $c | ($cmds | index($c)) != null or ($c | contains("/.claude/hooks/"));
  if $mode == "remove" and .hooks == null then . else
    .hooks |= ((. // {}) as $h
      | reduce ((($h | keys) + (($m.hooks // {}) | keys)) | unique[]) as $e ($h;
          .[$e] = ((if $mode == "merge" then ($m.hooks // {})[$e] // [] else [] end) + ((.[$e] // []) | map(.hooks |= map(select(mg | not)) | select(.hooks | length > 0))))))
    | if $mode == "remove" then .hooks |= with_entries(select(.value | length > 0)) else . end
  end') || refuse "merge failed"

[ -e "$target" ] && [ "$(jq -S . <<<"$new")" = "$(jq -S . <<<"$cur")" ] && exit 0
mkdir -p "$(dirname "$target")"
tmp=$(mktemp "$target.XXXXXX")
echo "$new" >"$tmp" && mv "$tmp" "$target" && echo changed
