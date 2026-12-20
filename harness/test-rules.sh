#!/usr/bin/env bash
cd "$(dirname "$0")/.." || exit 1
fails=()

test_headings() {
  local want got
  want=$'Sub-agents\nRTK\nCoding-discipline precedence (skill: ponytail)\nReview handoff\nGit & PRs\nComments\nCodeGraph\nParallel sessions\nOutside Claude Code'
  got=$(grep '^## ' harness/AGENTS.md | sed 's/^## //')
  [ "$got" = "$want" ]
}

test_import_first_line() {
  [ "$(head -n1 CLAUDE.md)" = "@harness/AGENTS.md" ]
}

test_single_source() {
  [ -z "$(comm -12 <(grep '^## ' CLAUDE.md | sort) <(grep '^## ' harness/AGENTS.md | sort))" ]
}

test_no_imports_in_shared() {
  ! grep -q '^@' harness/AGENTS.md
}

test_project_rules_link() {
  [ -L AGENTS.md ] && [ "$(readlink AGENTS.md)" = ".claude/CLAUDE.md" ]
}

for t in test_headings test_import_first_line test_single_source test_no_imports_in_shared test_project_rules_link; do
  $t 2>/dev/null || fails+=("$t")
done
if [ ${#fails[@]} -eq 0 ]; then echo "ALL PASS"; else printf 'FAIL %s\n' "${fails[@]}"; exit 1; fi
