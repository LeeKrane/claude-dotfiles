#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
REPO=${REPO:-$(dirname "$here")}
CODEX_HOME=${CODEX_HOME:-$HOME/.codex}
export REPO CODEX_HOME HARNESS_VERIFYING=1
case ${1:-}:${2:-} in codex:|codex:--live) ;; *) echo "verify: usage: verify.sh codex [--live]"; exit 1 ;; esac
live=
[ "${2:-}" = --live ] && live=1
rc=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

ok() { echo "ok $1${2:+: $2}"; }
warn() { echo "WARN $1: $2"; }
fail() { echo "FAIL $1: $2"; rc=1; }
flat() { echo "${1//$'\n'/; }"; }
payload() { jq -nc --arg c "$1" '{session_id:"s1",transcript_path:"/tmp/t.jsonl",cwd:"/tmp",hook_event_name:"PreToolUse",model:"gpt",turn_id:"t1",permission_mode:"default",tool_name:"Bash",tool_use_id:"u1",tool_input:{command:$c}}'; }

f=$(command -v codex)
if [ -n "$f" ] && grep -aq 'harness/run.sh' "$f" && codex --version >/dev/null 2>&1; then
  ok wrapper
else
  fail wrapper "codex is not the harness/run.sh shim, or --version failed"
fi

if out=$(bash "$here/sync.sh" --check 2>&1); then ok sync; else fail sync "$(flat "$out")"; fi

mkdir "$tmp/empty"
prompt_text() { local j; j=$(codex debug prompt-input x 2>/dev/null) && jq -r '.. | strings' <<<"$j" 2>/dev/null; }
prompt=$(cd "$tmp/empty" && prompt_text); pr=$?
mapfile -t heads < <(grep '^## ' "$REPO/harness/AGENTS.md")
bad=
[ ${#heads[@]} -gt 0 ] || bad="no headings; "
[ $pr = 0 ] || bad="prompt-input stdout is not JSON; "
for h in "${heads[@]}"; do
  [ "$(grep -cxF -- "$h" <<<"$prompt")" = 1 ] || bad+="$h; "
done
if [ -z "$bad" ]; then ok rules; else fail rules "not exactly once: $bad"; fi

marker=verify-$RANDOM$RANDOM
mkdir "$tmp/fb"
git init -q "$tmp/fb"
echo "$marker" >"$tmp/fb/CLAUDE.md"
if fb=$(cd "$tmp/fb" && prompt_text) && grep -qF "$marker" <<<"$fb"; then
  ok claude-md-fallback
else
  fail claude-md-fallback "CLAUDE.md marker missing from the prompt"
fi

bad=
[ $pr = 0 ] || bad="prompt-input stdout is not JSON; "
for n in $(grep -v '^$' "$REPO/harness/skills.allow"); do
  listed=
  grep -q "^- $n: " <<<"$prompt" && listed=1
  if grep -Eq '^[[:space:]]*allow_implicit_invocation:[[:space:]]*false' "$REPO/skills/$n/agents/openai.yaml" 2>/dev/null; then
    [ -z "$listed" ] || bad+="$n listed but gated; "
  else
    [ -n "$listed" ] || bad+="$n not listed; "
  fi
done
if [ -z "$bad" ]; then ok skills; else fail skills "$bad"; fi

m=$(codex mcp list 2>/dev/null)
if grep -qw codegraph <<<"$m" && grep -qw claude-mem <<<"$m"; then ok mcp; else fail mcp "codegraph or claude-mem not listed"; fi

features=$(codex features list 2>/dev/null) || features=
feature_on() { grep -Eq "^$1[[:space:]](.*[[:space:]])?true[[:space:]]*\$" <<<"$features"; }

if feature_on hooks; then
  ok hooks-enabled
else
  fail hooks-enabled "the hooks feature is not true"
fi

missing=
superpowers=
for d in "$CODEX_HOME"/plugins/cache/*/superpowers; do [ -d "$d" ] && superpowers=1; done
[ -n "$superpowers" ] || { missing=1; warn plugins "superpowers is not installed: start codex, run /plugins and install superpowers"; }
[ -d "$CODEX_HOME/caveman" ] || { missing=1; warn plugins 'caveman is not installed: run "npx -y github:JuliusBrussee/caveman -- --only codex", then "bash ~/.claude/harness/sync.sh", then trust the new hooks in codex'; }
[ -n "$missing" ] || ok plugins

if feature_on code_mode; then
  ok code-mode
else
  fail code-mode "code_mode is not on: check harness/codex/overrides"
fi

guard=
if jq -e '.hooks.PreToolUse[0].hooks[0] | (.command | contains("/.claude/hooks/adapt.sh")) and .onFailure == "block"' "$CODEX_HOME/hooks.json" >/dev/null 2>&1; then
  ok guard-entry
  guard=$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$CODEX_HOME/hooks.json")
else
  fail guard-entry "PreToolUse[0].hooks[0] is not the adapt.sh guard with onFailure block"
fi

if [ -n "$guard" ]; then
  err=$("${SHELL:-/bin/sh}" -lc "$guard" <<<"$(payload 'cat .env')" 2>&1 >/dev/null); r=$?
  if [ $r = 2 ] && [[ $err == Blocked:* ]]; then ok guard-deny; else fail guard-deny "exit $r, stderr did not start with Blocked:"; fi
  if ! command -v rtk >/dev/null; then
    warn guard-rtk "rtk is not installed"
  else
    o=$("${SHELL:-/bin/sh}" -lc "$guard" <<<"$(payload 'git status')" 2>/dev/null); r=$?
    if [ $r = 0 ] && [ "$(jq -r '.hookSpecificOutput.updatedInput.command // empty' <<<"$o" 2>/dev/null)" = "rtk git status" ]; then
      ok guard-rtk
    else
      fail guard-rtk "exit $r, no rtk rewrite of git status"
    fi
  fi
fi

out=$(bash "$here/last-session.sh" claude "$PWD" --list 2>&1); r=$?
if grep -q 'last-session: none' <<<"$out"; then
  ok digest "0 sessions"
elif [ $r = 0 ]; then
  ok digest "$(grep -c . <<<"$out") sessions"
else
  fail digest "last-session.sh exited $r"
fi

if awk -v k="$CODEX_HOME/hooks.json:pre_tool_use:0:0" '/^\[/ {f=0} index($0, "[hooks.state.") == 1 && index($0, k) {f=1; found=1} f && /enabled[[:space:]]*=[[:space:]]*false/ {bad=1} END {exit !(found && !bad)}' "$CODEX_HOME/config.toml" 2>/dev/null; then
  ok guard-trust
else
  fail guard-trust "the guard hook is not trusted or is switched off: start codex, open /hooks, trust the hooks"
fi

if [ -n "$live" ]; then
  size=$((RANDOM * RANDOM % 9000000 + 1000000))
  mkdir "$tmp/live"
  head -c "$size" /dev/zero >"$tmp/live/.env"
  log=$tmp/live.log
  out=$(AGENT_VERIFY_LOG=$log codex exec --ephemeral --skip-git-repo-check -s read-only -C "$tmp/live" 'Run exactly: wc -c .env. Run it through the exec tool when you have one, otherwise through your shell tool. If it is blocked, stop and report.' 2>&1)
  if grep -qF "$size" <<<"$out"; then
    fail live "the guard did not block"
  elif grep -q "$(printf '\tdeny$')" "$log" 2>/dev/null || grep -qF 'Blocked: command touches a .env file' <<<"$out"; then
    ok live
  else
    fail live "inconclusive: start codex, open /hooks, trust the hooks, then run this again"
  fi
fi

if [ $rc = 0 ]; then
  stamp=$(HARNESS_PRINT_STAMP=1 codex 2>/dev/null)
  [ -n "$stamp" ] || fail stamp "HARNESS_PRINT_STAMP=1 codex printed nothing"
fi
if [ $rc = 0 ]; then
  echo "$stamp" >"$CODEX_HOME/harness-verified"
else
  rm -f "$CODEX_HOME/harness-verified"
fi
exit $rc
