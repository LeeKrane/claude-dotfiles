#!/usr/bin/env bash
here="$(cd "$(dirname "$0")" && pwd)"
fails=()

setup() {
  export HOME=$(mktemp -d)
  export CODEX_HOME=$HOME/.codex
  mkdir -p "$HOME/proj"
  cd "$HOME/proj" || exit 1
  ROOT=$PWD
  CD=$HOME/.claude/projects/$(sed 's/[^A-Za-z0-9]/-/g' <<<"$ROOT")
  CX=$CODEX_HOME/sessions/2026/12/20
  mkdir -p "$CD" "$CX"
  CLS=$CD/s1.jsonl
  RO=$CX/rollout-1.jsonl
}

cu() { jq -nc --arg t "$1" '{type:"user",message:{role:"user",content:$t}}'; }
ca() { jq -nc --arg t "$1" '{type:"assistant",message:{role:"assistant",content:[{type:"text",text:$t}]}}'; }
meta() { jq -nc --arg c "$1" '{type:"session_meta",payload:{cwd:$c}}'; }
xm() { jq -nc --arg r "$1" --arg k "$2" --arg t "$3" '{type:"response_item",payload:{type:"message",role:$r,content:[{type:$k,text:$t}]}}'; }
xu() { xm user input_text "$1"; }
xa() { xm assistant output_text "$1"; }
ls_() { bash "$here/last-session.sh" "$@"; }

test_claude_digest_text_only() {
  {
    cu "first question"
    ca "first answer"
    jq -nc '{type:"assistant",message:{content:[{type:"tool_use",name:"Bash",input:{command:"TOOL_IO_MARKER"}}]}}'
    jq -nc '{type:"user",message:{content:[{type:"tool_result",content:"TOOL_IO_MARKER"}]}}'
    jq -nc '{type:"assistant",message:{content:[{type:"thinking",thinking:"TOOL_IO_MARKER"}]}}'
    jq -nc '{type:"user",isSidechain:true,message:{content:"TOOL_IO_MARKER"}}'
    jq -nc '{type:"assistant",isMeta:true,message:{content:[{type:"text",text:"TOOL_IO_MARKER"}]}}'
    jq -nc '{type:"assistant",message:{content:[{type:"text",text:"second answer"},{type:"tool_use",input:"TOOL_IO_MARKER"}]}}'
  } >"$CLS"
  out=$(ls_ claude "$ROOT")
  grep -q '^\*\*user:\*\* first question' <<<"$out" &&
    grep -q '^\*\*assistant:\*\* second answer' <<<"$out" &&
    ! grep -q TOOL_IO_MARKER <<<"$out"
}

test_claude_compact_summary_included() {
  {
    jq -nc '{type:"user",isCompactSummary:true,message:{content:"SUMMARY_BODY"}}'
    cu "after compaction"
    ca "ok"
  } >"$CLS"
  out=$(ls_ claude "$ROOT")
  grep -q SUMMARY_BODY <<<"$out" && grep -q '2 messages' <<<"$out"
}

test_claude_drops_bash_output() {
  { cu "hi"; cu "<bash-stdout>TOOL_IO_MARKER</bash-stdout>"; ca "yo"; } >"$CLS"
  out=$(ls_ claude "$ROOT")
  grep -q hi <<<"$out" && ! grep -q TOOL_IO_MARKER <<<"$out"
}

test_codex_digest_text_only() {
  {
    meta "$ROOT"
    xu "codex question"
    xa "codex answer"
    jq -nc '{type:"response_item",payload:{type:"function_call",arguments:"TOOL_IO_MARKER"}}'
    jq -nc '{type:"response_item",payload:{type:"reasoning",summary:[{text:"TOOL_IO_MARKER"}]}}'
    xm developer input_text TOOL_IO_MARKER
    jq -nc '{type:"event_msg",payload:{message:"TOOL_IO_MARKER"}}'
  } >"$RO"
  out=$(ls_ codex "$ROOT")
  grep -q '^\*\*user:\*\* codex question' <<<"$out" &&
    grep -q '^\*\*assistant:\*\* codex answer' <<<"$out" &&
    ! grep -q TOOL_IO_MARKER <<<"$out"
}

test_claude_drops_later_tag_block() {
  {
    jq -nc '{type:"user",message:{content:[{type:"text",text:"hi"},{type:"text",text:"<system-reminder>TOOL_IO_MARKER</system-reminder>"}]}}'
    ca "yo"
  } >"$CLS"
  out=$(ls_ claude "$ROOT")
  grep -q '^\*\*user:\*\* hi' <<<"$out" && ! grep -q TOOL_IO_MARKER <<<"$out"
}

test_codex_drops_later_agents_md_block() {
  {
    meta "$ROOT"
    jq -nc '{type:"response_item",payload:{type:"message",role:"user",content:[{type:"input_text",text:"real q"},{type:"input_text",text:"# AGENTS.md instructions for /x\nTOOL_IO_MARKER"}]}}'
    xa "ok"
  } >"$RO"
  out=$(ls_ codex "$ROOT")
  grep -q '^\*\*user:\*\* real q' <<<"$out" && ! grep -q TOOL_IO_MARKER <<<"$out"
}

test_codex_zst() {
  command -v zstd >/dev/null || { echo "SKIP test_codex_zst"; return 0; }
  { meta "$ROOT"; xu "zst question"; xa "zst answer"; } | zstd -q -o "$CX/rollout-2.jsonl.zst"
  out=$(ls_ codex "$ROOT")
  grep -q 'zst question' <<<"$out"
}

test_codex_drops_injected_agents_md() {
  { meta "$ROOT"; xu $'# AGENTS.md instructions for /x\nINJECTED_RULES'; xu "real first"; xa "ok"; } >"$RO"
  out=$(ls_ codex "$ROOT")
  list=$(ls_ codex "$ROOT" --list)
  ! grep -q INJECTED_RULES <<<"$out" && [ "$(cut -f5 <<<"$list")" = "real first" ]
}

test_codex_cwd_filter() {
  { meta "/elsewhere"; xu "q"; } >"$RO"
  out=$(ls_ codex "$ROOT" --list 2>&1); rc=$?
  [ $rc = 1 ] && grep -q 'last-session: none' <<<"$out"
}

test_redacts() {
  msg=$(cat <<'EOF'
keys sk-abcdefghijklmnopqrstuvwx and sk_live_abc123 and ghp_abcdefghijklmnopqrstuvwx
aws AKIAABCDEFGHIJKLMNOP slack xoxb-1234567890-abcdef
jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.c2lnbmF0dXJl
Authorization: Bearer opaqueABCD1234efgh5678 and AIzaSyD4f3Kq9ZxLmN0pQrStUvWxYz123456789
-----BEGIN RSA PRIVATE KEY-----
MIIEPRIVATEBODYabc
-----END RSA PRIVATE KEY-----
url https://bob:hunter2@host/x
DB_PASSWORD=hunter2
api_key: abc999 and my_token=tok777
{"password": "JSONPW1", 'api_key' = 'x9y8z7'}
-----BEGIN PRIVATE KEY-----
UNTERMBODY
EOF
)
  { cu "$msg"; ca "noted"; } >"$CLS"
  out=$(ls_ claude "$ROOT")
  for s in sk-abcdefghijklmnopqrstuvwx sk_live_abc123 ghp_abcdefghijklmnopqrstuvwx AKIAABCDEFGHIJKLMNOP \
    xoxb-1234567890-abcdef c2lnbmF0dXJl MIIEPRIVATEBODYabc opaqueABCD1234efgh5678 AIzaSyD4f3Kq9ZxLmN0pQrStUvWxYz123456789 hunter2 abc999 tok777 JSONPW1 x9y8z7 UNTERMBODY; do
    ! grep -q "$s" <<<"$out" || { echo "leaked $s"; return 1; }
  done
  grep -q 'https://bob:\[redacted\]@host/x' <<<"$out" && grep -q 'DB_PASSWORD=\[redacted\]' <<<"$out"
}

test_window() {
  { cu "old"; ca "ok"; } >"$CLS"
  touch -d '2 days ago' "$CLS"
  out=$(ls_ claude "$ROOT" --list 2>&1); rc=$?
  [ $rc = 1 ] && grep -q 'last-session: none' <<<"$out"
}

test_caps() {
  long=$(head -c 5000 /dev/zero | tr '\0' Z)
  { cu "hello"; cu "$long"; } >"$CLS"
  out=$(ls_ claude "$ROOT")
  [ "$(tr -cd Z <<<"$out" | wc -c)" = 1500 ]
}

test_list_format() {
  first=$(head -c 100 /dev/zero | tr '\0' q)
  { cu "$first"; ca "a"; cu "second"; } >"$CLS"
  out=$(ls_ claude "$ROOT" --list)
  [ "$(wc -l <<<"$out")" = 1 ] &&
    awk -F'\t' 'NF==5 && $1 ~ /^[0-9a-f]{8}$/ && $3==3 && length($5)==80 {ok=1} END{exit !ok}' <<<"$out"
}

test_nth() {
  { cu "older"; ca "a"; } >"$CLS"
  touch -d '1 hour ago' "$CLS"
  { cu "newer"; ca "a"; } >"$CD/s2.jsonl"
  out=$(ls_ claude "$ROOT" --nth 2)
  grep -q older <<<"$out" && ! grep -q newer <<<"$out"
}

test_file_binds_to_listed_session() {
  { cu "older"; ca "a"; } >"$CLS"
  touch -d '1 hour ago' "$CLS"
  { cu "newer"; ca "a"; } >"$CD/s2.jsonl"
  p=$(ls_ claude "$ROOT" --list | awk -F'\t' '/older/ {print $4}')
  touch "$CLS"
  out=$(ls_ claude "$ROOT" --file "$p")
  grep -q older <<<"$out" && ! grep -q newer <<<"$out" || return 1
  echo x >"$HOME/outside.jsonl"
  ls_ claude "$ROOT" --file "$HOME/outside.jsonl" >/dev/null 2>&1; [ $? = 1 ]
}

test_list_empty_preview_keeps_fields() {
  ca "only answer" >"$CLS"
  out=$(ls_ claude "$ROOT" --list)
  IFS=
  { cu "q"; ca "a"; } >"$CLS"
  for n in 0 abc; do
    out=$(ls_ claude "$ROOT" --nth "$n" 2>&1); rc=$?
    [ $rc = 1 ] && grep -q '^usage:' <<<"$out" || return 1
  done
}

test_none_exits_1() {
  out=$(ls_ claude "$ROOT" 2>&1); rc=$?
  [ $rc = 1 ] && grep -q 'last-session: none' <<<"$out"
}

for t in $(compgen -A function test_); do
  out=$( (setup; "$t") 2>&1); rc=$?
  grep '^SKIP' <<<"$out"
  [ $rc = 0 ] || { fails+=("$t"); echo "FAIL $t"; }
done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
exit $((${#fails[@]} > 0))
\t' read -r id a n path prev <<<"$out"
  [ "$n" = 1 ] && [ "$path" = "$CLS" ] && [ -z "$prev" ]
}

test_list_ids_distinct() {
  { cu "q"; ca "a"; } >"$CLS"
  { cu "q"; ca "a"; } >"$CD/s2.jsonl"
  out=$(ls_ claude "$ROOT" --list)
  [ "$(cut -f1 <<<"$out" | sort -u | wc -l)" = 2 ]
}

test_nth_must_be_positive() {
  { cu "q"; ca "a"; } >"$CLS"
  for n in 0 abc; do
    out=$(ls_ claude "$ROOT" --nth "$n" 2>&1); rc=$?
    [ $rc = 1 ] && grep -q '^usage:' <<<"$out" || return 1
  done
}

test_none_exits_1() {
  out=$(ls_ claude "$ROOT" 2>&1); rc=$?
  [ $rc = 1 ] && grep -q 'last-session: none' <<<"$out"
}

for t in $(compgen -A function test_); do
  out=$( (setup; "$t") 2>&1); rc=$?
  grep '^SKIP' <<<"$out"
  [ $rc = 0 ] || { fails+=("$t"); echo "FAIL $t"; }
done
[ ${#fails[@]} = 0 ] && echo "ALL PASS"
exit $((${#fails[@]} > 0))
