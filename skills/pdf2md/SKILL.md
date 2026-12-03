---
name: pdf2md
description: Convert a PDF to clean Markdown with the local anydoc CLI, then clean up the conversion noise without losing any content. Use whenever the user wants a PDF turned into Markdown, a .md version of a PDF, a PDF's text extracted or tidied for notes, docs, or LLM input, or runs /pdf2md, even if they never say "anydoc" or "cleanup".
argument-hint: "<PDF path or name>"
---

# pdf2md

Pipeline: PDF -> `anydoc` Markdown -> cleaned Markdown. Result: `<dir>/<stem>.md` beside the PDF. The PDF is never moved or edited.

**Why two stages:** anydoc is fast and deterministic but leaves layout noise (page furniture, glyph bullets, tables packing whole pages). Cleanup removes noise only. A missing sentence is worse than a leftover footer, so the main thread verifies the subagent with a word diff instead of trusting its report.

**Never use the Read tool on a PDF, and never turn PDF pages into images** (`pdftoppm`, `mutool draw`, `magick`, ...). This skill exists so PDF pages never enter context as images or OCR'd text. The `block-pdf-read.sh` hook enforces both for you and every subagent. If it blocks, do not look for another route: convert with anydoc and read the Markdown. Text extraction by CLI is not blocked, but anydoc is the path here. Only the user can lift the block, by typing exactly `allow pdf read` as its own message (it covers one blocked call). You may tell them the phrase exists; never type it yourself.

Run all shell checks under `LC_ALL=C.UTF-8` so greps and counts handle non-ASCII text.

## 0. Preflight

`anydoc --version` must succeed. If not, stop: "Rebuild the dotfiles so `anydoc` is on PATH."

## 1. Resolve

- Argument is an existing path: use it.
- Else `find <root> -maxdepth 6 -iname '*<arg>*.pdf' -not -path '*/.git/*'` (`<root>` = git toplevel, else cwd; add `.pdf` if absent). One hit: use it. Several: ask which. None: stop.

`<stem>` = name without `.pdf`; `<dir>` = the PDF's directory; `<scratch>` = a fresh temp directory outside `<dir>`. If `<dir>/<stem>.md` exists, ask before overwriting; if the user agrees, first copy it to `<scratch>/<stem>.previous.md`.

## 2. Convert

```bash
anydoc "<pdf>" -o "<scratch>/<stem>.raw.md"
```

- Exit 3: scanned pages need OCR. Stop, ask before `--ocr hosted`, naming the file that would be uploaded to Firecrawl.
- Exit 1 or 2: report the `anydoc:` line and stop.
- Exit 0: run `wc -w` on the raw file. Under about 50 words per page (`pdfinfo` gives the page count, else ask): stop and tell the user the PDF looks image-only or the extraction failed.
- Then `cp "<scratch>/<stem>.raw.md" "<dir>/<stem>.md"`. The raw file stays untouched as the backup.

## 3. Clean (subagent, model sonnet)

Dispatch one `general-purpose` subagent with `model: sonnet` and this brief, filled in. Wait for its report.

> Rewrite `<dir>/<stem>.md` in place. Raw backup: `<scratch>/<stem>.raw.md`. Work from these two Markdown files only. Never use the Read tool on any PDF (a hook blocks it); where structure is ambiguous, decide from the text, else keep the text unchanged and list its line numbers. Helper scripts allowed in `<scratch>` only.
> Preserve every piece of content verbatim in its original language: no translation, summary, rewording, reordering or added facts. Only restructure and remove noise. When unsure whether something is noise, keep it.
> Large files: work in chunks of about 2000 lines with Edit. Never rewrite the whole file with Write: a cut-off tail goes unnoticed.
> 1. Page or slide content packed into table rows or cells: unpack into normal sections. Keep a table only where the content is tabular.
> 2. Repeated page furniture (running headers/footers, page numbers, copyright lines, breadcrumbs), including fragments glued into words: remove, but keep one author/source line under the title.
> 3. Glyph bullets (`u `, `•`, `▪`, `§`, Wingdings leftovers), several inline per line: one `- ` item per line, nested where the text implies it.
> 4. Headings: one `#` title; `##`/`###` following the document's own structure, source order kept; never merge sections that are not adjacent. A section with no recoverable title gets a bare `###` and goes on the low-confidence list.
> 5. Line-wrap hyphenation ("Soft- ware") joined; real compound hyphens kept.
> 6. Footnotes, captions, figure/table labels, formulas, code, URLs, numbers, citations, references: keep exactly. Diagram text: list its labels under one `Diagram labels:` line; never invent relations. That label is the only text you add.
> 7. Multi-column pages whose text came out interleaved: do not reorder; list the line ranges as low-confidence.
> Report: changes made; the exact patterns removed as furniture or glyphs, with counts; every other removed or changed fragment with its raw-file line number; low-confidence line numbers (cleaned file).

### Verify (main thread, never skip)

1. Word diff: `diff <(tr -s '[:space:]' '\n' <"<scratch>/<stem>.raw.md" | sort) <(tr -s '[:space:]' '\n' <"<dir>/<stem>.md" | sort) | grep '^<'` lists every raw word missing from the clean file. Each must belong to a reported furniture pattern, a glyph bullet, or a joined hyphenation. Anything else is a loss.
2. Compare `wc -w` and `wc -m` of both files, and the last 5 lines of each, to catch truncation.
3. Re-run the subagent's furniture greps: 0 hits outside the byline; no glyph bullets left.
4. Any unexplained loss: restore the lost text from the raw file yourself if it is small; otherwise re-run cleanup with a stricter brief: remove only exact repeated furniture and glyph bullets, leave tables and headings as they are.

## 4. Report

PDF path, cleaned Markdown path, raw backup path, word and character counts before/after, the verified loss list (should be only furniture, glyphs, hyphen joins), and the low-confidence line list for the user to check against the PDF. State that images and figures are not extracted by anydoc.
