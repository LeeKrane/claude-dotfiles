#!/usr/bin/env bash
agent=$1 root=$2
shift 2
mode=digest nth=1 sel=
case ${1:-} in
  --list) mode=list ;;
  --nth)
    nth=${2:-}
    case $nth in '' | *[!0-9]* | 0*) echo 'usage: last-session.sh <claude|codex> <root> [--list | --nth <n> | --file <path>]' >&2; exit 1 ;; esac
    ;;
  --file)
    sel=${2:-}
    [ -n "$sel" ] || { echo 'usage: last-session.sh <claude|codex> <root> [--list | --nth <n> | --file <path>]' >&2; exit 1; }
    ;;
esac

rd() { case $1 in *.zst) zstd -dc -- "$1" 2>/dev/null ;; *) cat -- "$1" ;; esac; }
slug() { sed 's/[^A-Za-z0-9]/-/g' <<<"$1"; }
age() {
  local s=$(($(date +%s) - $(stat -c %Y "$1")))
  if [ $s -lt 3600 ]; then echo "$((s / 60))m"
  elif [ $s -lt 86400 ]; then echo "$((s / 3600))h"
  else echo "$((s / 86400))d"; fi
}

files=()
if [ "$agent" = claude ]; then
  mapfile -t files < <(
    for d in "$root" "$PWD"; do slug "$d"; done | sort -u | while read -r s; do
      find "$HOME/.claude/projects/$s" -maxdepth 1 -name '*.jsonl' -mmin -1440 -printf '%T@\t%p\n' 2>/dev/null
    done | sort -rn | cut -f2-
  )
else
  mapfile -t all < <(find "${CODEX_HOME:-$HOME/.codex}/sessions" -name 'rollout-*.jsonl*' -mmin -1440 -printf '%T@\t%p\n' 2>/dev/null | sort -rn | cut -f2-)
  for f in "${all[@]}"; do
    cwd=$(rd "$f" | head -1 | jq -r 'select(.type=="session_meta") | .payload.cwd' 2>/dev/null)
    { [ "$cwd" = "$root" ] || [ "$cwd" = "$PWD" ]; } && files+=("$f")
  done
fi

[ ${#files[@]} -gt 0 ] || { echo 'last-session: none' >&2; exit 1; }

read -r -d '' defs <<'JQ'
def red:
  gsub("(?s)-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----"; "[redacted]")
  | gsub("(?s)-----BEGIN [A-Z ]*PRIVATE KEY-----.*"; "[redacted]")
  | gsub("sk-[A-Za-z0-9_-]{20,}"; "[redacted]")
  | gsub("sk_(live|test)_[A-Za-z0-9]+"; "[redacted]")
  | gsub("gh[pousr]_[A-Za-z0-9]{20,}"; "[redacted]")
  | gsub("AKIA[0-9A-Z]{16}"; "[redacted]")
  | gsub("xox[baprs]-[A-Za-z0-9-]{10,}"; "[redacted]")
  | gsub("eyJ[A-Za-z0-9_-]{10,}\\.eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]+"; "[redacted]")
  | gsub("(?<a>[Bb]earer\\s+)[A-Za-z0-9._~+/=-]{16,}"; "\(.a)[redacted]")
  | gsub("AIza[0-9A-Za-z_-]{35}"; "[redacted]")
  | gsub("(?<a>://[^/\\s:@]+:)[^@\\s]+@"; "\(.a)[redacted]@")
  | gsub("(?<a>[A-Za-z0-9_]*(key|token|secret|passw(or)?d|credential)[A-Za-z0-9_]*[\"']?\\s*[:=]\\s*[\"'])[^\"'\\s]+"; "\(.a)[redacted]"; "i")
  | gsub("(?<a>[A-Za-z0-9_]*(key|token|secret|passw(or)?d|credential)[A-Za-z0-9_]*[\"']?\\s*[:=]\\s*)[^\"'\\s]\\S*"; "\(.a)[redacted]"; "i");
def blocks:
  if type == "string" then [.]
  else [.[] | select(type == "object" and (.type == "text" or .type == "input_text" or .type == "output_text")) | .text // ""] end;
def ok: sub("^\\s+"; "") as $t | ($t | startswith("<") | not) and ($agent != "codex" or ($t | startswith("# AGENTS.md instructions") | not));
[split("\n")[] | fromjson? | select(type == "object")]
| [ .[]
    | if $agent == "claude" then
        select((.type == "user" or .type == "assistant") and (.isSidechain | not) and (.isMeta | not))
        | {role: .type, summary: (.isCompactSummary == true), blocks: ((.message.content // "") | blocks)}
      else
        select(.type == "response_item" and .payload.type == "message" and (.payload.role == "user" or .payload.role == "assistant"))
        | {role: .payload.role, summary: false, blocks: ((.payload.content // []) | blocks)}
      end
    | if .role == "user" and (.summary | not) then .blocks |= map(select(ok)) else . end
    | .text = (.blocks | join("\n"))
    | select(.text | test("\\S"))
  ] as $all
| [$all[] | select(.summary | not)] as $m
| ($m | map(select(.role == "user")) | first) as $f
JQ
list_prog="$defs"'| "\($m | length)\t\(if $f then $f.text | red | gsub("\\s+"; " ") | sub("^ "; "") | .[0:80] else "" end)"'
digest_prog="$defs"'| ([$all[] | select(.summary)] | last) as $s
| "# \($agent) session, \($age) ago, \($m | length) messages",
  (if $s then "", "## Summary at last compaction", "", ($s.text | red | .[0:8000]) else empty end),
  (if $f then "", "## First request", "", ($f.text | red | .[0:1500]) else empty end),
  "", "## Last messages", "",
  ($m | .[-30:][] | "**\(.role):** \(.text | red | .[0:1500])\n")'

run() { rd "$1" | jq -sR -r --arg agent "$agent" --arg age "$(age "$1")" "$2"; }

if [ $mode = list ]; then
  seen=
  for f in "${files[@]}"; do
    id=$(md5sum <<<"$f" | cut -c1-8)
    case $seen in *" $id "*) echo 'last-session: id collision' >&2; exit 1 ;; esac
    seen+=" $id "
    row=$(run "$f" "$list_prog")
    printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$(age "$f")" "${row%%$'\t'*}" "$f" "${row#*$'\t'}"
  done
else
  f=${files[$((nth - 1))]}
  if [ -n "$sel" ]; then
    f=
    for c in "${files[@]}"; do [ "$c" = "$sel" ] && f=$c; done
  fi
  [ -n "$f" ] || { echo 'last-session: none' >&2; exit 1; }
  run "$f" "$digest_prog"
fi
