#!/usr/bin/env bash
here=$(cd "$(dirname "$0")" && pwd)
cmd=${1:-}
shift
to= pick= last= ask= digest= gitonly= sid=
while [ $# -gt 0 ]; do
  case $1 in
    --to) to=$2; shift ;;
    --pick) pick=$2; shift ;;
    --last) last=1 ;;
    --ask) ask=1 ;;
    --digest) digest=1 ;;
    --session) sid=$2; digest=1; shift ;;
    --git-only) gitonly=1 ;;
    *) echo "handoff: unknown argument $1" >&2; exit 2 ;;
  esac
  shift
done
case $cmd:$to in
  new:claude | new:codex | claim:claude | claim:codex) ;;
  *) echo 'usage: handoff.sh new|claim --to <claude|codex> [--pick <n>] [--last] [--ask] [--digest | --session <id> | --git-only]' >&2; exit 2 ;;
esac
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo 'handoff: not a git repo' >&2; exit 1; }
dir=$root/.handoff
tty=${HANDOFF_TTY:-/dev/tty}

init() {
  mkdir -p "$dir"
  [ -f "$dir/.gitignore" ] || printf '*\n' >"$dir/.gitignore"
  git -C "$root" check-ignore -q "$dir/x.md" || { echo 'handoff: .handoff is not ignored by git' >&2; exit 1; }
}
newname() { printf '%s/%s-%04x.%s.%s.md' "$dir" "$(date +%s)" "$RANDOM" "$to" "$1"; }
age() {
  local s=$(($(date +%s) - $(stat -c %Y "$1")))
  if [ $s -lt 3600 ]; then echo "$((s / 60))m"
  elif [ $s -lt 86400 ]; then echo "$((s / 3600))h"
  else echo "$((s / 86400))d"; fi
}
goal() { grep -m1 '^Goal:' "$1"; }
tty_ok() { { : <"$tty"; } 2>/dev/null; }
ask_line() { { IFS= read -r reply <"$tty"; } 2>/dev/null; }
choose() {
  if [ -n "$pick" ]; then idx=$pick
  elif [ -n "$ask" ]; then printf 'Which one? ' >&2; ask_line; idx=$reply
  else echo "handoff: several $2: pass --pick <n>" >&2; exit 1; fi
  case $idx in '' | *[!0-9]*) echo 'handoff: invalid choice' >&2; exit 1 ;; esac
  idx=$((10#$idx))
  { [ "$idx" -ge 1 ] && [ "$idx" -le "$1" ]; } || { echo 'handoff: invalid choice' >&2; exit 1; }
}

if [ $cmd = new ]; then
  init
  newname pending
  echo
  exit 0
fi

find "$dir" -maxdepth 1 -type f -name '*.md' -mmin +20160 -print0 2>/dev/null |
  while IFS= read -r -d '' f; do
    git -C "$root" ls-files --error-unmatch -- "$f" >/dev/null 2>&1 || rm -f -- "$f"
  done
[ -n "$ask" ] && ! tty_ok && ask=
shopt -s nullglob

if [ -n "$last" ]; then
  c=()
  for f in "$dir"/*."$to".md "$dir"/*."$to".digest.md; do
    if git -C "$root" ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
      echo "handoff: ${f##*/}: tracked by git, ignored" >&2
    else
      c+=("$f")
    fi
  done
  [ ${#c[@]} -gt 0 ] || { echo 'handoff: nothing claimed yet' >&2; exit 1; }
  file=$(ls -t -- "${c[@]}" | head -1)
else
  keep=()
  for f in "$dir"/*."$to".pending.md; do
    if git -C "$root" ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
      echo "handoff: ${f##*/}: tracked by git, ignored" >&2
    else
      keep+=("$f")
    fi
  done
  if [ ${#keep[@]} -gt 0 ]; then
    f=${keep[0]}
    ids=()
    for k in "${keep[@]}"; do k=${k##*/}; ids+=("${k%%.*}"); done
    short=("${ids[@]#*-}")
    [ "$(printf '%s\n' "${short[@]}" | sort -u | wc -l)" = ${#keep[@]} ] && ids=("${short[@]}")
    if [ -n "$pick" ]; then
      f=
      for i in "${!ids[@]}"; do [ "${ids[$i]}" = "$pick" ] && f=${keep[$i]}; done
      [ -n "$f" ] || { echo "handoff: no pending handoff $pick" >&2; exit 1; }
    elif [ ${#keep[@]} -gt 1 ]; then
      for i in "${!keep[@]}"; do echo "$((i + 1))) $(age "${keep[$i]}") $(goal "${keep[$i]}") [${ids[$i]}]" >&2; done
      [ -n "$ask" ] || { echo 'handoff: several pending handoffs: pass --pick <id>' >&2; exit 1; }
      choose ${#keep[@]} 'pending handoffs'
      f=${keep[$((idx - 1))]}
    fi
    file=${f%.pending.md}.md
    mv "$f" "$file" 2>/dev/null || { echo 'handoff: already claimed' >&2; exit 1; }
  else
    [ -z "$pick" ] || [ -n "$digest" ] || { echo "handoff: no pending handoff $pick" >&2; exit 1; }
    [ -n "$gitonly$digest$ask" ] || { echo "handoff: nothing pending for $to" >&2; exit 1; }
    if [ $to = codex ]; then src=claude provider=OpenAI; else src=codex provider=Anthropic; fi
    body='Goal: unknown (no handoff was written)'
    if [ -z "$gitonly" ]; then
      sess=$(bash "$here/last-session.sh" "$src" "$root" --list 2>/dev/null)
      if [ -z "$sess" ]; then
        [ -z "$sid" ] || { echo "handoff: no session $sid in the current list" >&2; exit 1; }
        [ -n "$digest" ] && echo "handoff: no recent $src session found; git state only" >&2
      else
        if [ -z "$digest" ]; then
          IFS=$'\t' read -r _ a n _ <<<"$(head -1 <<<"$sess")"
          printf 'No pending handoff. Add a text digest of the last %s session (%s, %s messages)? It is sent to %s. [y/N] ' "$src" "$a" "$n" "$provider" >&2
          ask_line
          case $reply in y | Y) digest=1 ;; esac
        fi
        if [ -n "$digest" ]; then
          [ -z "$pick" ] || { echo 'handoff: --pick does not apply to sessions: pass --session <id>' >&2; exit 1; }
          total=$(wc -l <<<"$sess")
          row=$(head -1 <<<"$sess")
          if [ -n "$sid" ]; then
            row=$(awk -F'\t' -v s="$sid" '$1 == s' <<<"$sess")
            [ -n "$row" ] || { echo "handoff: no session $sid in the current list" >&2; exit 1; }
          elif [ "$total" -gt 1 ]; then
            i=0
            while IFS=$'\t' read -r id a n _ first; do i=$((i + 1)); echo "$i) $a $n messages: $first [$id]" >&2; done <<<"$sess"
            [ -n "$ask" ] || { echo 'handoff: several sessions: pass --session <id>' >&2; exit 1; }
            choose "$total" sessions
            row=$(sed -n "${idx}p" <<<"$sess")
          fi
          IFS=$'\t' read -r _ _ _ path _ <<<"$row"
          if text=$(bash "$here/last-session.sh" "$src" "$root" --file "$path" 2>/dev/null); then
            body+=$'\n\n'$text
          else
            echo 'handoff: digest failed; git state only' >&2
          fi
        fi
      fi
    fi
    init
    file=$(newname digest)
    printf '%s\n' "$body" >"$file"
  fi
fi

mt=$(stat -c %Y "$file")
ct=$(git -C "$root" log -1 --format=%ct 2>/dev/null)
a=$(age "$file")
g=$(goal "$file")
body=$(awk '/^## Git state at claim$/{exit} 1' "$file")
{
  printf '%s\n\n## Git state at claim\n' "$body"
  [ -n "$ct" ] && [ "$mt" -lt "$ct" ] && echo 'Possibly stale: written before the last commit.'
  echo "Branch: $(git -C "$root" branch --show-current)"
  echo 'Status:'
  git -C "$root" status --short
  echo 'Diff stat:'
  git -C "$root" diff --stat
  echo 'Log:'
  git -C "$root" log -5 --oneline 2>/dev/null
} >"$file"
echo "handoff: claimed $a \"$g\"" >&2
echo "$file"
