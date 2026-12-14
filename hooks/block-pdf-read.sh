#!/usr/bin/env bash
in=$(cat)
w='(command|exec|nohup|timeout|stdbuf|sudo|time|nice|env|xargs)'
opt='([[:space:]]+(-[skunC][[:space:]]+[A-Za-z0-9_]+|-[^[:space:]]+|[0-9]+[smhd]?))*'
pre='((^|[;&|(`{!]|[$][(]|(^|[[:space:]])(then|do|else))[[:space:]]*(('"$w$opt"')[[:space:]]+)*|[[:space:]]-exec(dir)?[[:space:]]+)([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:];&|()`]*/)?[\]?'
imgout='[.](png|jpe?g|tiff?|gif|webp|bmp|ppm|pnm)[[:space:]]*([0-9]*>&?[^[:space:];&|]*[[:space:]]*)*($|[\]?[;&|])'
py='[.](get_pixmap|to_image)[(]|(import|from)[[:space:]]+(pdf2image|pypdfium2)|convert_from_path[(]'
msg="Blocked: direct PDF reads and PDF-to-image tools are off (token saving). Use the pdf2md skill (Skill tool, skill: pdf2md): it converts with anydoc and you read the Markdown. If the user really wants this done directly, tell them they can type exactly 'allow pdf read' as its own message; it covers one blocked call. Never type it yourself."
block() { echo "$msg" >&2; exit 2; }
norm() {
  awk '
    skip { buf = buf $0 "\n"; if ($0 ~ "^[ \t]*" end "$") { skip = 0; buf = "" }; next }
    { if (match($0, /(^|[^<[:alnum:]_)])<<-?[[:space:]]*[\x27"]?[A-Za-z_][A-Za-z0-9_]*/)) {
        s = substr($0, RSTART, RLENGTH); sub(/^[^<]*<<-?[[:space:]]*[\x27"]?/, "", s); end = s; skip = 1; buf = "" }
      print }
    END { if (skip) printf "%s", buf }' \
  | sed -E 's/(^|[^[:alnum:]_])(bash|sh|zsh|dash)[[:space:]]+-[a-z]*c[[:space:]]+\x27([^\x27]*)\x27/\1; \3 ;/g; s/(^|[^[:alnum:]_])(bash|sh|zsh|dash)[[:space:]]+-[a-z]*c[[:space:]]+"([^"]*)"/\1; \3 ;/g' \
  | awk '
    { out = ""; n = length($0)
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1)
        if (st == 0) {
          if (c == "\\") { out = out c substr($0, i + 1, 1); i++ }
          else if (c == "\047") { st = 1; qb = c }
          else if (c == "\"") { st = 2; qb = c }
          else out = out c
        } else if (st == 1) {
          qb = qb c
          if (c == "\047") { st = 0; out = out "Q" }
        } else {
          qb = qb c
          if (c == "\\") { qb = qb substr($0, i + 1, 1); i++ }
          else if (c == "\"") { st = 0; out = out "Q" }
        }
      }
      if (st) qb = qb "\n"
      print out }
    END { if (st) printf "%s", qb }'
}
img_tool() {
  local raw n; raw=$(cat)
  grep -qiE 'pdf|to_image|get_pixmap|magick|convert|inkscape|ghostscript|soffice|libreoffice|(^|[^[:alnum:]_])gs([^[:alnum:]_]|$)' <<<"$raw" || return 1
  if [ ${#raw} -gt 20000 ]; then n=$raw; else n=$(norm <<<"$raw"); fi
  grep -qiE "$pre(pdftoppm|pdftocairo|pdftopng|pdftohtml|vipsthumbnail)([^[:alnum:]_-]|$)|$pre(mutool[[:space:]]+(draw|convert)|inkscape[^|;&]*[.]pdf|(gs|ghostscript)[^|;&]*-sDEVICE=(png|jpeg|tiff|pnm|bmp|pcx)|(libreoffice|soffice)[^|;&]*--convert-to[[:space:]]+(png|jpe?g|svg|tiff?))" <<<"$n" \
    || grep -qiE "$py" <<<"$raw" \
    || { grep -qi '[.]pdf' <<<"$raw" && grep -qiE "$pre(magick|convert)[[:space:]][^|;&]*$imgout" <<<"$n"; }
}
if ! command -v jq >/dev/null; then
  grep -qiE '[.]pdf|pdftoppm|pdftocairo|pdftopng' <<<"$in" && block
  exit 0
fi
case $(jq -r '.tool_name // empty' <<<"$in") in
  Read)
    p=$(jq -r '.tool_input.file_path // empty' <<<"$in")
    grep -qiE '[.]pdf$' <<<"$p" || { [ -f "$p" ] && [ "$(head -c5 "$p")" = '%PDF-' ]; } || exit 0 ;;
  Bash) jq -r '.tool_input.command // empty' <<<"$in" | img_tool || exit 0 ;;
  *) exit 0 ;;
esac
[ -n "$(jq -r '.agent_id // empty' <<<"$in")" ] && { msg="Blocked: direct PDF reads and PDF-to-image tools are off (token saving). Use the pdf2md skill (Skill tool, skill: pdf2md) and read the Markdown. A sub-agent cannot get this unblocked; if the Markdown is not enough, say so in your report to the lead."; block; }
tp=$(jq -r '.transcript_path // empty' <<<"$in")
sid=$(jq -r '.session_id // "none"' <<<"$in")
if [ -f "$tp" ]; then
  key=$(jq -Rnr --arg sid "$sid" '[inputs | fromjson? | select(type == "object")] as $t
    | def last_of(f): $t | to_entries | map(select(.value | f)) | last;
    last_of(.type == "user" and .isSidechain != true and .isCompactSummary != true and .isMeta != true
       and (.message.content | type) == "string" and (.message.content | startswith("<") | not)) as $p
    | (last_of(.type == "system" and .subtype == "compact_boundary").key // -1) as $c
    | if $p != null and $p.key > $c and ($p.value.message.content | test("^[[:space:]]*allow pdf read[.!]*[[:space:]]*$"; "i"))
      then ($p.value.uuid // ($sid + "-" + ($p.key | tostring))) else empty end' "$tp" 2>/dev/null | tr -c 'A-Za-z0-9_\n-' _)
  d=${PDF_ALLOW_DIR:-$HOME/.local/state/pdf-read-allow}
  if [ -n "$key" ] && mkdir -p "$d" && ( set -C; : > "$d/$key" ) 2>/dev/null; then exit 0; fi
fi
block
