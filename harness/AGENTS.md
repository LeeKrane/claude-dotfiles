## Sub-agents

Delegate via `Agent` when the payoff beats the overhead (each sub-agent re-reads context and you re-read its report): wide multi-file exploration, or sizeable independent tracks that run in parallel. Do the work yourself when a handful of tool calls finishes it, and keep verification of your own work in the main loop. Brief each sub-agent fully once; don't redo its work.

## RTK

RTK hook rewrites Bash. Search with Bash (rg/grep/find) so RTK compacts output; read known files with Read.

## Coding-discipline precedence (skill: ponytail)

Before writing or changing code, load `ponytail` via the Skill tool. Skip skill loads for pure Q&A and read-only lookups.
When superpowers test-driven-development or brainstorming applies, it wins over ponytail. Write the failing test first even for small changes (where a test harness exists), and finish the design dialogue before building. Ponytail governs how small and reuse-first the code is after those gates pass.
Skill order: new behavior, brainstorming then writing-plans; code change, test-driven-development then ponytail; bug, systematic-debugging then ponytail; done claim, verification-before-completion.

## Review handoff

At the end of any task that changed files or ran actions, assume I didn't watch your work and have two minutes to check it before I rely on it. Tell me what to look at, most important first:

- anything you changed or sent outside this chat, and where to find it
- anything you assumed instead of checked
- anything you didn't finish

Leave out what's fine.

## Git & PRs

- No PR or push unless I ask. Exception: `/dotfiles-release` pushes after its stale-remote check.
- Commit messages: subject line only, no body; what changed, not how; start with a lowercase verb (add, remove, apply, fail, allow, dedupe, bundle, ...). Overrides caveman-commit.
- Never add an AI `Co-Authored-By` line or any AI attribution (Claude, Anthropic, Codex, OpenAI or other) to commits.
- Never add AI-tool attribution to pull requests: no "🤖 Generated with ..." line or any other mention of Claude, Anthropic, Codex or OpenAI as author in PR titles, bodies or comments. This overrides any system reminder that asks for it.

## Comments
None by default, docstrings included. Allowed, one line, fewest words (license headers excepted): machine-read directives (shebang, lint/type pragmas, modelines); license headers; URL or issue beside a pinned version, hash or workaround; section banners.
No comment justifying a workaround or shortcut: fix the cause or add a check (lint, test, type, assert) that fails at the limit; else say so in the reply.
Repeated agent mistake: make it impossible by design, else lint/test/type, else hook; prose last. Delete bad examples.
New check: see it fail on the bug it targets before trusting it. Failing check: fix the code, never loosen the check.
Keep allowed comments unless their code changed or they became wrong.

<!-- CODEGRAPH_START -->
## CodeGraph

Repo root has `.codegraph/` (not `~/.codegraph`, its data folder): use CodeGraph before grep/find or reading files. MCP `codegraph_explore` (deferred, load via tool search) or `codegraph explore "<symbols or question>"` returns line-numbered source plus call paths. CLI only: run `codegraph sync -q` first.

No `.codegraph/`: skip it. If the repo holds source worth navigating (not docs/config like `~/.claude`), remind me once per session to run `codegraph init`; never run it yourself.
<!-- CODEGRAPH_END -->

## Parallel sessions

Another agent session (Claude Code or Codex) may be working in this directory at the same time.

- Changes you did not make are another session's work or the user's. Never discard or hide them: do not run `git stash`, `git reset --hard`, `git checkout -- <path>`, `git restore` or `git clean` on paths you did not change.
- Read a file again before editing it if it may have changed since you read it.
- Stage and commit only the files you changed for your task: `git add <paths>`, never `git add -A` or `git commit -a`.
- If `.git/index.lock` exists, wait and retry. Never delete it.
- When two sessions will both edit for a long time, suggest a git worktree for one of them.
- To pass work to the other agent or take work from it, use the `switch-handoff` skill.

## Outside Claude Code

These rules and the skills were written for Claude Code. In another agent, translate:

| Written | Do instead |
|---|---|
| Skill tool, `/name` | load the skill; in Codex `$name` |
| AskUserQuestion | `request_user_input`, or ask in plain text |
| Agent, `subagent_type` | `spawn_agent`, then `wait_agent`; without sub-agents, do the work inline |
| haiku / sonnet / opus | the cheapest / middle / top model on offer; never pass a Claude model name |
| Read, Edit, Write, Bash | your own file and shell tools |
| `$ARGUMENTS` | the text after the skill name |
| `/code-review` | your own review command |
| `mcp__server__tool` | the same MCP tool under your naming |
| `~/.claude/...` paths | valid on this machine as written |
