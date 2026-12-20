#!/usr/bin/env bash
harness=$1 bin=$2
shift 2

for v in $(compgen -e); do
  case $v in ANTHROPIC_*|CLAUDE_*|CLAUDECODE|TC_ACCT) unset "$v" ;; esac
done
for v in HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy; do
  case ${!v} in http://127.0.0.1:3456|http://127.0.0.1:3456/|http://localhost:3456|http://localhost:3456/) unset "$v" ;; esac
done
case ${NODE_EXTRA_CA_CERTS:-} in *teamclaude-ca.pem) unset NODE_EXTRA_CA_CERTS ;; esac

if [[ $1 == app-server && $CODEX_HOME == */claude-mem-codex-app-server-*/codex-home ]]; then
  exec "$bin" "$@"
fi

overrides=$(dirname "$0")/$harness/overrides
[ -f "$overrides" ] || { echo "run: harness/$harness/overrides missing" >&2; exit 1; }
flags=()
while IFS= read -r line || [ -n "$line" ]; do
  [ -n "$line" ] && flags+=(-c "${line//\$HOME/$HOME}")
done <"$overrides"

stamp="$bin $(stat -Lc %Y "$bin")"
if [ "${HARNESS_PRINT_STAMP:-}" = 1 ]; then echo "$stamp"; exit 0; fi
if [ "${HARNESS_VERIFYING:-}" != 1 ] && [ "$(cat "${CODEX_HOME:-$HOME/.codex}/harness-verified" 2>/dev/null)" != "$stamp" ]; then
  echo 'run: this codex build is not verified: run "agent verify codex"' >&2
fi

root=$(git rev-parse --show-toplevel 2>/dev/null || echo "$PWD")
if [ ! -f "$root/AGENTS.md" ] && grep -q '^@' "$root/CLAUDE.md" 2>/dev/null; then
  echo 'run: CLAUDE.md here uses @imports, which Codex does not expand' >&2
fi

exec "$bin" "${flags[@]}" "$@"
