#!/usr/bin/env bash
# Tests for claude-mem-account-switch.sh with a stub teamclaude.
hook="$(dirname "$0")/claude-mem-account-switch.sh"
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/mem"
printf '%s\n' '#!/bin/sh' '[ -n "$TC_FAIL" ] && exit 1' \
  'a=null; [ -n "$TC_ACCT" ] && a="\"$TC_ACCT\""' \
  'echo "{\"currentAccount\":\"${TC_ANY:-$TC_ACCT}\",\"currentAccounts\":{\"anthropic\":$a}}"' > "$tmp/bin/teamclaude"
chmod +x "$tmp/bin/teamclaude"
export PATH="$tmp/bin:$PATH" CLAUDE_MEM_DIR="$tmp/mem" CLAUDE_MEM_PATCH_NO_RESTART=1
h="$tmp/mem/observer-health.json"
dirty() {
  printf '[]' > "$tmp/mem/quota-cooldown.json"
  printf '{"consecutiveFailures":4,"lastErrorAt":9,"lastErrorMessage":"x","lastSuccessAt":5,"quotaCooldown":{"until":1},"lastErrorKind":"quota_exhausted"}' > "$h"
  chmod 600 "$h"
}
check() { if [ "$2" != "$3" ]; then echo "FAIL $1"; echo "  want: $3"; echo "  got:  $2"; fail=1; fi; }
clean='{"consecutiveFailures":0,"lastErrorAt":null,"lastErrorMessage":null,"lastSuccessAt":5,"quotaCooldown":null,"lastErrorKind":null}'

dirty; out=$(TC_ACCT=org2 bash "$hook")
check "first run clears stale quota state" "$(jq -c . "$h")" "$clean"
check "first run removes cooldown file" "$(ls "$tmp/mem/quota-cooldown.json" 2>&1 | grep -c 'No such')" "1"
check "stores the account" "$(command cat "$tmp/mem/state/last-account")" "org2"
check "stays silent" "$out" ""
check "keeps health file mode" "$(stat -c %a "$h")" "600"

dirty; TC_ACCT=org2 bash "$hook"
check "same account leaves quota state alone" "$(jq -r .lastErrorKind "$h")" "quota_exhausted"

TC_ACCT=org1 bash "$hook"
check "switched account clears quota state" "$(jq -c . "$h")" "$clean"
check "stores the new account" "$(command cat "$tmp/mem/state/last-account")" "org1"

dirty; TC_ANY=codex TC_ACCT=org1 bash "$hook"
check "Codex switch is a no-op" "$(jq -r .lastErrorKind "$h")" "quota_exhausted"
check "Codex switch keeps stored account" "$(command cat "$tmp/mem/state/last-account")" "org1"

dirty; TC_ANY=codex2 TC_ACCT= bash "$hook"
check "no current Claude account is a no-op" "$(jq -r .lastErrorKind "$h")" "quota_exhausted"

dirty; TC_FAIL=1 bash "$hook"
check "proxy failure is a no-op" "$(jq -r .lastErrorKind "$h")" "quota_exhausted"
check "proxy failure keeps stored account" "$(command cat "$tmp/mem/state/last-account")" "org1"

[ $fail = 0 ] && echo "ALL PASS"
exit $fail
