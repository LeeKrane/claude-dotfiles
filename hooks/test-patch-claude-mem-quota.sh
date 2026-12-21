#!/usr/bin/env bash
# Tests for patch-claude-mem-quota.sh against a fake plugin cache.
hook="$(dirname "$0")/patch-claude-mem-quota.sh"
fail=0
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
f="$root/thedotmack/claude-mem/9.9.9/scripts/worker-service.cjs"
mkdir -p "$(dirname "$f")"
stock='function xEe(t){let e=t;return/^credit balance is too low\b/.test(e)||/^session limit reached\b/.test(e)||/^you.?re out of credits\b/.test(e)}function aye(t,e){if(Urt(t))return{abort:!1};let s=e;return{abort:!0}}function el(t){return t!==void 0&&kut.has(t)?Rut:f8}var f8=30*6e4,Kke=5*6e4,Mn=new Map;'
want='function xEe(t){let e=t;return/^credit balance is too low\b/.test(e)||/^session limit reached\b/.test(e)||/temporarily limiting requests/.test(e)||/^you.?re out of credits\b/.test(e)}function aye(t,e){if(!0||Urt(t))return{abort:!1};let s=e;return{abort:!0}}function el(t){return 0}var f8=30*6e4,Kke=0,Mn=new Map;'

run() { CLAUDE_MEM_PATCH_ROOT="$root" CLAUDE_MEM_PATCH_NO_RESTART=1 bash "$hook"; }
check() { if [ "$2" != "$3" ]; then echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fail=1; fi; }

printf '%s' "$stock" > "$f"
out=$(run)
check "adds the gateway phrase and disables guard, cooldown and probe hold" "$(command cat "$f")" "$want"
check "reports patched file" "$out" "patched $f"

out=$(run)
check "idempotent on second run" "$(command cat "$f")" "$want"
check "silent when nothing to change" "$out" ""

printf '%s' "${stock/'||/^you'/'||/temporarily limiting requests/.test(e)||/^you'}" > "$f"
run >/dev/null
check "disables pauses on a build that already has the phrase" "$(command cat "$f")" "$want"

printf 'unrelated content' > "$f"
run >/dev/null
check "leaves unknown builds alone" "$(command cat "$f")" "unrelated content"

printf '%s' "${stock}}}" > "$f"
run >/dev/null
check "rejects a result that fails node --check" "$(command cat "$f")" "${stock}}}"

CLAUDE_MEM_PATCH_ROOT="$root/missing" CLAUDE_MEM_PATCH_NO_RESTART=1 bash "$hook"
check "exits 0 without claude-mem installed" "$?" "0"

[ $fail = 0 ] && echo "ALL PASS"
exit $fail
