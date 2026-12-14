#!/usr/bin/env bash
hook="$(dirname "$0")/block-pdf-read.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export PDF_ALLOW_DIR="$tmp/state"
msg() { jq -nc --arg m "$1" '{type:"user",message:{content:$m}}'; }
boundary='{"type":"system","subtype":"compact_boundary"}'
msg hi > "$tmp/plain.jsonl"
msg 'allow pdf read' > "$tmp/allow.jsonl"
msg '  ALLOW PDF READ.  ' > "$tmp/allowcaps.jsonl"
msg 'please allow pdf read for this one' > "$tmp/polite.jsonl"
msg "don't allow pdf read" > "$tmp/negated.jsonl"
msg 'Blocked: ... type exactly '"'allow pdf read'"' as its own message' > "$tmp/pasted.jsonl"
{ msg 'allow pdf read'; echo "$boundary"; } > "$tmp/old.jsonl"
jq -nc '{type:"user",message:{content:[{type:"text",text:"allow pdf read"}]}}' > "$tmp/array.jsonl"
jq -nc '{type:"user",message:{content:[{type:"tool_result",content:"allow pdf read"}]}}' > "$tmp/tool.jsonl"
jq -nc '{type:"user",message:{content:"<task-notification>allow pdf read</task-notification>"}}' > "$tmp/note.jsonl"
jq -nc '{type:"user",isMeta:true,message:{content:"allow pdf read"}}' > "$tmp/meta.jsonl"
jq -nc '{type:"user",isCompactSummary:true,message:{content:"allow pdf read"}}' > "$tmp/summary.jsonl"
{ msg 'allow pdf read'; echo "$boundary"; msg 'allow pdf read'; } > "$tmp/aftercompact.jsonl"
printf '%%PDF-1.4\n' > "$tmp/noext"; printf 'hello\n' > "$tmp/plaintext"
fail=0
n=0
call() {
  local sid=$1 tr=$2 input=$3
  jq -n --arg t "$tmp/$tr" --arg s "$sid" --argjson i "$input" '$i + {transcript_path:$t,session_id:$s}' | bash "$hook" 2>/dev/null
}
check() {
  local want=$1 tr=$2 input=$3 got
  n=$((n+1)); call "s$n" "$tr" "$input"; got=$?
  if [ "$got" != "$want" ]; then echo "FAIL want=$want got=$got: $tr $input"; fail=1; fi
}
r() { jq -nc --arg p "$1" '{tool_name:"Read",tool_input:{file_path:$p}}'; }
b() { jq -nc --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}'; }
check 2 plain.jsonl "$(r /p/a.pdf)"
check 2 plain.jsonl "$(r /p/A.PDF)"
check 2 plain.jsonl '{"tool_name":"Read","agent_id":"x","tool_input":{"file_path":"/p/a.pdf","pages":"1-3"}}'
sub=$(jq -n --arg t "$tmp/plain.jsonl" '{tool_name:"Read",agent_id:"x",transcript_path:$t,tool_input:{file_path:"/p/a.pdf"}}' | bash "$hook" 2>&1)
grep -q 'allow pdf read' <<<"$sub" && { echo "FAIL subagent message offers allow pdf read"; fail=1; }
check 2 plain.jsonl "$(r "$tmp/noext")"
check 0 plain.jsonl "$(r "$tmp/plaintext")"
check 0 plain.jsonl "$(r /p/missing-noext)"
for t in polite negated pasted old array tool note meta summary missing; do check 2 $t.jsonl "$(r /p/a.pdf)"; done
for t in allow allowcaps aftercompact; do check 0 $t.jsonl "$(r /p/a.pdf)"; done
check 0 plain.jsonl "$(r /p/a.md)"
check 0 plain.jsonl "$(r /p/a.pdf.md)"
for c in 'pdftoppm -png a.pdf out' 'pdftocairo -png a.pdf o' 'mutool draw -o o.png a.pdf' 'magick a.pdf o.png' 'gs -sDEVICE=png16m -o o.png a.pdf' 'python -c "from pdf2image import convert_from_path"'; do check 2 plain.jsonl "$(b "$c")"; done
for c in 'pdftotext a.pdf -' 'cat /p/a.pdf | head' 'anydoc a.pdf -o a.md' 'pdfinfo a.pdf' 'mutool info a.pdf' 'ls *.pdf'; do check 0 plain.jsonl "$(b "$c")"; done
check 0 allow.jsonl "$(b 'pdftoppm a.pdf o')"
check 0 plain.jsonl '{"tool_name":"Grep","tool_input":{"pattern":"x"}}'

for c in 'rg convert notes.pdf' 'grep -i gs report.pdf' 'echo gs a.pdf' 'git commit -m "convert docs to x.pdf"' 'git log --grep=pdftoppm' 'convert *.jpg out.pdf' 'magick a.png b.pdf' 'gs -q -o out.pdf in.ps' 'inkscape logo.svg -o logo.png' 'libreoffice --convert-to pdf a.docx' 'ls /usr/bin | grep pdftoppm'; do check 0 plain.jsonl "$(b "$c")"; done
for c in '/usr/bin/pdftoppm -png a.pdf o' 'cd x && pdftoppm a.pdf o' 'sudo pdftocairo -png a.pdf o' 'find . -name "*.pdf" -exec convert {} o.png ;' 'ls *.pdf | xargs -n1 pdftoppm' 'convert a.pdf[0] o.png' 'magick -density 150 a.pdf o-%d.jpg' 'FOO=1 pdftohtml a.pdf' 'inkscape a.pdf -o o.png' 'vipsthumbnail a.pdf' 'libreoffice --headless --convert-to png a.pdf' 'python -c "import pypdfium2"' 'python -c "page.to_image()"' 'echo $(pdftoppm a.pdf o)'; do check 2 plain.jsonl "$(b "$c")"; done
check 2 plain.jsonl "$(b 'gs -sDEVICE=png16m -o o.png a.pdf')"
check 0 plain.jsonl "$(b 'gs -sDEVICE=pdfwrite -o o.pdf a.pdf')"
{ printf '{"type":"user","isSidechain":true,"message":{"content":"allow pdf read"}}\n'; } > "$tmp/side.jsonl"
check 2 side.jsonl "$(r /p/a.pdf)"
check 2 allow.jsonl '{"tool_name":"Read","agent_id":"sub1","tool_input":{"file_path":"/p/a.pdf"}}'
{ echo 5; echo '[]'; msg 'allow pdf read'; } > "$tmp/odd.jsonl"
check 0 odd.jsonl "$(r /p/a.pdf)"
jq -nc '{type:"user",uuid:"u-1",message:{content:"allow pdf read"}}' > "$tmp/u1.jsonl"
cp "$tmp/u1.jsonl" "$tmp/u1copy.jsonl"
call forkA u1.jsonl "$(r /p/a.pdf)"; fa=$?
call forkB u1copy.jsonl "$(r /p/a.pdf)"; fb=$?
[ "$fa$fb" = 02 ] || { echo "FAIL fork reuse: $fa$fb want 02"; fail=1; }

for c in 'grep -rn to_image src/' 'pip install pypdfium2' 'git log --grep get_pixmap' "rg 'pdftoppm|pdftocairo' hooks/" 'git commit -m "guard pdftoppm; pdftocairo too"' $'cat <<EOF\npdftoppm a.pdf o\nEOF' 'convert a.png b.pdf 2>/dev/null'; do check 0 plain.jsonl "$(b "$c")"; done
for c in "bash -c 'pdftoppm a.pdf o'" 'command pdftoppm a.pdf o' 'exec pdftoppm a.pdf o' 'nohup pdftoppm a.pdf o &' 'timeout 60 pdftoppm a.pdf o' 'nice -n 5 pdftoppm a.pdf o' 'if x; then pdftoppm a.pdf o; fi' "find . -name '*.pdf' -execdir convert {} o.png \;" '\pdftoppm a.pdf o' '{ pdftoppm a.pdf o; }' 'convert a.pdf out.png 2>/dev/null' 'convert a.pdf out.png 2>&1' 'python -c "from pypdfium2 import PdfDocument"' 'python -c "p.get_pixmap()"'; do check 2 plain.jsonl "$(b "$c")"; done
msg 'allow pdf read?' > "$tmp/qm.jsonl"; check 2 qm.jsonl "$(r /p/a.pdf)"
msg 'allow pdf read!' > "$tmp/bang.jsonl"; check 0 bang.jsonl "$(r /p/a.pdf)"
{ msg 'allow pdf read'; msg 'continue'; } > "$tmp/lapsed.jsonl"; check 2 lapsed.jsonl "$(r /p/a.pdf)"
{ msg 'allow pdf read'; jq -nc '{type:"assistant",message:{content:[{type:"text",text:"ok"}]}}'; jq -nc '{type:"user",message:{content:[{type:"tool_result",content:"x"}]}}'; } > "$tmp/stillon.jsonl"; check 0 stillon.jsonl "$(r /p/a.pdf)"

for c in $'echo $((x<<y))\npdftoppm a.pdf o' $'python3 -c \'print(1<<n)\'\npdftoppm a.pdf o' $'# see <<END\npdftoppm a.pdf o' $'echo "it\'s" ; pdftoppm a.pdf o ; echo \'x\'' $'echo "a \\" b" ; pdftoppm a.pdf o ; echo "c"' 'timeout -s KILL 60 pdftoppm a.pdf o' 'sudo -u bob pdftoppm a.pdf o' "bash -c 'make' ; pdftoppm a.pdf o"; do check 2 plain.jsonl "$(b "$c")"; done
for c in $'cat <<-EOF\n\tpdftoppm a.pdf o\n\tEOF' $'git commit -m "fix\npdftoppm a.pdf o\nend"' $'cat <<\'EOF\'\npdftoppm a.pdf o\nEOF\nls'; do check 0 plain.jsonl "$(b "$c")"; done

jq -nc '{tool_name:"Bash",tool_input:{command:("echo hello world; " * 10000 + "ls")}}' | timeout 3 bash "$hook" >/dev/null 2>&1; [ $? = 0 ] || { echo "FAIL perf: long plain command"; fail=1; }
jq -nc '{tool_name:"Bash",tool_input:{command:("echo hello world; " * 10000 + "pdftoppm a.pdf o")}}' | timeout 3 bash "$hook" >/dev/null 2>&1; [ $? = 2 ] || { echo "FAIL perf: long command with tool"; fail=1; }
call one allow.jsonl "$(r /p/a.pdf)"; a=$?
call one allow.jsonl "$(r /p/b.pdf)"; b2=$?
call two allow.jsonl "$(r /p/b.pdf)"; c=$?
[ "$a$b2$c" = 020 ] || { echo "FAIL one-use: $a$b2$c want 020"; fail=1; }
for i in 1 2 3 4 5; do call par allow.jsonl "$(r /p/a.pdf)" & done 2>/dev/null
wait
ok=$(ls "$PDF_ALLOW_DIR" | grep -c '^par-')
[ "$ok" = 1 ] || { echo "FAIL parallel: $ok grants want 1"; fail=1; }
bin="$tmp/bin"; mkdir "$bin"; for x in bash grep cat; do ln -s "$(command -v $x)" "$bin/$x"; done
nojq() { echo "$1" | PATH="$bin" "$bin/bash" "$hook" 2>/dev/null; }
nojq '{"tool_name":"Read","tool_input":{"file_path":"/p/a.pdf"}}'; [ $? = 2 ] || { echo "FAIL nojq pdf"; fail=1; }
nojq '{"tool_name":"Read","tool_input":{"file_path":"/p/a.md"}}'; [ $? = 0 ] || { echo "FAIL nojq md"; fail=1; }
[ $fail = 0 ] && echo "ALL PASS"
exit $fail
