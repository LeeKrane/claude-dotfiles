# Changelog

Integer versions. Newest first. Local installed version lives in `.dotfiles-version` (gitignored).

## v61 — 2026-12-29

New skill to update other machines over SSH.

- **Skills:** added `/dotfiles-apply-remote <host> [host…]` (`skills/dotfiles-apply-remote/`, self-authored). It follows `/dotfiles-apply` on each host over SSH, driven from the current session, so the host needs no Claude login. Only the `git pull` uses agent forwarding (`ssh -A`). Steps that need `sudo`, a login or a terminal UI are listed as manual follow-up. It runs only when invoked explicitly and is not linked into Codex.
- **Docs:** README skill table and command list updated. SETUP.md unchanged.

Nothing to install beyond the `git pull`.

## v60 — 2026-12-29

Removed claude-mem and the advisor, default model Opus, and a rule for Codex sub-agents.

- **Plugins:** removed plugin `claude-mem@thedotmack` and marketplace `thedotmack` (thedotmack/claude-mem) from `settings.json`. Seven plugins remain, five of them enabled.
- **Hooks:** removed `hooks/patch-claude-mem-quota.sh`, `hooks/claude-mem-account-switch.sh`, `hooks/claude-mem-codex.sh`, `hooks/inject-advisor.sh` and `hooks/log-advisor.sh` with their tests. `settings.json` no longer registers any SessionStart, Stop or SubagentStop hook; UserPromptSubmit keeps only `codegraph prompt-hook`.
- **Settings:** `model` changed from `fable` to `opus`. Removed `advisorModel` and the env variable `CLAUDE_CODE_ENABLE_EXPERIMENTAL_ADVISOR_TOOL`. Added `autoMode.allow` with `$defaults` and a rule that allows `codex exec --approve-for-me` when the user asked for Codex instead of sub-agents.
- **CLAUDE.md:** the sub-agent section says how to run Codex in place of sub-agents: newest Astra for opus, Sol for sonnet, Luna for haiku.
- **Codex:** `harness/codex/overrides` no longer adds the MCP server `claude-mem`, and `harness/claude-mem-mcp.sh` is removed with its test. `harness/codex/hooks.json` drops the four claude-mem hooks (SessionStart, UserPromptSubmit, PostToolUse, Stop). `harness/run.sh` drops the exception for claude-mem's observer `app-server`. `harness/verify.sh` checks for `codegraph` only.
- **Update audit:** `audit/` no longer tracks claude-mem or checks its patch anchor.
- **Docs:** removed the advisor plan and spec from `docs/superpowers/`. `REPO-SKILLS.md`: `frontend-design` covers impeccable only, and usage reviews read session transcripts. README, SETUP.md and `docs/update-audit-ci.md` updated.

Nothing new to install. On other machines: `/dotfiles-apply` uninstalls `claude-mem@thedotmack`, removes the `thedotmack` marketplace and its plugin cache, and runs `harness/sync.sh`, which takes the claude-mem hooks out of `~/.codex/hooks.json`; if Codex asks, trust the remaining hooks again (`/hooks`). Stop a claude-mem worker that is still running. `~/.claude-mem` (the recorded memories) and `state/advisor-metrics.jsonl` are no longer used; delete them only if you do not want to keep the data. Then restart Claude Code.

## v59 — 2026-12-21

claude-mem's worker no longer pauses on Claude usage limits.

- **Hooks:** `hooks/patch-claude-mem-quota.sh` now patches three more places in every cached `plugins/cache/*/claude-mem/*/scripts/worker-service.cjs`: the usage guard (95% five-hour, 93% weekly, "rejected" status) always lets the request through, the quota cooldown (30 minutes, 90 seconds after a rate limit) is zero, and the 5-minute probe hold is zero. It still classifies teamclaude's "temporarily limiting requests" reply as a quota error. The patch also applies to builds that already carry that phrase, and restarts the worker through `POST /api/admin/restart` when a file changed. `test-patch-claude-mem-quota.sh` covers the new cases.
- **Docs:** README hook rows reworded. SETUP unchanged.

Nothing to install beyond the `git pull`; start a new Claude Code session so the SessionStart hook patches and restarts the worker.

## v58 — 2026-12-20

Default model Fable, ponytail for Codex sub-agents, and two Codex wrapper and test fixes.

- **Settings:** `settings.json` `model` changed from `sonnet` to `fable`. `advisorModel` stays `opus`.
- **Hooks:** `harness/codex/hooks.json` registers `hooks/inject-ponytail-agent.sh` on Codex `SubagentStart`. The script now also handles that event: it prints the ponytail line for sub-agents that may write code and skips `explorer`, `Plan`, investigators and reviewers. Its Claude PreToolUse behaviour is unchanged. `test-inject-ponytail-agent.sh` covers the Codex cases.
- **Harness:** `harness/run.sh` starts `codex app-server` without the overrides when `CODEX_HOME` is claude-mem's observer home (`*/claude-mem-codex-app-server-*/codex-home`); every other call keeps them. `test-run.sh` covers both cases.
- **Tests:** `harness/test-sync.sh` puts the real `rm` in a second directory of its test `PATH`, so it passes inside Claude Code, whose `rm` guard on `PATH` calls the next `rm`.

No plugin, marketplace, skill or MCP changes. On other machines: `/dotfiles-apply` runs `harness/sync.sh`, which merges the new `SubagentStart` entry into `~/.codex/hooks.json`; then trust the new hook in Codex (`/hooks`). README and SETUP.md updated.

## v57 — 2026-12-20

Codex support: Claude Code and Codex now share this repo's rules, skills, hooks and MCP servers, and can hand a task to each other.

- **Rules:** most of `CLAUDE.md` moved to the new `harness/AGENTS.md`, which `CLAUDE.md` imports with `@harness/AGENTS.md`; model tiers, code review and file writes stay in `CLAUDE.md`. `harness/AGENTS.md` gained "Parallel sessions" and "Outside Claude Code" sections. The v56 sub-agent wording is carried over. New root `AGENTS.md` links to `.claude/CLAUDE.md`.
- **New `harness/`:** `run.sh` (the `codex` wrapper: passes `harness/codex/overrides` as `-c` flags and removes Claude and teamclaude variables), `agent.sh` (`agent codex`, `agent switch <claude|codex>`, `agent verify codex [--live]`), `sync.sh` with `merge-json.sh` (links `~/.codex/AGENTS.md` and `~/.agents/skills/<name>`, merges `harness/codex/hooks.json` into `~/.codex/hooks.json`), `verify.sh` (14 offline checks), `handoff.sh` and `last-session.sh`, `lint-skills.sh` with `skills.allow`, `claude-mem-mcp.sh`, and a test per script.
- **Codex overrides:** `CLAUDE.md` as fallback project file, MCP servers `codegraph` and `claude-mem`, `features.code_mode=true`, `features.memories=true`.
- **Hooks:** new `hooks/adapt.sh` (Codex PreToolUse adapter in front of `block-env-access.sh`) and `hooks/claude-mem-codex.sh` (records Codex sessions into claude-mem on SessionStart, UserPromptSubmit, PostToolUse and Stop), each with a test. `block-env-access.sh` now says "the agent's reach" in its message.
- **Skills:** new `switch-handoff`. Nine manual-only skills gained `agents/openai.yaml` so Codex does not start them by itself. `/dotfiles-apply` has a new step 4b that runs `harness/sync.sh` and `harness/verify.sh codex`; `/dotfiles-release` has a new step 1b that runs the lint, every test and `sync.sh --check`.
- **Other:** `.gitignore` now tracks `AGENTS.md` and `harness/`. Added `docs/superpowers/plans/2026-12-16-multi-harness-switching.md` (with the sitting results), `docs/superpowers/plans/2026-12-18-google-harness.md` and `docs/research/2026-12-20-chatgpt-pro-personal-vs-business.md`. README and SETUP.md (new section 6d "Codex") updated.

No `settings.json`, Claude plugin or marketplace changes. On other machines: `/dotfiles-apply` runs `harness/sync.sh` and `harness/verify.sh codex` and shows their output. For Codex itself follow SETUP.md section 6d once per machine: on NixOS hosts `just switch` to a `~/.dotfiles` that has `modules/home/desktop/agents.nix` (wrappers `codex` and `agent`, ChatGPT desktop app), then `codex login` in a plain terminal, trust the hooks in Codex, install the superpowers and caveman plugins for Codex, and set `CLAUDE_MEM_PROVIDER_BY_SOURCE` to `{"codex":"codex"}` in `~/.claude-mem/settings.json`. Until the hooks are trusted there, verify reports `FAIL guard-trust`.

## v56 — 2026-12-14

Prompt and hook cleanup from a prompt audit and a harness audit for current models.

- **Hooks:** `settings.json` no longer registers `inject-advisor.sh` on `SubagentStart`, and `hooks/inject-advisor.sh` now handles `UserPromptSubmit` only, so sub-agents no longer get the advisor nudge. `hooks/block-pdf-read.sh` gives sub-agents their own block message, which no longer offers the `allow pdf read` bypass they can't use. Both tests were updated.
- **CLAUDE.md:** the sub-agent section now says to delegate only when the payoff beats the overhead and to keep verification in the main loop, replacing the "delegate bulky work, main thread orchestrates" rule. The model routing is unchanged.
- **Minimal output style:** rule 3 is now "No recap", with no list of steps taken in final reports. Rule 6 allows one line before a multi-step run, one per finding or change of plan, and one result message.
- **Skills:**
  - `council-review` points to `/code-review` instead of the missing `/adversarial-review`. Its call counts are fixed (`--quick` 5 vs 12, adaptive 12 to 32), and so are its question counts (four, plus a fifth with `--confidence`). It drops its changelog section, the "CRITICAL"/"think hard" wording and the word caps.
  - `setup-matt-pocock-skills/domain.md` points to the `grilling` skill instead of the missing `/grill-with-docs`.
  - `wayfinder` drops its "if in doubt, load both skills" line.
  - `context-audit` drops "STOP HERE", takes MCP cost from `/context` instead of a fixed per-server figure, and also scans `~/.claude/skills`.
  - `dotfiles-release` sends a machine that is behind to `/dotfiles-apply`, and one that has diverged to a rebase and then `/dotfiles-apply`. The `dotfiles-apply` description now says it pulls.
- **README:** updated the sub-agents summary and the hooks table.

No plugin, MCP or tool changes. On other machines: run `/dotfiles-apply`, then restart Claude Code for the hook change.

## v55 — 2026-12-14

`settings.json` env: removed `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` (it blocks the plan lookup Claude Desktop's Code Mode needs) and added `DISABLE_TELEMETRY=1`, `DISABLE_ERROR_REPORTING=1` and `DISABLE_BUG_COMMAND=1` in its place; server feature flags are now fetched, and the Nix package wrapper keeps the auto-updater off. Added `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1`, so Claude Desktop offers Code Mode (with auto mode) in its Code tab. README (settings list) and SETUP.md (`claude-plain` note) updated. No plugin, hook, MCP or script changes. On other machines: on NixOS hosts `just switch` to `~/.dotfiles` `68d3b11` or later first, or `claude-plain` starts in Code Mode; then `git pull`, restart Claude Code, and accept Desktop's "Turn on Code Mode" prompt once per account.

## v54 — 2026-12-06

`statusline-command.sh`: ctx bar turns red from 90% of `autoCompactWindow` (was 100%), warning that compaction is imminent; gold from 70% unchanged. README statusline row updated. No plugin, hook, MCP or settings changes. On other machines: `git pull`; no restart needed.

## v53 — 2026-12-06

`settings.json`: `autoCompactWindow` 300000 to 250000, so auto-compact budgets against 250K; the statusline ctx bar and `NNNK/<window>K` label follow it automatically. README (settings list) and SETUP.md (`claude-plain` note) updated from 300K to 250K. No plugin, hook, MCP or script changes. On other machines: `git pull`; restart Claude Code to apply the new window.

## v52 — 2026-12-04

`skills/dotfiles-apply/SKILL.md`: `/dotfiles-apply` now starts with a new step 0, `git -C ~/.claude pull --ff-only`, and stops with the error if the pull fails (no stash, reset or merge); the "installed > latest" warning no longer blames a missing pull. README (`/dotfiles-apply` description) and SETUP.md (update note) reworded to match. No plugin, hook, MCP or settings changes. On other machines: `git pull` once by hand (the old skill does not pull); no restart needed.

## v51 — 2026-12-04

`statusline-command.sh`: ctx token count now sums `context_window.current_usage` (input + cache creation + cache read) instead of `used_percentage × context_window_size`, which showed about 3.3× too many tokens (e.g. 140K for 40K) after the Claude Code update made `used_percentage` relative to the 300k compact window while `context_window_size` still reported 1M; falls back to the old calculation when `current_usage` is null. README statusline row updated. No plugin, hook, MCP or settings changes. On other machines: `git pull`.

## v50 — 2026-12-04

Added `skills/triage/` (`/triage`): mattpocock/skills@d65391149dbb pinned copy (`SKILL.md`, `AGENT-BRIEF.md`, `OUT-OF-SCOPE.md`; `GLOSSARY.md` renamed to `CONTEXT.md` locally; upstream `agents/openai.yaml` left out; vetted by manual read only). `settings.json`: added `triage` `"off"` to `skillOverrides` (19 overrides), so it is not listed globally; `REPO-SKILLS.md` `engineering-skills` entry (path, enable fragment) now includes it, so projects turn it on with `"triage": "on"`. README (file table, skill list, override count, per-project list) and SETUP.md (pinned-copy list, verify step) updated. No plugin, hook or MCP changes. On other machines: `git pull`; restart Claude Code.

## v49 — 2026-12-04

`settings.json`: removed the `setup-matt-pocock-skills` `"off"` override (18 overrides remain), so `/setup-matt-pocock-skills` is listed again globally. README (override count, per-project list) and `REPO-SKILLS.md` (`engineering-skills` enable fragment) updated to match. No plugin, hook or MCP changes. On other machines: `git pull`; restart Claude Code.

## v48 — 2026-12-03

Added self-authored skill `skills/pdf2md/` (`/pdf2md`): converts a PDF to Markdown with the `anydoc` CLI (already on PATH from the NixOS dotfiles), cleans noise in a sonnet subagent without dropping content, and verifies the result with a word diff against the raw conversion; the PDF is never read. Added PreToolUse hook `hooks/block-pdf-read.sh` (matcher `Read|Bash` in `settings.json`, test `hooks/test-block-pdf-read.sh`): blocks the Read tool on PDFs and PDF-to-image tools (`pdftoppm`, `mutool draw`, `magick` on PDFs and similar), pointing at `/pdf2md`; the user lifts it for one call by typing `allow pdf read`. It needs `jq`; without it only inputs mentioning a `.pdf` are blocked. `settings.json`: removed the `anthropic-skills:skill-creator` `"off"` override (19 overrides remain), so that skill is listed again. README (file table, hooks table, self-authored skills, override count) and SETUP.md (verify step, slash-command check) updated. On other machines: `git pull`; no installs needed beyond `anydoc` on PATH; restart Claude Code so the new hook loads.

## v47 — 2026-12-02

Added plugin `rust-analyzer-lsp@claude-plugins-official` (user scope, enabled in `enabledPlugins`): Rust LSP manifest with no skills, hooks or MCP tools; needs the `rust-analyzer` binary on PATH (Nix per-user profile). `audit/inventory.json` tracks it; `audit/baseline.json` refreshed via `snapshot.sh` to claude-mem 17.2.0, impeccable 4.13.0 and the current security-guidance and skill-creator SHAs. README plugin table and SETUP.md install list and plugin count (8, 6 enabled) updated. On other machines: `git pull`, `claude plugin install rust-analyzer-lsp@claude-plugins-official`, update claude-mem to 17.2.0 (`claude plugin marketplace update thedotmack`, `claude plugin update claude-mem@thedotmack`), reinstall `security-guidance` if its cache differs from the marketplace, then restart Claude Code.

## v46 — 2026-12-01

`settings.json`: removed 45 no-op `skillOverrides` keys for plugin skills (`claude-mem:*`, `caveman:*`, `superpowers:*`, `impeccable:impeccable`, `watermarks-remover:*`). Claude Code ignores `skillOverrides` for plugin skills ("Overrides don't apply to plugin skills", settings-reference), so v26's "about 4.5k tokens saved" came only from the non-plugin keys. 20 keys remain: 9 `anthropic-skills:*` plus 11 own skills. A plugin's skills are hidden only by disabling the plugin in `enabledPlugins`. `REPO-SKILLS.md`: deleted the entries `superpowers-extras`, `claude-mem-planning`, `claude-mem-github`, `caveman-workflows`, `caveman-cloud` and `writing-cleanup`, whose enable recipe did nothing. Rewrote `frontend-design`: it now enables the impeccable plugin per project with `{"enabledPlugins": {"impeccable@impeccable": true}}`, pins impeccable 4.12.1 (engine 0.1.33), requires an explicit UI request, and lists manual setup and trust notes (engine download, hooks, `DO_NOT_TRACK`, live-mode Apply). The intro documents that project settings beat a user-level `false`. `skills/unslop/SKILL.md`: removed the local "Adding soul" section and step, so unslop only strips AI tells; output chained from technical-writing and blast-radius reads more neutral. `audit/inventory.json` impact notes no longer mention `skillOverrides`. README and SETUP.md updated to match. No plugin, hook or MCP changes. Nothing to do on other machines beyond `git pull`; restart Claude Code.

## v45 — 2026-12-01

Update-audit report table now lists only components with an update available or an unverifiable lookup; up-to-date components are omitted, and the report says "Everything is up to date." when none are pending. Change is in `audit/audit.mjs`. No settings, hook, plugin or MCP changes; nothing to do on other machines beyond `git pull`.

## v44 — 2026-12-01

Statusline ctx color now follows `autoCompactWindow` from `settings.json` instead of a hardcoded 300K: green below 70% of the window, gold from 70%, red from 100% (falls back to the model's context window when the key is unset). The bar and the `NNNK/<window>K` label use the same window. `statusline-command.sh` reads `autoCompactWindow` on every render. No settings, hook, plugin or MCP changes.

## v43 — 2026-12-01

New weekly audit-only CI: `.github/workflows/update-audit.yml` (Mondays 06:00 UTC plus manual dispatch) runs `audit/audit.mjs` over `audit/inventory.json` and `audit/baseline.json`, runs the `hooks/test-*.sh` suites, and files one labelled GitHub issue plus a 30-day artifact listing pending updates for plugins, Nix-pinned CLIs and pinned skills. It installs nothing and runs no SkillSpector scan. `audit/snapshot.sh` refreshes `baseline.json` from `installed_plugins.json`; run it after each plugin update. Design in `docs/update-audit-ci.md`. `.gitignore` whitelists `.github/` and `audit/`. Plugins updated at user scope: `superpowers@superpowers-dev` 6.4.1 to 7.0.2, `caveman@caveman` 4.2.0 to 5.1.0, `impeccable@impeccable` 4.11.1 to 4.12.1 (still disabled globally). On other machines: `git pull`, then `claude plugin marketplace update` for `superpowers-dev`, `caveman` and `impeccable`, then `claude plugin update` for those three; restart Claude Code. No settings, hook or MCP changes.

## v42 — 2026-12-01

New self-authored hooks wired in `settings.json`. `hooks/inject-advisor.sh` (UserPromptSubmit, SubagentStart) adds a "call advisor on non-trivial work" instruction to the main session and subagents; `hooks/log-advisor.sh` (Stop, SubagentStop) appends per-turn advisor metrics to `state/advisor-metrics.jsonl` (untracked; Phase 1 measurement, review after 2026-12-07; design in `docs/superpowers/`, now tracked via `.gitignore`). New `hooks/claude-mem-account-switch.sh` (SessionStart, UserPromptSubmit) clears claude-mem's quota pause and restarts the worker once when teamclaude's current account changes. `hooks/patch-claude-mem-quota.sh` rewritten: it no longer raises thresholds and cooldowns (claude-mem 17 ships sane ones) and instead makes the quota classifier treat teamclaude's "temporarily limiting requests" reply as a quota pause. `settings.json`: plugin `impeccable@impeccable` disabled globally (`enabledPlugins: false`; enable per project). `statusline-command.sh` ctx bar is now a 10-segment gauge of the 300K autocompact window with a `NNNK/300K` label, replacing the `┆` 30% marker. README and SETUP updated (tests, hook tables, plugin count). Needs bash, jq, flock, curl, teamclaude (already required). Nothing to install beyond the `git pull`; restart Claude Code to load the hooks; `claude plugin disable impeccable@impeccable` is already applied by `settings.json`.

## v41 — 2026-11-28

New custom output style `output-styles/minimal.md` ("Minimal": answer only what was asked, no recaps, one "Note:" line max, full detail on request; CLAUDE.md and caveman voice win over it). `settings.json` `outputStyle` changed from `Concise` to `Minimal`. `.gitignore` whitelists `output-styles/` so the style is tracked. `statusline-command.sh` ctx bar gained a dashed `┆` marker at 30% (the 300K autocompress point of a 1M window). No plugin, MCP or hook changes. Nothing to install on other machines beyond the `git pull`; restart Claude Code to pick up the style.

## v40 — 2026-11-28

Two new self-authored PreToolUse hooks enforce the ponytail rule, wired in `settings.json` after `block-env-access.sh`. `hooks/require-ponytail.sh` (matcher `Edit|Write|NotebookEdit`) denies edits of code files (extension list plus `Makefile`/`Dockerfile`) until the transcript shows the `ponytail` skill loaded or `/ponytail` typed since the last `/compact`; typing "stop ponytail" or "normal mode" opens the gate; subagent calls and a missing transcript pass. `hooks/inject-ponytail-agent.sh` (matcher `Agent`) appends a ponytail line to prompts of agents that may write code, via `updatedInput` with no permission decision (skips Explore, Plan, claude-code-guide, statusline-setup, investigators, reviewers, `isolation: remote`). Tests `hooks/test-require-ponytail.sh` and `hooks/test-inject-ponytail-agent.sh` print `ALL PASS`. Both hooks need bash and jq (already required). `CLAUDE.md` Coding-discipline precedence: skip skill loads for pure Q&A and read-only lookups, new skill-order line (brainstorming then writing-plans, TDD then ponytail, systematic-debugging then ponytail, verification-before-completion), and the manual "include follow ponytail in subagent prompts" rule is replaced by the injection hook. README (hook table, file table, conventions summary) and SETUP.md (test commands, jq row) updated. Nothing to install on other machines beyond the `git pull`; restart Claude Code to load the hooks.

## v39 — 2026-11-28

`CLAUDE.md` Git & PRs: commit messages must start with a lowercase verb (add, remove, apply, fail, allow, dedupe, bundle). `CLAUDE.md` Comments: new rule that a new check must be seen failing on the bug it targets and a failing check is fixed in code, never loosened (from the formal-verification video). `REPO-SKILLS.md` gained repo-scoped entry `create-formal-verification-skill` (pstack in cursor/plugins), pinned and vetted 2026-11-27; nothing installs globally. README and SETUP updated to match. No settings, plugin, hook or MCP changes.

## v38 — 2026-11-27

Main model switched to Sonnet with an Opus advisor: `settings.json` `model` `opus[1m]` to `sonnet` (Sonnet 5.5, native 1M context), new `advisorModel: "opus"`, and `env` `CLAUDE_CODE_ENABLE_EXPERIMENTAL_ADVISOR_TOOL=1`, because `/advisor` sits behind a server feature flag that `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` and `DO_NOT_TRACK` stop Claude Code from fetching. Added `env` `DO_NOT_TRACK=1` (turns off Impeccable telemetry and other tools that honor it). `autoCompactWindow` 400000 to 300000. Updated plugin `impeccable@impeccable` from 4.3.1 to 4.11.1 (`claude plugin marketplace update impeccable`, then `claude plugin update impeccable@impeccable`; restart). Comments rule in `CLAUDE.md` rewritten after Lauren Tan's "All Code Is Slop (Except Mine)": dropped the "non-obvious why or workaround" and ponytail `shortcut:` allowances; justification comments are banned in favor of a failing check (lint, test, type, assert) or a note in the reply; repeated agent mistakes go design, then lint/test/type, then hook, prose last. Skill `ponytail` (self-authored) now asks for an enforceable guard instead of a `shortcut:` comment. `REPO-SKILLS.md` gained repo-scoped entries `playwright-cli` (microsoft/playwright-cli) and `security-audit` (cloudflare/security-audit-skill), both pinned and vetted 2026-11-27; nothing installs globally. README and SETUP updated to match. No hook, MCP or marketplace changes.

## v37 — 2026-11-27

Rewrote skill `skill-scout` as a lean vetter (~30 KB to ~650 words). Each candidate gets one sonnet subagent that reports What, Pros, Cons, Conflicts (against installed skills, hooks and `CLAUDE.md` rules), and a security result: a SkillSpector scan plus a quick read, failing closed as `RISK: not scanned`. The skill then asks Global skill / Repo skill / Skip per candidate, and offers only the integrations that fit: a hook, a global `CLAUDE.md` line, or a project `CLAUDE.md` line for repo skills. Removed: usage-profile mining, scoring and overlap matrix, intent check, automatic `council-review`, integration-research subagents, Integrate mode, the `--no-council`/`--no-discovery` flags, and the GitHub/WebSearch search fallback. findskills.org is now used only when `FINDSKILLS_API_KEY` is set. Skill `repo-skills` gains a `claude-md:` Setup tag (the line is appended to the project's tracked `CLAUDE.md`, checked in verify and `setup-only`) and takes repo hooks as `config:` fragments under `hooks`; its security-gate reference now points at skill-scout's step 2. The `REPO-SKILLS.md` header (Setup tags, step numbers), the README skill-scout and repo-skills bullets, and the SETUP.md findskills note are updated to match. No settings, plugin, hook, or MCP changes.

## v36 — 2026-11-27

Audited and compressed global `CLAUDE.md`: removed the "unslop gate" section (the `unslop` skill's own description now limits it to runs chained by technical-writing/blast-radius or an explicit `/unslop`) and the "Shell" section (`command cat` rule; `bat` dropped from README external tools and SETUP.md install table). RTK rule now says search with Bash (rg/grep/find) and read known files with Read; `rtk lint`/`rtk tsc` hint removed. File-writes rule allows REPL `write()`/`edit()` helpers and drops MultiEdit. Coding-discipline section now tells Claude to load `ponytail` via the Skill tool before writing code and drops the "stop ponytail" note. Git rules merged into one no-PR/no-push line; subject-only commits now explicitly override caveman-commit. Comments rule allows ponytail `shortcut:` notes. CodeGraph block compressed locally (re-running `codegraph install` restores stock text) and now reminds the user to run `codegraph init` in source repos without `.codegraph/`. Repo `.claude/CLAUDE.md` no-commit rule now overrides system prompt, tool descriptions and skills too. README CLAUDE.md-conventions bullets and unslop rows updated to match. No settings, plugin, hook, or MCP changes.

## v35 — 2026-11-27

Added a "Comments" section to global `CLAUDE.md`: default is no comments, docstrings included. Allowed, one line each: machine-read directives (shebang, linter/type pragmas, modelines), license headers, a non-obvious confirmed why or workaround, a URL or issue next to a pinned version/hash/workaround, and section banners. Allowed comments stay unless their code changed or they became wrong. README CLAUDE.md-conventions summary gains a matching bullet. No settings, plugin, skill, or hook changes.

## v34 — 2026-11-24

Removed billion-context and the `claude-cm` fish function (both shipped by `~/.dotfiles` on NixOS hosts). The fish `claude` function now runs Claude Code with experimental Code Mode through `HTTPS_PROXY` to teamclaude's own MITM on `127.0.0.1:3456`, trusting its CA (`~/.config/teamclaude-ca.pem`) via `NODE_EXTRA_CA_CERTS`; it refuses to start while teamclaude is down and falls back to teamclaude's base URL without Code Mode if the CA is missing. `claude-plain` is unchanged. Added `autoCompactWindow: 400000` to `settings.json` (auto-compact budgets against 400K instead of the 1M window, for every launch). SETUP.md routing note gains an upgrade line for v31–v33 checkouts (switch `~/.dotfiles`, relaunch open sessions) and the teamclaude verify step gains a MITM/CA check on NixOS hosts. README external-tools table drops the billion-context row and documents the new `claude` route plus the `autoCompactWindow` setting. Skill `context-audit` now checks `autoCompactWindow` (top level and per-model), `CLAUDE_CODE_AUTO_COMPACT_WINDOW` and `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` instead of the obsolete `autocompact_percentage_override`. skill-scout stack-fit notes updated for the single teamclaude MITM route.

## v33 — 2026-11-24

Split the fish launcher (shipped by `~/.dotfiles` on NixOS hosts): `claude` now runs without Code Mode by default, still routed through `HTTPS_PROXY` to the billion-context MITM service (`127.0.0.1:28787`) chained to teamclaude. New fish function `claude-cm` takes the same route and adds experimental Code Mode (`CLAUDE_CODE_EXPERIMENTAL_CODE_MODE`). `claude-plain` is unchanged. README external-tools table, SETUP.md routing note, and skill-scout stack-fit notes updated to name `claude-cm`. No settings, plugin, or hook changes in this repo; machines pick up the functions from `~/.dotfiles`.

## v32 — 2026-11-24

Added 10 skills from mattpocock/skills, pinned at `d65391149dbb`. They are pinned copies under `skills/`, not `npx skills` installs, and each SKILL.md opens with a provenance comment that names the source path and any local edits. Vetted 2026-11-24 by skill-scout (SkillSpector + manual read) with a full council.

Eight are global and slash-only (`disable-model-invocation: true`, so no always-on listing cost): `/to-spec` (turns the conversation into a spec on the issue tracker), `/to-tickets` (splits a plan or spec into tracer-bullet tickets with blocking edges), `/implement` (implements a spec or tickets), `/implement-spec` (implements a `/to-spec` + `/to-tickets` result), `/spec-review` (two-axis review of the diff since a fixed point: repo coding standards and the originating spec, in parallel subagents), `/improve-codebase-architecture` (scans for deepening opportunities, writes an HTML report, then grills through the chosen one), `/teach` (stateful multi-session teaching workspace) and `/to-questionnaire` (turns an open decision into a Markdown questionnaire for someone else). Local edits: `spec-review` is upstream `code-review`, renamed so it does not shadow the built-in `/code-review`, and made slash-only. `implement` and `implement-spec` call `superpowers:test-driven-development` instead of `tdd` and `spec-review` instead of `code-review`. `improve-codebase-architecture` uses `CONTEXT.md` instead of `GLOSSARY.md`. The 7 mattpocock copies installed earlier stay at 6654f6b, unchanged.

Two are installed but turned off globally: `wizard` (generates an interactive bash script that walks a human through manual steps such as dashboards, credentials, CI secrets and cutovers; ships `template.sh`) and `codebase-design` (deep-module vocabulary plus a design-it-twice pattern with parallel subagents; local edit: `DESIGN-IT-TWICE.md` uses `CONTEXT.md`). `settings.json` `skillOverrides` sets both to `"off"` (65 overrides now). `REPO-SKILLS.md`: new `plugin`-type entry `pocock-extras` turns them back on per project, with signals for repo `kranetic` and a manual Setup note: kranetic keeps secrets in SOPS, so tell wizard to write there, not to `.env`.

Nothing to install on other machines beyond the `git pull`; restart Claude Code to pick up the new skills. Do not re-install these 10 with `npx skills`: that would overwrite the local edits. README and SETUP.md updated.

## v31 — 2026-11-24

`settings.json` `env`: removed `ANTHROPIC_BASE_URL=http://localhost:3456` and `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=75`. Settings `env` overrides the launch environment, which disabled Code Mode and bypassed billion-context. Routing now comes from the shell. On NixOS hosts, `~/.dotfiles` exports `ANTHROPIC_BASE_URL` as a session variable and runs teamclaude on every host, Pis included. It also installs billion-context 0.1.216 as a hardened MITM proxy service on `127.0.0.1:28787`, chained to teamclaude. The fish function `claude` runs Claude Code with experimental Code Mode (`CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1`) and `CLAUDE_CODE_AUTO_COMPACT_WINDOW=400000` through that proxy. `claude-plain` is stock Claude Code: no teamclaude, no billion-context, no Code Mode. Non-NixOS machines must add `export ANTHROPIC_BASE_URL=http://localhost:3456` to their shell profile, or `claude` silently skips teamclaude. `SETUP.md`: routing note rewritten, a working bypass (`env -u ANTHROPIC_BASE_URL claude`), an upgrade note, and a warning never to export `HTTPS_PROXY` globally. `README.md`: `env` list and tools table updated, new billion-context row. `skills/skill-scout/SKILL.md`: the stack-fit check now covers routing through billion-context's MITM, and the fact that non-Node tools inside a `claude` session need a CA bundle with the system CAs plus the MITM CA. No plugins, hooks or skills added or removed.

## v30 — 2026-11-24

`CLAUDE.md`: new "Review handoff" section. At the end of any task that changed files or ran actions, Claude now tells the user what to check first, most important first: anything changed or sent outside the chat and where to find it, anything assumed instead of checked, and anything unfinished. Things that are fine are left out. Instruction-only change: no plugins, hooks, settings or tools changed. Nothing to install on other machines beyond the `git pull`; new sessions pick up the rule. README updated; SETUP.md unaffected.

## v29 — 2026-11-24

`settings.json`: new SessionStart hook `bash ~/.claude/hooks/patch-claude-mem-quota.sh`. New self-authored files: `hooks/patch-claude-mem-quota.sh` and its test `hooks/test-patch-claude-mem-quota.sh` (prints `ALL PASS`). The hook patches every cached claude-mem `plugins/cache/*/claude-mem/*/scripts/worker-service.cjs` in place. It raises the usage-window thresholds and the 5-hour grace buffer above 100%, so only a real "rejected" status from the provider stops the memory observer. It also cuts the cooldown after a rejection from 30 to 2 minutes, so switching subscriptions takes effect quickly. Patterns match values, not minified names, so the patch re-applies after plugin updates; builds that no longer match are left alone. When a file changed, the hook restarts the claude-mem worker through `POST /api/admin/restart` on `CLAUDE_MEM_WORKER_PORT` (default 37700). Needs bash, sed, jq and curl, all already present. Nothing to install on other machines beyond the `git pull`; restart Claude Code to load the hook. README and SETUP.md updated.

## v28 — 2026-11-23

`settings.json`: new `env` key `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`, which turns off the auto-updater, telemetry, error reporting and `/bug`. Six new `permissions.deny` rules block Read, Edit and Grep on `**/.env` and `**/.env.*` (this also blocks the Read tool on `.env.example`). New PreToolUse Bash hook `bash ~/.claude/hooks/block-env-access.sh` runs after `rtk hook claude`. It blocks (exit 2) shell commands that touch `.env`, `.env.*` or `.env*`, and allows `.env.example`, `.env.sample`, `.env.template`, `.env.tpl`, `.env.dist` and `.envrc`. New self-authored files: `hooks/block-env-access.sh` (needs bash and jq) and its test `hooks/test-block-env-access.sh` (18 cases, prints `ALL PASS`). New repo-only files: `.claude/settings.json` sets `worktree.bgIsolation: "none"`, so background sessions edit `~/.claude` on `main` instead of in a worktree. `.claude/CLAUDE.md` holds the rule that loads only in this repo: edit on `main`, never create a worktree or branch, never commit; only `/dotfiles-release` commits. `.gitignore` allowlist now includes `hooks/`, `.claude/settings.json` and `.claude/CLAUDE.md` (`.claude/worktrees/` stays ignored). Nothing to install on other machines beyond the `git pull` (jq is already required); restart Claude Code to load the hook and env var. README and SETUP.md updated.

## v27 — 2026-11-20

Added skill `ponytail` to `skills/ponytail/`: core skill only, a pinned copy of DietrichGebert/ponytail@96608e0 (byte-identical to the vetted clone). It is not the plugin: no marketplace, no hooks, and none of its review/audit/debt/gain/help skills. It costs about 93 tok always-on and steers coding tasks toward the smallest complete change, reuse first. `CLAUDE.md`: new "Coding-discipline precedence (skill: ponytail)" section. superpowers test-driven-development and brainstorming win over ponytail (failing test first even for small changes, design dialogue before building). "stop ponytail" turns off only ponytail, because "normal mode" also reverts caveman. Implementation prompts for subagents must say "follow ponytail", because subagents don't load skills. `REPO-SKILLS.md`: new `condom` entry (murphyaidanbusiness-ux/condom@855995a, pre-ship security and legal audit) for `KraneticFitness` and `krane-solutions-business-orchestration`, to install once a backend route or deploy exists. Its Setup makes it slash-only (`skillOverrides` `"user-invocable-only"`) and keeps `CONDOM-REPORT.md` out of git. Verdicts of the 2026-11-20 skill-scout run and full council: skipped the ponytail plugin, karpathy-guidelines (multica-ai/andrej-karpathy-skills), and mattpocock/skills `tdd`, `diagnosing-bugs` and `improve-codebase-architecture`. Deferred mattpocock `to-spec` and `to-tickets`, because they need an upstream upgrade of the installed copies that would overwrite the local wayfinder sonnet pin. Kept the 7 installed mattpocock copies at 6654f6b. Nothing to install on other machines beyond the `git pull`. README and SETUP.md updated.

## v26 — 2026-11-20

`settings.json`: new `skillOverrides` block sets 63 skills to `"off"` after a `/doctor` usage scan found them unused, saving about 4.5k tokens of skill listing per session. Affected: 19 `claude-mem:*` skills (all except `mem-search`), 19 `caveman:*` skills (all except `caveman` and `cavecrew`), 4 `superpowers:*` (`executing-plans`, `dispatching-parallel-agents`, `writing-skills`, `diagnosing-superpowers`), `impeccable:impeccable`, both `watermarks-remover:*` skills, 9 `anthropic-skills:*` claude.ai skills, and the own skills `context-audit`, `domain-modeling`, `grilling`, `prototype`, `wayfinder`, `setup-matt-pocock-skills`, `blast-radius`, `cleanup-session-codebase`, `cleanup-whole-codebase`. The plugins themselves stay enabled, so their hooks keep running: caveman mode, claude-mem recording, and watermarks-remover cleaning. Plugin `skill-creator@claude-plugins-official` is disabled (`enabledPlugins: false`) but stays installed. `REPO-SKILLS.md`: 10 new `plugin`-type entries re-enable those skills per project through a `skillOverrides: "on"` fragment in `<project>/.claude/settings.local.json`: `engineering-skills`, `codebase-cleanup`, `superpowers-extras`, `frontend-design`, `claude-mem-planning`, `claude-mem-github`, `caveman-workflows`, `caveman-cloud`, `writing-cleanup` and `office-documents`. The registry intro now documents that a project's local `"on"` overrides the global `"off"`. `CLAUDE.md`: new "File writes" rule: create and change files only with Write/Edit/MultiEdit/NotebookEdit, never through Bash, so the watermarks-remover PostToolUse hook sees every write. The RTK rule now prefers Bash for reading and searching only. Nothing to install on other machines beyond the `git pull`; re-enable any skill in `/skills` if needed. README and SETUP.md updated.

## v25 — 2026-10-08

`REPO-SKILLS.md`: added project-scope entry `pdf-to-obsidian-notes`, a self-authored skill vendored in the new directory `vendor/pdf-to-obsidian-notes/` (no upstream, no Pin). Given a PDF path or name, plus an optional handwritten lecture-notes `.md`, it converts the PDF with the `anydoc` CLI and cleans the conversion in a sonnet subagent that never reads the PDF. It then writes Obsidian study notes with `obsidian-notes-creator`, merging in the lecture notes with callouts for lecture-only content and conflicts. The PDF, the cleaned Markdown and the lecture notes move to `_original_/` beside the PDF, and all notes are written flat where the PDF was. New registry field `Requires` (optional): this entry requires `convert-documents-to-markdown` and `obsidian-notes-creator`. `skills/repo-skills/SKILL.md` now pulls Required entries into the proposal, pre-approves them with named args, installs them first and verifies them, and supports vendored-skill installs (`cp -r` from `vendor/<name>/`, no Pin). Depends on the `anydoc` package from the NixOS dotfiles (`pkgs/anydoc`). Nothing installed globally; nothing to do on other machines beyond the `git pull`. README and SETUP.md repo-scoped lists and the `/repo-skills` and `vendor/` descriptions updated.

## v24 — 2026-10-08

`REPO-SKILLS.md`: added project-scope entry `convert-documents-to-markdown` (firecrawl/anydoc @261fc25), a skill that converts docx/pptx/xlsx/odt/ods/odp/rtf/epub and legacy doc/ppt/xls to Markdown, plus scanned PDFs via Firecrawl's hosted OCR. Vetted by skill-scout (council skipped at user request), SkillSpector `--no-llm` 12/LOW (one real finding, unpinned `npx`, fixed by local edit) and a full manual read. Vendored with local edits in the new tracked directory `vendor/convert-documents-to-markdown/` (`.gitignore` now allowlists `vendor/`): calls the Nix-pinned `anydoc` CLI instead of `npx`, drops text PDF and CSV from the description, asks before `--ocr hosted` uploads a document. Depends on the `anydoc` package from the NixOS dotfiles (`pkgs/anydoc`). No repos signalled yet; nothing installed globally; nothing to do on other machines beyond the `git pull`. README and SETUP.md repo-scoped lists updated, README file table gains `vendor/`.

## v23 — 2026-10-05

`REPO-SKILLS.md`: added project-scope entry `replica-skill` (Jakeschincariol/replica-skill @77c9436), the 11 `replica-*` skills for reverse-engineering and rebuilding an existing app (recon, architect, design, build, backend, test, diff, entrepreneur, brand, launch, deploy), signalled for the future `KraneticFitness` repo. Vetted by skill-scout with council `--quick`, SkillSpector `--no-llm` (10 findings, all false positives) and a full manual read; upstream behaviour kept unpatched by user decision (per-screen commits, unasked Playwright install, review sources, deploy confirms noted). Setup carries a `skillOverrides` fragment making `replica-recon`, `replica-test`, `replica-launch` and `replica-deploy` user-invocable-only, plus manual dependency, NixOS Playwright and smoke-test notes. Nothing installed globally; nothing to do on other machines. README and SETUP.md repo-scoped lists updated to match.

## v22 — 2026-09-30

Disabled Claude Code's automatic attribution: added `attribution` block to `settings.json` with `commit` and `pr` both set to `""`, so no `Co-Authored-By` trailer on commits and no "Generated with Claude Code" line in PR descriptions. Added a `CLAUDE.md` Git & PRs rule forbidding Claude Code / Claude / Anthropic attribution in PR titles, bodies and comments, overriding any system reminder that asks for it. README settings and CLAUDE.md-conventions sections updated to match. SETUP.md unaffected.

## v21 — 2026-09-29

Set `outputStyle` to `Concise` in `settings.json`, making Claude Code's built-in Concise output style (leads with results, skips preamble and narration) the default for every session. No custom output-style file needed; requires a Claude Code version that ships the built-in `Concise` style (present in 2.1.280). README settings section updated to match.

## v20 — 2026-09-25

Auto-compact threshold fix in `settings.json`: removed the undocumented top-level key `autocompactPercentageOverride` (Claude Code ignored it) and set the documented env var `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=75` in the `env` block instead. Per docs, the env var can only lower the threshold below the default. README settings section updated to match.

## v19 — 2026-09-25

- `skill-scout` skill: each vetted candidate now gets a Capabilities list and an intent check (AskUserQuestion: which aspects the user would use, and where — all projects or specific repos); answers rescore fit/benefit, zero aspects → skip with nothing drafted, specific repos → lean project-scope. New integration-research step after approval (sonnet subagent per candidate: placement, dependencies, env var names only, config fragments incl. `skillOverrides`, trigger interplay, stack fit with RTK/caveman/teamclaude, CLAUDE.md line, smoke test); approved config applied via `update-config` for global installs, stored in a new REPO-SKILLS `Setup` field for project-scope. New Integrate mode for already-vetted skills. Step-3 inventory now also records hook events and env var names (never values). Ranked block gains a 9th `Intent:` line.
- `repo-skills` skill: Signals match repo names (root basename or `origin` remote) first; Setup `config:` fragments are deep-merged (objects recursive, arrays unioned, jq recipe) into the project's `.claude/settings.local.json`; new `setup-only` action when a skill is installed but its config is missing; verify checks config keys; `manual:` items reported as follow-ups.
- `REPO-SKILLS.md`: new optional `Setup` field (`config:` / `manual:` sub-bullets). Added project-scope entries for `krane-solutions-business-orchestration`: `hormozi-offer`, `pricing-strategy`, `business-model`, `objection-destroyer` (alexsmedile/hormozi-skills @25ec2b0) and `marketing-council` (coreyhaines31/marketingskills @5b2c000, manual-only via `skillOverrides` `user-invocable-only`). All five re-vetted by skill-scout + full council with SkillSpector 2.12.0 and full manual reads; each carries a 2026-10-16 usage review.
- SkillSpector is now expected on PATH for skill-scout's security gate (installed outside this repo).

## v18 — 2026-09-22

Added teamclaude (KarpelesLab/teamclaude, npm `@karpeleslab/teamclaude`, pinned `1.1.21`) as a mandatory multi-account proxy that pools Team/Enterprise seats and rotates on quota. `settings.json` `env` gains `ANTHROPIC_BASE_URL=http://localhost:3456`; no `ANTHROPIC_API_KEY`/`ANTHROPIC_AUTH_TOKEN` is set, so Claude Code stays in subscription mode (loopback clients skip the proxy key). New SETUP step 3b: `npm install -g @karpeleslab/teamclaude@1.1.21`, `teamclaude login` per seat, set `"autoUpdate": false` in `~/.config/teamclaude.json` (blocks silent self-update to a possibly compromised npm release), `teamclaude service install` (systemd `--user` unit / macOS LaunchAgent; no linger). Seat tokens live only in `~/.config/teamclaude.json`, never tracked. Verify step adds `teamclaude status`. Bootstrap caveat documented in SETUP.md and README: an agent-driven setup or `/dotfiles-apply` of this release only works after temporarily removing the `ANTHROPIC_BASE_URL` line from `settings.json` until the proxy runs, then restoring it with `git checkout -- settings.json`. README: teamclaude row in external tools, base-URL line in the settings summary.

## v17 — 2026-09-22

Main model switched from Fable to Opus 5.5: settings.json `model` is
now `opus[1m]`, and a new `modelSettings` block pins
`claude-opus-5-5` `effortLevel` to `medium`. CLAUDE.md sub-agent rule
relaxed from "always delegate" to "delegate bulk work": small bounded
jobs (1–3 tool calls on a known file or symbol) now run inline; model
tiers unchanged. council-review Devil's Advocate pinned to `opus`
(was "strong model"). wayfinder research subagents pinned to `sonnet`
(local edit to the mattpocock/skills copy; reinstalling via
`npx skills` overwrites it). README settings and sub-agent summary
updated to match.

## v16 — 2026-09-22

dotfiles-release now pushes: step 8 renamed "Commit and push" and ends
with `git push origin main` after the commit. Safe because step 1 (v14)
already fetched and refused if the remote held anything newer; on a
rejected or failed push the skill leaves the commit local, never forces
or retries, and reports the exact error for the user to pull/rebase and
re-run. Final report states push outcome. CLAUDE.md "Git & PRs" gains
the matching exception to "never push unless explicitly asked" for
/dotfiles-release only. README skill description updated. No plugin,
marketplace, MCP, hook, or settings changes.

## v15 — 2026-09-22

settings.json: `permissions.defaultMode` set to `auto` (user scope, so it
applies in every project) — the safety classifier approves routine
actions instead of prompting per call; Claude Code falls back to default
mode with a notice where auto mode is unavailable. Decided via /doctor,
which found the rest of the setup healthy: settings parse, hooks fast
(rtk PreToolUse median 25ms), CLAUDE.md lean at ~570 tokens, no
derivable or migratable content, usage window too thin (first day) to
judge unused skills/plugins. Also deleted two stale skill-creator plugin
cache copies on this machine (active c447c3207a42 kept). README
settings summary and SETUP verify step updated. No plugin, marketplace,
MCP, hook, or skill changes; other machines get the new default on pull.

## v14 — 2026-09-22

dotfiles-release gains a mandatory step 1 "Sync with the remote first":
`git fetch origin`, compare `HEAD` against `origin/main` and the remote
`CHANGELOG.md`'s topmost version against the local one; if the remote
has commits local lacks or a higher version, refuse to release and tell
the user to `git pull`, `/dotfiles-apply`, then re-run. Fetch failure
also stops the release. Former steps 1-7 renumbered 2-8; final report
now states the remote was checked. README skill description updated.

CLAUDE.md Shell rule rewritten portable: `cat` may be aliased to `bat`
in fish, zsh, or bash depending on machine; always use `command cat`
(bypasses aliases and functions in every shell) instead of the old
`/usr/bin/cat`, which does not exist on NixOS. Peer-verified on this
machine: alias lives only in interactive fish, `command cat` resolves
to coreutils in fish, zsh, bash, and the Bash tool shell. README
CLAUDE.md summary updated to match.

Machine note: this NixOS host lacked the `codegraph` MCP server (SETUP
step 5, part of the v1 baseline); registered with
`claude mcp add codegraph --scope user -- codegraph serve --mcp`. Other
machines: verify `claude mcp list` shows `codegraph`, register if not.

## v13 — 2026-09-16

skill-scout run 2026-09-11 for study/exam-prep skills.
obsidian-notes-creator (szeyu/vibe-study-skills @ be514bd) registered
project-scope in REPO-SKILLS.md and installed into bsc-ba. Skipped
szeyu/vibe-study-skills@exam-prep (deleted upstream, generic prose),
anthropics/claude-for-legal@study-plan (bar-exam logic,
plugin-coupled), and @exam-forecast (no past exams available;
revisit if they appear). Council `--quick` diversity LOW. No global
install; nothing to do on other machines beyond pulling the registry.

## v12 — 2026-09-11

skill-scout split into two stages. Stage 1 Find (new steps 3-4, no
council or security gate) searches findskills.org's API and skills.sh's
`npx skills find` CLI for candidates, falling back to WebSearch/WebFetch
only when both together return fewer than 4 unique hits per term; the
user then picks which candidates are worth vetting via AskUserQuestion,
with a refine-terms loop capped at 3 search rounds per run. Stage 2 Vet
is the former pipeline (setup inventory, ranking, council-review,
SkillSpector security gate, install) unchanged except it now runs only
on picks, and its steps renumbered 3-9 to 5-11. New optional env var
`FINDSKILLS_API_KEY` (free key via `npx findskills auth` or
findskills.org/developers) lifts findskills' one-guest-query-per-run
cap; without it Find still runs, just rate-limited. REPO-SKILLS.md and
skills/repo-skills/SKILL.md cross-refs updated for the renumbering
(project-scope verdict step 8 -> 10, security gate step 6 -> 8).

## v11 — 2026-09-07

New repo-scoped skills registry (`REPO-SKILLS.md`, root, tracked) and its
consumer `skills/repo-skills/SKILL.md` (`/repo-skills`): skills vetted and
wanted but never installed or enabled globally, applied per project instead —
a pinned skill copy under `.claude/skills/` (excluded via `.git/info/exclude`)
or a plugin re-enable in `.claude/settings.local.json`. First entries:
`video-shotcraft` (Vincentwei1021/video-shotcraft @ 5f047c7c, Remotion
product/promo videos) and `brag` (latent-spaces/brag @ 1f8d9ade, HeyGen
Hyperframes launch videos; Hyperframes CLI installed separately per project).
skill-scout step 8 gains a `project-scope` verdict that appends a registry
entry instead of installing. Removed plugin taste-skill@taste-skill and its
marketplace Leonxlnx/taste-skill entirely (globally disabled since v2, never
re-enabled anywhere): dropped from `enabledPlugins`, `extraKnownMarketplaces`,
the README plugin table, and the SETUP install lines; 7 plugins remain, all
enabled. dotfiles-apply gains a removal action form (plugin uninstall,
marketplace remove) so removal-only releases are not applied as no-ops.

## v10 — 2026-09-07

Removed plugin `frontend-design@claude-plugins-official` (uninstalled
via `claude plugin uninstall`, dropped from enabledPlugins). Verdict of
the 2026-09-07 skill-scout run + council: its SKILL.md is a strict
subset of the enabled `impeccable` plugin (aesthetic direction,
typography, anti-generic rules), with none of impeccable's critique,
audit, DESIGN.md, or live-browser machinery — two skills on the same UI
trigger for no capability gain. Same run skipped all 20 evaluated
candidates globally (emil design skill, refero, web-artifacts-builder,
ui-ux-pro-max, ponytail, diagram-design, visual-plan, graphify,
humanizer, karpathy skills, dream, brag, video-shotcraft, Context7,
mcp-builder, webapp-testing, seo-audit, programmatic-seo, ai-seo, cro);
verdict cached in project memory. Enabled plugin count is now 7 of 8
installed (taste-skill stays disabled).

## v9 — 2026-09-07

skill-scout report format rewrite (skills/skill-scout/SKILL.md), driven
by the first v8 scout run's terminal output and one opus peer review.
Step 7 ranked list is now a numbered list with one fact per line per
candidate — name plus a one-line "what it does" from its SKILL.md,
Overlap → counterpart, Cost (per form: skill always-on/on-invocation,
hook injected tok/session, MCP schema, hybrid halves joined with +),
Form, Score, Call with fixed council markers (council-corrected from X:
reason / council-unreviewed / council risk not applied — diversity
Low), Because (decisive fact, defined by the Flips-if test; cost
numbers must be paired with the usage count they are weighed against),
Flips if. Wide tables banned: every other report table capped at 4
columns, step 3 replacement comparison reoriented to measure |
candidate | counterpart, council table to candidate | call | what it
changed (step 5 preamble aligned). Step 4 skip one-liner removed —
every candidate goes through the step 7 block, briefing limited to
non-skip candidates.

## v8 — 2026-09-07

skill-scout skill rewrite (skills/skill-scout/SKILL.md), peer-reviewed by
three independent reviewers. New mandatory step 5: every scout run with
candidates auto-invokes the council-review skill (one council per run,
`--measure-diversity` always on; full mode on any FULL overlap, replace
call, hook/hybrid candidate, or top-two scores within 3 points; `--quick`
otherwise; new `--no-council` opt-out flag). The council debates four
questions — overlap correctness, real-vs-imagined gaps, fit with this
setup, and form (skill vs hook vs hybrid) — from a neutral question with
the draft verdict placed in CONTEXT as one option, a preamble asking for
a per-candidate Recommendation table and skipping cwd auto-context, and
explicit rules for consuming Error Catch / Value Tension / Blind Spots /
What You Lose / Diversity Check and for pre-flight declines. Step 3 adds
a replacement comparison table (always-on cost per form — skill, plugin,
hook, MCP — on-invocation cost, capability delta, trigger quality,
provenance, security) ending in keep/replace/alongside/skip. Step 4
score now has scales (fit and benefit 1–5, overlap penalty 0/2/4, token
penalty 0–3 by net always-on tokens) and a form check naming the hook
event. Step 8 gains install branches for keep, alongside, replace, hook
(drafted via update-config, shown before enabling, skill never
installed) and hybrid. Security gate: findings get explicit
dispositions, hook-bound candidates still scanned and read. Old
"offer /council-review on close calls" step removed.

## v7 — 2026-09-01

Statusline rewrite (statusline-command.sh), decided via /council-review
runs plus format interview. New: 7-day rate-limit segment now shows its
reset moment as ↻ + German two-letter weekday + local time (weekday
dropped when the reset lands today) — absolute weekday+time chosen over
a relative countdown; 7-day color is now pace-aware (severity = max of
raw percent and burn pace vs elapsed window fraction, so 40% one day
into the week goes red while 40% at mid-week stays green). New
prompt-cache segment as the last element: green Nerd Font flame
(U+F0238) while warm, gold flame + minutes-remaining when under ~25% of
TTL, muted-blue snowflake when cold/expired; self-omits on Claude Code
<2.1.251 or before the first API response (note: jq's `//` treats
`false` as absent — `.prompt_cache.warm` needs an explicit null check).
The 5h segment's "resets" label is now the same ↻ icon. Removed the
(NNNK/NNNK) token-count text from the ctx segment (bar + percent only).
Refactored all field extraction into a single jq call (was ~8 forks per
render). Council-rejected and not added: 7d bar, threshold-gated
display, spend_limit segment, session cost, lines added/removed, mode
flags, PR/worktree/vim/elapsed-time segments.

## v6 — 2026-09-01

Installed plugin skill-creator from claude-plugins-official (ships with
Claude Code). Authored self-made skill skill-scout with it: researches,
evaluates, and vets candidate skills/plugins against real usage data
(history.jsonl + claude-mem mining, FULL/PARTIAL/NONE overlap matrix,
fit × benefit − overlap ranking with per-candidate work/token briefings,
mandatory SkillSpector + full-manual-read security gate, install-channel
preference marketplace > npx skills > vendoring, /council-review --quick
offer on close calls, analyze-then-ask default — never installs without
approval). Model-invoked on explicit phrases ("scout skills", "evaluate
this skill/plugin", "audit my skills", "should I install X") and via
/skill-scout.

Converted the four self-authored commands to skills 1:1 (user-invoked
only, disable-model-invocation): /dotfiles-release, /dotfiles-apply,
/cleanup-session-codebase, /cleanup-whole-codebase now live under
skills/; the commands/ directory is removed. Slash invocation unchanged.

Known pitfall documented: the watermarks-remover clean-mode PostToolUse
hook strips `description:` lines from markdown frontmatter written via
the Write/Edit tools — write skill frontmatter via shell commands, or
temporarily disable the hook, when authoring skills.

## v5 — 2026-09-01

Extended the /dotfiles-release command with a doc-consistency pass: before
committing, it now checks README.md (file/skill tables, per-skill
descriptions, plugin table) and SETUP.md (marketplace/install command
lists, skills-CLI registrations, verify-step checks) against the release's
changes, so current-state docs can no longer drift from the changelog the
way SETUP.md did between v2 and v4. Commit step renumbered accordingly.
README now distinguishes self-authored commands (the four cleanup/dotfiles
slash commands) from installed third-party skills, with source attribution
per entry (context-audit marked "source unknown"). Repaired v2-era drift in
the README plugin table: removed ui-ux-pro-max, added security-guidance and
frontend-design, marked taste-skill globally disabled.

## v4 — 2026-09-01

Replaced the council skill. Removed `skills/council/` (itshussainsprojects
7-persona roleplay council — all personas written by one context, no
independent reasoning). Installed `skills/council-review/` from
ngmeyer/skills@701dfb8 via the official `npx skills` CLI (selective install,
update with `npx skills update`): DMAD council of 5 parallel advisors with
distinct reasoning methods, anonymous peer review, mandatory
devil's-advocate-vs-consensus pass, chairman synthesis; modes --quick /
--adaptive / --confidence / --measure-diversity / --jury. Vetted before
install (SkillSpector static clean + manual read). Rejected alternatives:
0xNyk council-of-high-intelligence, wan-huiyan agent-review-panel.
Updated the README skill listing and SETUP.md (verify step now checks
/council-review; added its skills-CLI registration line) accordingly.

## v3 — 2026-09-01

Installed 10 individually selected skills into `skills/` — a hand-picked
subset of two larger skill collections — via the official `npx skills` CLI
(skills.sh; selective per-skill installs, update with `npx skills update`),
after a usage audit + SkillSpector/manual security vetting (all clean,
verified byte-identical to vetted clones). From mattpocock/skills@6654f6b:
handoff (session-handoff docs), wayfinder (multi-session decision-ticket
planning), research (background primary-source research), domain-modeling
(CONTEXT.md glossary + ADR discipline), prototype (throwaway logic/UI
prototypes), grilling (wayfinder's interview dependency), and
setup-matt-pocock-skills (per-repo tracker/domain-doc scaffolding wayfinder
references). From cursor/plugins pstack@b9ddc83: technical-writing
(Diátaxis/Google-style/STE doc standard), blast-radius
(prove-the-safety-fact pre-merge breakage hunt), and unslop (AI-tell
catalog) — unslop installed only because technical-writing and blast-radius
chain it; a CLAUDE.md "unslop gate" rule blocks its aggressive
always-apply auto-trigger (a hard disable-model-invocation would break the
chained Skill calls). blast-radius references to pstack's how/why/arena are
left dangling deliberately (those skills were audit-rejected as overlaps).

Added a CLAUDE.md "Code review" rule declaring built-in `/code-review` the
default review path (cavecrew-reviewer for cheap quick passes). Skill
provenance lives here in the changelog, not in CLAUDE.md.

Pruned plugin cache 571MB → 18MB: removed orphaned ui-ux-pro-max-skill
cache, disabled taste-skill's leftover cache, 7 stale claude-mem versions
(kept active 13.21.2), and stale `settings.json.bak-wm`. Normalized model
setting capitalization to "Fable" in settings.json.

Repaired v2-era drift in SETUP.md: removed the ui-ux-pro-max marketplace
and install lines (dropped in v2), added the security-guidance and
frontend-design installs from claude-plugins-official (added in v2), noted
taste-skill's globally-disabled state, and added section 6b describing the
skills-CLI channel (re-registering the tracked `skills/` dirs with
`npx skills` so updates work on a fresh machine).

## v2 — 2026-08-31

Added plugins security-guidance and frontend-design from the official
claude-plugins-official marketplace (ships with Claude Code, no
extraKnownMarketplaces entry needed). Uninstalled plugin ui-ux-pro-max and
removed its marketplace ui-ux-pro-max-skill. Kept taste-skill installed but
disabled it globally in settings.json (enabledPlugins false) — re-enable
per project via .claude/settings.local.json when building landing pages.
Replaced /cleanup command with /cleanup-session-codebase and
/cleanup-whole-codebase (adds verify-before-delete step).

## v1 — 2026-08-31

Baseline. Current state of the repo: settings.json (model fable, RTK + codegraph
hooks, statusline), 7 plugins (caveman, superpowers, claude-mem, impeccable,
ui-ux-pro-max, taste-skill, watermarks-remover), codegraph MCP server, custom
skills (context-audit, council), /cleanup command, versioning (CHANGELOG.md,
.dotfiles-version, /dotfiles-apply, /dotfiles-release). Fresh installs: follow
SETUP.md in full.
