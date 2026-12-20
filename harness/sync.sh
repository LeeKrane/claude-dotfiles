#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
export REPO=${REPO:-$(dirname "$here")}
CODEX_HOME=${CODEX_HOME:-$HOME/.codex}
skills=$HOME/.agents/skills
src=$REPO/harness/codex/hooks.json
allow=$REPO/harness/skills.allow
mode=${1:-sync}
rc=0

case $mode in sync|--check|--unlink) ;; *) echo "sync: usage: sync.sh [--check|--unlink]"; exit 1 ;; esac

say() { echo "sync: $1: $2"; rc=1; }
mine() { [ -L "$1" ] && case $(readlink "$1") in "$REPO"/*) true ;; *) false ;; esac; }
mineskill() { [ -L "$1" ] && case $(readlink "$1") in "$REPO"/skills/*) true ;; *) false ;; esac; }

link() {
  if [ "$(readlink "$2")" = "$1" ]; then return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then
    mine "$2" || { say "$2" "refusing to replace"; return; }
  fi
  if [ $mode = --check ]; then say "$2" "not linked"; return; fi
  mkdir -p "$(dirname "$2")" && ln -sfn "$1" "$2" || say "$2" "link failed"
}

merge() { bash "$here/merge-json.sh" "$@"; }

if [ $mode = --unlink ]; then
  mine "$CODEX_HOME/AGENTS.md" && rm "$CODEX_HOME/AGENTS.md"
  for l in "$skills"/*; do mineskill "$l" && rm "$l"; done
  out=$(merge --remove "$CODEX_HOME/hooks.json" "$src") || { echo "$out"; rc=1; }
  rm -f "$CODEX_HOME/harness-verified"
  exit $rc
fi

if ! command -v codex >/dev/null && [ ! -e "$CODEX_HOME" ]; then
  echo "sync: codex not installed, skipped"
  exit 0
fi

[ -f "$allow" ] || { echo "sync: harness/skills.allow: missing"; exit 1; }

link "$REPO/harness/AGENTS.md" "$CODEX_HOME/AGENTS.md"

for n in $(grep -v '^$' "$allow"); do
  if bash "$here/lint-skills.sh" "$n" >/dev/null; then
    link "$REPO/skills/$n" "$skills/$n"
  elif [ $mode = --check ]; then
    say "$n" "lint failed"
  elif mine "$skills/$n"; then
    rm "$skills/$n"
    say "$n" "lint failed, unlinked"
  else
    say "$n" "lint failed"
  fi
done

for l in "$skills"/*; do
  mineskill "$l" || continue
  grep -qxF "${l##*/}" "$allow" && continue
  if [ $mode = --check ]; then say "$l" "stale link"; else rm "$l"; fi
done

if [ ! -f "$src" ]; then
  echo "sync: harness/codex/hooks.json: source missing, skipped"
elif [ $mode = --check ]; then
  tmp=$(mktemp -d)
  cp -P "$CODEX_HOME/hooks.json" "$tmp/" 2>/dev/null
  out=$(merge "$tmp/hooks.json" "$src") || { echo "${out//$tmp\/hooks.json/$CODEX_HOME/hooks.json}"; rc=1; out=; }
  [ -n "$out" ] && say "$CODEX_HOME/hooks.json" "differs from managed hooks"
  rm -rf "$tmp"
else
  out=$(merge "$CODEX_HOME/hooks.json" "$src") || rc=1
  case $out in
    changed) echo "sync: Codex hooks changed: start codex, open /hooks and trust them" ;;
    "") ;;
    *) echo "$out" ;;
  esac
fi
exit $rc
