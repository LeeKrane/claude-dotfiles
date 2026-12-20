#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  export HOME=$(mktemp -d)
  export HANDOFF_TTY=/nonexistent/tty
  B=$HOME/bin
  mkdir -p "$B"
  cp "$here/handoff.sh" "$B/"
  cat >"$B/last-session.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$HOME/ls.calls"
if [ "$3" = --list ]; then
  cat "$HOME/ls.list" 2>/dev/null || { echo "last-session: none" >&2; exit 1; }
elif [ -e "$HOME/ls.fail" ]; then
  exit 1
else
  n=1
  [ "$3" = --nth ] && n=$4
    [ "$3" = --file ] && n=$4
  echo "DIGEST_$n"
fi
EOF
  R=$HOME/repo
  git init -q -b main "$R"
  cd "$R" || exit 1
  git config user.name t
  git config user.email t@t
  git commit -q --allow-empty -m init
  D=$R/.handoff
}

run() { out=$(bash "$B/handoff.sh" "$@" 2>"$HOME/err"); rc=$?; err=$(<"$HOME/err"); }
mkp() {
  mkdir -p "$D"
  [ -f "$D/.gitignore" ] || printf '*\n' >"$D/.gitignore"
  printf '%s\n\nbody\n' "${2:-Goal: g}" >"$D/$1.pending.md"
}
sessions() { printf 'ida\t5m\t3\t/p/a\tfirst\nidb\t9m\t4\t/p/b\tsecond\n' >"$HOME/ls.list"; }

test_new_ignores_itself() {
  run new --to codex
  echo hi >"$out" && [ -f "$out" ] && [ -z "$(git status --short)" ]
}

test_new_name_has_recipient() {
  run new --to codex
  [[ $out == "$D"/*-????.codex.pending.md ]] && [ ! -e "$out" ] && [ "$(cat "$D/.gitignore")" = '*' ]
}

test_not_a_git_repo_exits_1() {
  mkdir "$HOME/plain" && cd "$HOME/plain" || return 1
  run new --to codex
  [ $rc = 1 ] && [ "$err" = 'handoff: not a git repo' ] || return 1
  run claim --to codex
  [ $rc = 1 ] && [ "$err" = 'handoff: not a git repo' ]
}

test_claim_one() {
  mkp 1-aaaa.codex
  run claim --to codex
  [ $rc = 0 ] && [ "$out" = "$D/1-aaaa.codex.md" ] && [ -f "$out" ] && [ ! -e "$D/1-aaaa.codex.pending.md" ]
}

test_claim_only_own_recipient() {
  mkp 1-aaaa.claude
  run claim --to codex
  [ $rc = 1 ] && grep -q 'nothing pending for codex' <<<"$err" && [ -f "$D/1-aaaa.claude.pending.md" ]
}

test_claim_two_pick() {
  mkp 1-aaaa.codex "Goal: one"
  mkp 2-bbbb.codex "Goal: two"
  run claim --to codex --pick bbbb
  [ $rc = 0 ] && [ "$out" = "$D/2-bbbb.codex.md" ] && [ -f "$D/1-aaaa.codex.pending.md" ] &&
    ! grep -q '^1)' <<<"$err" || return 1
  mkp 3-cccc.codex "Goal: three"
  run claim --to codex
  grep -q '^1) .* Goal: one \[aaaa\]$' <<<"$err" && grep -q '^2) .* Goal: three \[cccc\]$' <<<"$err"
}

test_pick_claimed_between_runs_fails() {
  mkp 1-aaaa.codex "Goal: one"
  mkp 2-bbbb.codex "Goal: two"
  run claim --to codex
  rm "$D/1-aaaa.codex.pending.md"
  run claim --to codex --pick aaaa
  [ $rc = 1 ] && grep -q 'handoff: no pending handoff aaaa' <<<"$err" && [ -f "$D/2-bbbb.codex.pending.md" ] &&
    ! compgen -G "$D/*.codex.md" >/dev/null
}

test_pick_unknown_id_fails() {
  mkp 1-aaaa.codex
  mkp 2-bbbb.codex
  run claim --to codex --pick zzzz
  [ $rc = 1 ] && grep -q 'handoff: no pending handoff zzzz' <<<"$err" && [ -f "$D/1-aaaa.codex.pending.md" ]
}

test_pick_digits_is_id_not_position() {
  mkp 1-1234.codex "Goal: one"
  mkp 2-bbbb.codex "Goal: two"
  run claim --to codex --pick 2
  [ $rc = 1 ] && grep -q 'handoff: no pending handoff 2' <<<"$err" || return 1
  run claim --to codex --pick 1234
  [ $rc = 0 ] && [ "$out" = "$D/1-1234.codex.md" ]
}

test_pick_single_wrong_id_fails() {
  mkp 1-aaaa.codex
  run claim --to codex --pick bbbb
  [ $rc = 1 ] && grep -q 'handoff: no pending handoff bbbb' <<<"$err" && [ -f "$D/1-aaaa.codex.pending.md" ]
}

test_pick_shared_suffix_uses_stem() {
  mkp 1-aaaa.codex "Goal: one"
  mkp 2-aaaa.codex "Goal: two"
  run claim --to codex
  grep -q '^1) .* Goal: one \[1-aaaa\]$' <<<"$err" && grep -q '^2) .* Goal: two \[2-aaaa\]$' <<<"$err" || return 1
  run claim --to codex --pick 2-aaaa
  [ $rc = 0 ] && [ "$out" = "$D/2-aaaa.codex.md" ]
}

test_pick_rejected_for_sessions() {
  sessions
  run claim --to codex --digest --pick 1
  [ $rc = 1 ] && grep -q 'handoff: --pick does not apply to sessions: pass --session <id>' <<<"$err" &&
    ! compgen -G "$D/*.digest.md" >/dev/null
}

test_init_fails_when_not_ignored() {
  mkdir -p "$D"
  printf 'x\n' >"$D/.gitignore"
  run new --to codex
  [ $rc = 1 ] && [ "$err" = 'handoff: .handoff is not ignored by git' ]
}

test_claim_two_without_ask_fails() {
  mkp 1-aaaa.codex
  mkp 2-bbbb.codex
  run claim --to codex
  [ $rc = 1 ] && grep -q 'handoff: several pending handoffs: pass --pick <id>' <<<"$err" &&
    [ -f "$D/1-aaaa.codex.pending.md" ] && [ -f "$D/2-bbbb.codex.pending.md" ]
}

test_claim_two_ask_reads_terminal() {
  mkp 1-aaaa.codex
  mkp 2-bbbb.codex
  echo 1 >"$HOME/tty"
  HANDOFF_TTY=$HOME/tty run claim --to codex --ask
  [ $rc = 0 ] && [ "$out" = "$D/1-aaaa.codex.md" ] && [ -f "$D/2-bbbb.codex.pending.md" ]
}

test_claim_race_lost() {
  mkp 1-aaaa.codex
  mkdir "$HOME/stub"
  printf '#!/bin/sh\nexit 1\n' >"$HOME/stub/mv"
  chmod +x "$HOME/stub/mv"
  PATH=$HOME/stub:$PATH run claim --to codex
  [ $rc = 1 ] && grep -q 'handoff: already claimed' <<<"$err"
}

test_claim_tracked_ignored() {
  mkp 1-aaaa.codex
  git add -f .handoff/1-aaaa.codex.pending.md
  git commit -q -m ship
  run claim --to codex
  [ $rc = 1 ] && grep -q 'tracked by git, ignored' <<<"$err" && grep -q 'nothing pending' <<<"$err" &&
    [ -f "$D/1-aaaa.codex.pending.md" ]
}

test_claim_last_ignores_pending() {
  mkp 2-bbbb.codex
  printf 'Goal: taken\n' >"$D/1-aaaa.codex.md"
  run claim --to codex --last
  [ $rc = 0 ] && [ "$out" = "$D/1-aaaa.codex.md" ] && [ -f "$D/2-bbbb.codex.pending.md" ]
}

test_claim_last_tracked_ignored() {
  mkdir -p "$D"
  printf 'Goal: shipped\n' >"$D/1-aaaa.codex.md"
  git add -f .handoff/1-aaaa.codex.md
  git commit -q -m ship
  run claim --to codex --last
  [ $rc = 1 ] && grep -q 'handoff: 1-aaaa.codex.md: tracked by git, ignored' <<<"$err" &&
    ! grep -q 'Git state' "$D/1-aaaa.codex.md"
}

test_claim_last_none() {
  mkp 2-bbbb.codex
  run claim --to codex --last
  [ $rc = 1 ] && grep -q 'handoff: nothing claimed yet' <<<"$err"
}

test_claim_last_replaces_git_state() {
  mkdir -p "$D"
  printf 'Goal: taken\n' >"$D/1-aaaa.codex.md"
  run claim --to codex --last
  run claim --to codex --last
  [ $rc = 0 ] && [ "$(grep -c '^## Git state at claim$' "$D/1-aaaa.codex.md")" = 1 ]
}

test_no_pending_without_flags_exits_1() {
  sessions
  run claim --to codex
  [ $rc = 1 ] && grep -q 'handoff: nothing pending for codex' <<<"$err" &&
    ! compgen -G "$D/*.digest.md" >/dev/null && [ ! -e "$HOME/ls.calls" ]
}

test_git_only_never_reads_sessions() {
  sessions
  run claim --to codex --git-only
  [ $rc = 0 ] && [[ $out == "$D"/*.codex.digest.md ]] &&
    [ "$(head -1 "$out")" = 'Goal: unknown (no handoff was written)' ] &&
    grep -q '^## Git state at claim$' "$out" && [ ! -e "$HOME/ls.calls" ]
}

test_digest_flag_builds_digest() {
  printf 'ida\t5m\t3\t/p/a\tfirst\n' >"$HOME/ls.list"
  run claim --to codex --digest
  [ $rc = 0 ] && [ "$(head -1 "$out")" = 'Goal: unknown (no handoff was written)' ] &&
    grep -q DIGEST_/p/a "$out" && grep -q '^## Git state at claim$' "$out" &&
    grep -q "^claude $R --file /p/a" "$HOME/ls.calls"
}

test_digest_no_session_falls_back() {
  run claim --to codex --digest
  [ $rc = 0 ] && grep -q 'handoff: no recent claude session found; git state only' <<<"$err" &&
    ! grep -q DIGEST "$out" && grep -q '^## Git state at claim$' "$out"
}

test_digest_failure_says_so() {
  printf 'ida\t5m\t3\t/p/a\tfirst\n' >"$HOME/ls.list"
  touch "$HOME/ls.fail"
  run claim --to codex --digest
  [ $rc = 0 ] && grep -q 'handoff: digest failed; git state only' <<<"$err" && ! grep -q DIGEST "$out" &&
    grep -q '^## Git state at claim$' "$out"
}

test_digest_two_sessions_session_id() {
  sessions
  run claim --to codex --digest
  [ $rc = 1 ] && grep -q 'handoff: several sessions: pass --session <id>' <<<"$err" &&
    grep -q '^1) 5m 3 messages: first \[ida\]$' <<<"$err" && ! grep -q '/p/' <<<"$err" &&
    ! compgen -G "$D/*.digest.md" >/dev/null || return 1
  run claim --to codex --digest --session idb
  [ $rc = 0 ] && grep -q DIGEST_/p/b "$out"
}

test_session_id_survives_reorder() {
  sessions
  run claim --to codex --digest
  printf 'idc\t1m\t2\t/p/c\tnew\nidb\t9m\t4\t/p/b\tsecond\nida\t5m\t3\t/p/a\tfirst\n' >"$HOME/ls.list"
  run claim --to codex --session idb
  [ $rc = 0 ] && grep -q DIGEST_/p/b "$out"
}

test_session_gone_fails() {
  printf 'idb\t9m\t4\t/p/b\tsecond\n' >"$HOME/ls.list"
  run claim --to codex --session ida
  [ $rc = 1 ] && grep -q 'handoff: no session ida in the current list' <<<"$err" &&
    ! compgen -G "$D/*.digest.md" >/dev/null && ! grep -q DIGEST "$HOME/ls.calls"
}

test_session_unknown_id_fails() {
  sessions
  run claim --to codex --session zzz
  [ $rc = 1 ] && grep -q 'handoff: no session zzz in the current list' <<<"$err" &&
    ! compgen -G "$D/*.digest.md" >/dev/null
}

test_session_none_listed_fails() {
  run claim --to codex --session ida
  [ $rc = 1 ] && ! compgen -G "$D/*.digest.md" >/dev/null
}

test_empty_preview_keeps_path() {
  printf 'ida\t5m\t3\t/p/a\t\nidb\t9m\t4\t/p/b\t\n' >"$HOME/ls.list"
  run claim --to codex --digest
  [ $rc = 1 ] && grep -q '^2) 9m 4 messages:  \[idb\]$' <<<"$err" && ! grep -q '/p/' <<<"$err" || return 1
  run claim --to codex --session idb
  [ $rc = 0 ] && grep -q DIGEST_/p/b "$out"
}

test_empty_preview_single_session() {
  printf 'ida\t5m\t3\t/p/a\t\n' >"$HOME/ls.list"
  run claim --to codex --digest
  [ $rc = 0 ] && grep -q DIGEST_/p/a "$out"
}

test_ask_yes_builds_digest() {
  printf 'ida\t5m\t3\t/p/a\tfirst\n' >"$HOME/ls.list"
  echo y >"$HOME/tty"
  HANDOFF_TTY=$HOME/tty run claim --to codex --ask
  [ $rc = 0 ] && grep -q DIGEST_/p/a "$out" &&
    grep -q 'Add a text digest of the last claude session (5m, 3 messages)? It is sent to OpenAI. \[y/N\]' <<<"$err"
}

test_ask_no_is_git_only() {
  printf 'ida\t5m\t3\t/p/a\tfirst\n' >"$HOME/ls.list"
  echo n >"$HOME/tty"
  HANDOFF_TTY=$HOME/tty run claim --to claude --ask
  [ $rc = 0 ] && ! grep -q DIGEST "$out" && grep -q '^## Git state at claim$' "$out" &&
    grep -q 'It is sent to Anthropic' <<<"$err" && grep -q '^codex ' "$HOME/ls.calls"
}

test_ask_no_session_is_git_only() {
  echo y >"$HOME/tty"
  HANDOFF_TTY=$HOME/tty run claim --to codex --ask
  [ $rc = 0 ] && ! grep -q DIGEST "$out" && ! grep -q 'sent to' <<<"$err"
}

test_ask_without_terminal_exits_1() {
  sessions
  run claim --to codex --ask
  [ $rc = 1 ] && grep -q 'nothing pending' <<<"$err"
}

test_claim_appends_git_state() {
  mkp 1-aaaa.codex "Goal: ship it"
  echo x >x.txt
  run claim --to codex
  [ $rc = 0 ] && grep -q '^## Git state at claim$' "$out" && grep -q '^?? x.txt$' "$out" &&
    grep -q 'init' "$out" && grep -q 'main' "$out" && ! grep -q 'Possibly stale' "$out" &&
    grep -q '^handoff: claimed [0-9]*m "Goal: ship it"$' <<<"$err"
}

test_claim_stale_note() {
  mkp 1-aaaa.codex
  touch -d '1 hour ago' "$D/1-aaaa.codex.pending.md"
  run claim --to codex
  grep -q '^Possibly stale: written before the last commit\.$' "$out"
}

test_prune_14_days() {
  mkp 1-aaaa.codex
  printf 'x\n' >"$D/7-eeee.txt"
  touch -d '15 days ago' "$D/7-eeee.txt"
  printf 'x\n' >"$D/5-cccc.claude.md"
  printf 'x\n' >"$D/6-dddd.claude.md"
  touch -d '15 days ago' "$D/5-cccc.claude.md" "$D/.gitignore"
  run claim --to codex
  [ ! -e "$D/5-cccc.claude.md" ] && [ -f "$D/6-dddd.claude.md" ] && [ -f "$D/.gitignore" ] && [ -f "$D/7-eeee.txt" ]
}

test_prune_skips_tracked() {
  mkp 1-aaaa.claude
  git add -f .handoff/1-aaaa.claude.pending.md
  git commit -q -m ship
  printf 'x\n' >"$D/2-bbbb.claude.md"
  touch -d '15 days ago' "$D/1-aaaa.claude.pending.md" "$D/2-bbbb.claude.md"
  run claim --to codex
  [ -f "$D/1-aaaa.claude.pending.md" ] && [ ! -e "$D/2-bbbb.claude.md" ]
}

test_worktree_scoped() {
  mkp 1-aaaa.codex
  git worktree add -q "$HOME/wt" -b other
  cd "$HOME/wt" || return 1
  run claim --to codex
  [ $rc = 1 ] && grep -q 'nothing pending' <<<"$err" || return 1
  run new --to codex
  [[ $out == "$HOME/wt/.handoff/"* ]]
}

for t in $(compgen -A function test_); do
  out=$( (setup; "$t") 2>&1); rc=$?
  grep '^SKIP' <<<"$out"
  [ $rc = 0 ] || { fails+=("$t"); echo "FAIL $t"; }
done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
exit $((${#fails[@]} > 0))
