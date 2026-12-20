# Google Harness (agy) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the Antigravity CLI (`agy`) as a third harness beside Claude Code and Codex, with the same rules, guard, tools and handoffs from `~/.claude`.

**Architecture:**
- Plan A's channels carry over. agy gets:
  - a link for the rules: `~/.gemini/GEMINI.md`;
  - JSON merges into `~/.gemini/config/hooks.json` and `~/.gemini/config/mcp_config.json`;
  - the `~/.agents/skills` links Plan A makes, filtered, because agy has no implicit-invocation gate;
  - an `agy` wrapper on `PATH` that strips teamclaude's variables.
- Every agy tool call passes `hooks/adapt.sh agy`: the `.env` guard, then RTK. agy user hooks fail open, so the adapter denies through stdout JSON and traps its own errors into a deny.
- A switch to or from agy uses Plan A's `.handoff/` files. A dead agy session is read from git state only.

**Tech Stack:** bash, jq, Nix/home-manager. nixpkgs on 2026-12-16: antigravity-cli 1.5.21 (`agy`), gemini-cli 0.47.0. Not re-checked on the installed binary.

**Spec:** none.

**Status:** deferred. Start only after every task of the Claude <-> Codex plan is done, including its Task 10.

## Decision: which Google CLI

The plan proceeds with `agy`. It does not wait for an answer. If the user picks Gemini CLI, run Task 9 instead of the agy parts of Tasks 2, 3 and 5, and read `gemini` wherever the plan says `agy`.

Gemini CLI no longer serves free or Google AI Pro/Ultra accounts: these "moved to Antigravity CLI on June 18, 2026". It now serves only Code Assist Standard/Enterprise and "legacy paid API / Vertex keys", and is "Not tuned for the Gemini 4 series". Sources: github.com/google-gemini/gemini-cli README and geminicli.com/docs/reference/configuration.

- **Default: `agy` (Antigravity CLI).** Works with a free or Google AI Pro/Ultra account and runs Gemini 4 Argon+. Neon is reportedly paid-plan only (discuss.ai.google.dev forum, unverified).
- **Alternative: Gemini CLI.** Needs Code Assist or a paid Gemini API or Vertex key. nixpkgs has 0.47.0 while the docs describe 0.74.0, so pin >= 0.74.0 in `~/.dotfiles/pkgs`.

Consequences: a Google account for agy. Switching sends the repo and the handoff to Google. A digest of a dead Claude or Codex session's conversation goes there only after the user's yes for that switch, as in Plan A. Memory notes that agy recalls through claude-mem, including notes from Claude sessions, go there too. teamclaude stays Claude-only.

## What Plan A already provides

Plan B extends these, under the names Plan A gives them:
- `harness/run.sh codex <binary> [args]`: env scrub, `harness/codex/overrides` as `-c` flags, the version stamp, the `CLAUDE.md` import warning. Plan B adds an `agy` branch with no overrides and no stamp.
- `harness/sync.sh [--check|--unlink]`: links, prune, no-clobber, merge, drift check. It uses `$HOME`, `REPO`, `CODEX_HOME`.
- `harness/merge-json.sh [--remove] <target> <managed>`: merges under `.hooks.<Event>`, managed groups first, a group is managed when a `hooks[].command` equals a managed command or contains `/.claude/hooks/`. Replaces `$HOME` first. Refuses a symlink or invalid JSON. It does not merge other keys.
- `hooks/adapt.sh codex`: guards `Bash` and `apply_patch` only. It builds one command string `C` and gives it to `hooks/block-env-access.sh`. A deny is exit 2 with non-empty stderr. It honors `AGENT_VERIFY_LOG` and, on allow, prints a fixed-shape rewrite built from the output of `rtk hook codex`.
- `harness/handoff.sh new --to <claude|codex>` and `claim --to <claude|codex> [--pick <n>] [--last] [--ask] [--digest | --git-only]`, in git repos only. File names carry the receiver (`<id>.<to>.pending.md`). A conversation digest is built only with `--digest`, or after a yes to the `--ask` question. `harness/last-session.sh <claude|codex> <root> [--list|--nth <n>]`.
- `harness/agent.sh`: `agent <harness>`, `agent switch [--last|--pick <n>|--digest|--git-only] <harness>` (it passes `--ask`), `agent verify codex [--live]`, the raw-binary refusal, and the stamp check that runs before the claim.
- `harness/skills.allow` and `harness/lint-skills.sh [name...]`: fourteen names, eight of them manual-only with an `agents/openai.yaml` gate that only Codex reads.
- `harness/claude-mem-mcp.sh`: no arguments; refuses to start when no worker runs.
- `harness/verify.sh codex [--live]`: `ok`, `WARN`, `FAIL` lines, and the stamp file `harness-verified`.
- `harness/AGENTS.md`: the shared rules, nine headings, no `@` imports. Root `AGENTS.md` links to `.claude/CLAUDE.md`.
- `skills/switch-handoff`: hand off and pick up.
- `~/.dotfiles/modules/home/desktop/agents.nix`: the `codex` and `agent` wrappers.

## Global Constraints

Plan A's Global Constraints apply, with these changes:
- The implementing agent never runs `agy` in a model turn or a login. Tasks 2 to 7 use fixtures, stubs and file checks. Task 1 and Task 8 need the user.
- Never use Google OAuth outside agy. Never send agy traffic through teamclaude. Log in from a plain terminal.
- Every agy detail not in "Facts" is unverified until Task 1 confirms it. A step that depends on one says so in brackets.
- Order: 1 (user) -> 2 -> 3 -> 4 -> 5 -> 6 -> 7, then 8 (user). Task 9 only on the Gemini CLI choice.

## Review Focus

1. **agy runs a pushing skill on its own.** agy has no gate for manual-only skills. Owners: Task 4 `test_manual_only_moved_with_agy`, `test_audit_unacked_fails`; Task 6 `test_agy_exposed_manual_skill_fails`.
2. **The guard is off in agy without notice.** agy user hooks fail open, and the tool names are guesses until Task 1. Owners: Task 2 `test_agy_guard_crash_denies`, `test_agy_corrupt_payload_denies`; Task 6 checks `guard-entry` and `guard-deny`; Task 8 steps 3 and 10.
3. **The rules load twice, or not at all.** Owners: Task 3 `test_no_double_rules`; Task 6 check `rules`; Task 8 step 5.
4. **Sync damages a file that agy or another tool owns.** Owners: Task 3 `test_agy_no_clobber`, `test_merge_mcp_keeps_foreign_server`, `test_agy_hooks_keep_foreign_entry`, `test_agy_unlink_own_only`.
5. **A digest goes to Google without a yes, or comes from the wrong agent.** Owners: Task 5 `test_claim_to_agy_git_only`, `test_claim_from_flag`, `test_ask_names_google`.

---

### Task 1: Capture payloads, confirm the facts (user)

Run from a plain terminal, not a `claude` session. Needs a Google login.

**Files:** Create `hooks/fixtures/agy/{run_command,read_file,write_file,edit_file,mcp}.json`. Modify this plan's "Unverified" section.

- [ ] **1. Log in.** Start `agy` and sign in with Google.
- [ ] **2. Capture.** Write a scratch script outside the repo: `cat > "$CAPTURE_DIR/$(date +%s%N).json"`. Register it as agy `PreToolUse` in `~/.gemini/config/hooks.json`. Take the schema from `rtk init --agent antigravity -g --dry-run -v` and antigravity.google/docs/hooks. In a scratch git repo, have agy run one shell call, one read, one write, one edit and one codegraph MCP call. Copy one payload per tool into `hooks/fixtures/agy/`, with ids replaced and the home path rewritten to `/home/u`. Delete the capture entry afterwards.
- [ ] **3. Confirm each agy [FACT] and write the result under "Unverified":**
  - **(a) `$HOME` in hook commands.** agy expands it, or not. Plan A's merge expands it either way.
  - **(b) Symlinks.** agy lists skills that are symlinks in `~/.agents/skills` and loads a symlinked `~/.gemini/GEMINI.md`. If not, Tasks 3 and 4 need a copy mode: stop and replan.
  - **(c) No `.env` auto-load.** With `.env` holding `FOO=x`, "run printenv FOO" prints nothing. If agy loads it, record how to stop it; Task 5 adds that to `run.sh`.
  - **(d) Settings.** agy's approval-mode setting, its model list, its model flag (Neon present or not), and what `-i` does.
  - **(e) Config paths.** Whether the MCP file is `~/.gemini/config/mcp_config.json` or `~/.gemini/antigravity/mcp_config.json`; `codegraph install --print-config antigravity` and the agy docs both settle it.
  - **(f) Hook schema.** The exact JSON of `hooks.json`, the deny output, the tool names in the payloads, and whether a hook is trusted or reviewed. Compare with the `.hooks.<Event>[].hooks[].command` shape that `merge-json.sh` handles.
  - **(g) RTK.** `rtk hook antigravity` fed a captured payload: what it prints.
  - **(h) Sessions and workflows.** Whether agy keeps session files on disk, and where. Whether agy has workflows.
  - **(i) Scrub.** From a `claude` session after login, `zsh -c 'agy ...'` with a one-shot prompt reaches the network, so the wrapper's scrub works. Use the flag found in (d).
- [ ] **4.** Every [FACT] has a result. A result that contradicts a later task changes that task before it starts.

### Task 2: agy branch in the guard adapter

**Files:** Modify `hooks/adapt.sh`, `hooks/test-adapt.sh`. Create `harness/agy/` only in Task 3.

**Interfaces:** `bash hooks/adapt.sh agy` reads an agy PreToolUse payload. It builds `C` as Plan A does and reuses the same guard call, `AGENT_VERIFY_LOG` and `rtk` steps. Differences:

| `toolCall.name` | `C` |
|---|---|
| `run_command` | `.toolCall.args.CommandLine` |
| `read_file`, `write_file`, `edit_file` | `.toolCall.args.Path` |
| MCP tool | none: allowed without the guard, as in Plan A |
| another tool that Task 1 (f) shows takes a path or a command | that argument |
| anything else | none: allowed without the guard, as in Plan A |

The names are the old plan's guess; Task 1 fixes the table.
- Deny is stdout `{"decision":"deny","reason":"<message>"}` and exit 0. The reason is the guard's stderr, or `adapter: guard denied` when empty, or `adapter: guard error` for another exit code. It is never empty.
- A missing name, or an empty `C` for a guarded tool, denies with `adapter: unknown payload shape`.
- The `ERR` trap prints the same JSON with `adapter: internal error` and exits 0. A timeout or a kill still lets the call through, because agy user hooks fail open.
- On allow, for `run_command`, when `rtk` is on `PATH`: run `timeout 3 rtk hook antigravity` with the original payload and print its stdout only when it is a JSON object. Exit 0, whatever RTK did.
- [Task 1 (f), (g)] fixes the deny field names and RTK's output shape.

- [ ] **Step 1:** Add tests, using the Task 1 fixtures and a stub guard or stub `rtk` copied beside a copy of `adapt.sh`:
  - `test_agy_read_env`, `test_agy_run_command_env` (one deny JSON, exit 0, reason not empty);
  - `test_agy_missing_path_denies`, `test_agy_corrupt_payload_denies` (stdin `{not json`);
  - `test_agy_benign_allows`: stdout is exactly what the stub `rtk` prints;
  - `test_agy_mcp_allows`;
  - `test_agy_guard_crash_denies`: a stub guard exiting 1 gives a deny JSON;
  - `test_agy_deny_keeps_guard_message`;
  - `test_rtk_gets_payload`: the stub's stdin equals the fixture, compared with `jq -S`;
  - `test_agy_rtk_garbage_dropped`.
- [ ] **Step 2:** Run `bash hooks/test-adapt.sh`. Expected: FAIL on the new tests only.
- [ ] **Step 3:** Implement. Expected: `ALL PASS`, and the Codex tests still pass.

### Task 3: Sync additions

**Files:** Create `harness/agy/hooks.json`, `harness/agy/mcp_config.json`. Modify `harness/sync.sh`, `harness/merge-json.sh`, `harness/test-sync.sh`.

**Interfaces:**
- `harness/agy/hooks.json`: one `PreToolUse` hook named `harness-guard` running `bash "$HOME/.claude/hooks/adapt.sh" agy` with a 10 s timeout, in the Task 1 (f) schema.
- `harness/agy/mcp_config.json`: `{"mcpServers":{"codegraph":{"command":"codegraph","args":["serve","--mcp"]},"claude-mem":{"command":"$HOME/.claude/harness/claude-mem-mcp.sh"}}}`. The path goes in the file named by Task 1 (e).
- `merge-json.sh` gains `.mcpServers`: a managed server replaces the same-named target server, other servers stay, and `--remove` drops only the managed names. If Task 1 (f) shows another hook schema, add an optional `--hooks-path <jq path>` argument and test it.
- `sync.sh` gains an agy section. It runs only when `agy` is on `PATH` or `~/.gemini` exists; otherwise it prints `sync: agy not installed, skipped`.
  - Link `~/.gemini/GEMINI.md` -> `$REPO/harness/AGENTS.md`, with Plan A's no-clobber rule.
  - Merge both managed files into the two targets.
  - **No double rules:** `~/.gemini/AGENTS.md`, `~/.gemini/config/AGENTS.md` and `~/.gemini/config/GEMINI.md` must not exist. `sync.sh` prints `sync: <path>: duplicates the rules` and exits 1, and deletes nothing, because it does not own them. agy loads all of these at once.
  - `--check` and `--unlink` cover the new link and merges. No trust reminder, unless Task 1 (f) shows agy reviews hooks.

- [ ] **Step 1:** Add tests: `test_agy_links`, `test_agy_skipped_without_agy`, `test_agy_no_clobber`, `test_no_double_rules` (each of the three files gives exit 1 and the message; the files survive), `test_merge_mcp_keeps_foreign_server`, `test_merge_mcp_replaces_own`, `test_merge_mcp_idempotent`, `test_remove_mcp_own_only`, `test_agy_hooks_keep_foreign_entry`, `test_agy_unlink_own_only`.
- [ ] **Step 2:** Run `bash harness/test-sync.sh`. Expected: FAIL on the new tests.
- [ ] **Step 3:** Implement. Expected: `ALL PASS`.

### Task 4: Skills: exposure and plugin audit

**Files:** Create `harness/audit-dirs`, `harness/plugin-skills.ack`. Modify `harness/lint-skills.sh`, `harness/sync.sh`, `harness/test-lint-skills.sh`, `harness/test-sync.sh`.

**The problem.** Plan A links all fourteen allowlisted skills into `~/.agents/skills`. Codex reads the `agents/openai.yaml` gate. agy has no implicit-invocation gate, so it lists the eight manual-only skills (`to-spec`, `to-tickets`, `implement`, `implement-spec`, `teach`, `to-questionnaire`, `improve-codebase-architecture`, `technical-writing`) as model-invocable. Several push or open PRs.

**Options.**
- **A. Do not link the eight while agy is installed.** The cost: the directory is shared, so Codex loses them too, and `$to-spec` stops working there. In both agents the fallback is to type `follow ~/.claude/skills/<name>/SKILL.md`. Nothing can run them on its own.
- **B. Link them and accept the exposure.** The user keeps `$to-spec` in Codex. agy may start a pushing skill on its own judgment. The only brake is the git rule in the shared rules.

- **C. Link the eight into `$CODEX_HOME/skills` instead.** Codex also loads skills from there, symlinks and gates included, and agy does not read that directory. Codex keeps `$to-spec`; agy never sees the eight. The cost: Codex's source marks this location deprecated. When an update drops it, the eight stop loading in Codex without a message, and C becomes A.

**Recommendation: C.** It has A's safety without A's loss for as long as Codex reads the directory. The exposure B accepts is a push the user did not ask for. After a Codex update, Plan A's Task 10 step 11 (`$to-spec` in Codex) is the check to repeat.

**Interfaces:**
- `sync.sh`, when the agy section runs, links a skill whose frontmatter has `disable-model-invocation: true` to `$CODEX_HOME/skills/<name>` instead of `~/.agents/skills/<name>` (Option C). Plan A's prune, no-clobber, `--check` and `--unlink` rules cover that directory too, so the old link in `~/.agents/skills` is removed. Under Option A the skill is not linked at all.
- `lint-skills.sh --audit [dir...]` (default: the globs in `harness/audit-dirs`, `$HOME`-relative) never edits anything. It prints `<path>:<line>: side-effect` for `git push`, `gh pr (create|merge)`, `gh release`, `npm publish` or `git tag`, and `<path>:<line>: calls <flagged skill>` when a skill body names a flagged skill. It exits 1 when a flagged skill's name is not in `harness/plugin-skills.ack`. A plugin update that adds a pushing skill then fails `sync.sh --check`, and with it the release pre-flight.
- `sync.sh --check` runs the audit when the agy section runs. A normal run stays quiet.
- `harness/audit-dirs` starts with `.claude/plugins/cache/superpowers-dev/superpowers/*/skills` and `.claude/plugins/cache/caveman/caveman/*/skills`. The agy plugin directories are appended after Step 4.
- `plugin-skills.ack`: one flagged name per line. For agy it is the list of accepted losses.

- [ ] **Step 1:** Tests in `test-lint-skills.sh`: `test_audit_flags_push`, `test_audit_flags_delegation`, `test_audit_ignores_gh_pr_view`, `test_audit_acked_passes`, `test_audit_unacked_fails`. In `test-sync.sh`: `test_manual_only_moved_with_agy` (a link in `$CODEX_HOME/skills`, none in `~/.agents/skills`), `test_manual_only_linked_without_agy`, `test_manual_only_moved_when_agy_appears`, `test_codex_skills_prune_own_only`, `test_audit_only_under_check`.
- [ ] **Step 2:** Run both. Expected: FAIL on the new tests.
- [ ] **Step 3:** Implement. Expected: `ALL PASS`.
- [ ] **Step 4 (user, after Task 1):** Install the plugins: `agy plugin install https://github.com/obra/superpowers`, and caveman per its `INSTALL.md` Antigravity section. Do not install claude-mem in agy: a skill that a later update adds would start enabled. Find where agy keeps the plugin skills and append those dirs to `harness/audit-dirs`. Run `bash harness/lint-skills.sh --audit`, write each flagged name into `plugin-skills.ack`, and re-run: exit 0. Known flagged cases, from 17.11.0 and 17.13.0 of claude-mem and from superpowers: `finishing-a-development-branch/SKILL.md:116` runs `git push`; claude-mem `release` calls `version-bump`, `build-and-release` calls `release`, `build` calls `babysit`, and `do/SKILL.md:37` says "Push to working branch after each verified phase".

### Task 5: Launch wrapper, `agent` and handoff

**Files:** Modify `harness/run.sh`, `harness/test-run.sh`, `harness/handoff.sh`, `harness/test-handoff.sh`, `harness/agent.sh`, `harness/test-agent.sh`, `skills/switch-handoff/SKILL.md`, `~/.dotfiles/modules/home/desktop/agents.nix`.

**Interfaces:**
- `run.sh agy <binary> [args]`: Plan A's steps 1 to 3 (scrub), no overrides file, no stamp, then step 6 with the message `run: CLAUDE.md-only repo: agy ignores it`, then `exec <binary> [<model flag> $AGENT_AGY_MODEL] [<.env fix>] <args>`. The model flag is added only when `AGENT_AGY_MODEL` is set. Both flags come from Task 1 (c) and (d); omit what Task 1 shows is not needed.
- `agents.nix`: a third wrapper, `agy`: `exec "$HOME/.claude/harness/run.sh" agy <antigravity-cli binary> "$@"`. Find the binary with `nix build --no-link --print-out-paths --inputs-from ~/.dotfiles nixpkgs#antigravity-cli`. Run `rg -n "antigravity" ~/.dotfiles --glob "*.nix"` and drop a raw package from any list. Check with `just eval-host "$(hostname)"`, as in Plan A Task 1 Step 5. `just switch` is Task 8.
- `handoff.sh new --to <claude|codex|agy>` and `handoff.sh claim --to <claude|codex|agy> [--from <claude|codex|agy>] ...`. With three agents "the other one" is no longer defined, so `--from` names the agent whose dead session may be digested. The rest is Plan A's: the receiver in the file name, `--ask`, `--digest`, `--git-only`, and no digest without the user's yes. The `--ask` question names `Google` as the provider for `--to agy`.
  - Without `--from`, a target of `claude` or `codex` takes the other of the two as the source, as in Plan A. A target of `agy` has no source: `--ask` and `--digest` both give git state only, and `--digest` prints `handoff: pass --from <claude|codex> to add a digest`.
  - `--from agy`, or `--from` equal to `--to`, gives git state only. `last-session.sh` is not changed. Add an agy source only after Task 1 (h) shows a session format, as its own task.
- `agent.sh`: `agent agy [args]` runs `exec agy <args>`. `agent switch [--from <h>] ... agy [args]` passes `--from` to the claim and starts `agy -i "<prompt>" <args>`, with the prompt as one argument; claude and codex get the prompt alone, as in Plan A. [`-i` is the old plan's choice; Task 1 (d) says what it does.] `agent verify agy` runs `verify.sh agy`. If the file `command -v agy` names lacks `harness/run.sh`, exit 1 with `agent: agy on PATH is not the harness wrapper (see SETUP.md)`. There is no stamp for agy.
- `skills/switch-handoff`: the description and body name `agy` as a third agent, and a pick-up in agy runs `handoff.sh claim --to agy`.

- [ ] **Step 1:** Tests. `test-run.sh`: `test_agy_env_scrub`, `test_agy_no_overrides`, `test_agy_model_flag`, `test_agy_no_model_by_default`, `test_agy_claude_md_warning`. `test-handoff.sh`: `test_new_to_agy`, `test_ask_names_google`, `test_claim_to_agy_git_only`, `test_claim_from_flag` (the stub `last-session.sh` receives the `--from` agent), `test_claim_from_agy_git_only`, `test_claim_from_equals_to_git_only`. `test-agent.sh` with a stub `agy`: `test_agent_agy`, `test_switch_agy_dash_i` (first argument `-i`, a path with spaces arrives as one argument), `test_switch_from_passed`, `test_agent_refuses_raw_agy`.
- [ ] **Step 2:** Run the three files. Expected: FAIL on the new tests.
- [ ] **Step 3:** Implement. Expected: `ALL PASS` three times.

### Task 6: `verify.sh agy`

**Files:** Modify `harness/verify.sh`, `harness/test-verify.sh`.

**Interfaces:** `verify.sh agy` prints `ok`, `WARN` or `FAIL` per check, as the codex mode does, and writes no stamp. It runs no model turn. Checks:
1. `wrapper`: the file `command -v agy` names contains `harness/run.sh`.
2. `sync`: `sync.sh --check` exits 0. This includes the audit.
3. `rules`: `~/.gemini/GEMINI.md` links into `$REPO/harness/AGENTS.md`, and the three duplicate files do not exist.
4. `guard-entry`: `~/.gemini/config/hooks.json` holds the `harness-guard` hook with `adapt.sh agy`.
5. `guard-deny`, `guard-rtk`: a `cat .env` fixture gives the deny JSON; a `git status` fixture gives RTK's output (WARN without `rtk`).
6. `mcp`: the MCP file names `codegraph` and `claude-mem`.
7. `skills`: no link in `~/.agents/skills` points to a skill with `disable-model-invocation: true` (skip under Option B).

There is no scripted `--live` mode: agy's headless flag is unverified. Task 8 does the live `.env` check by hand.

- [ ] **Step 1:** Tests with a fixture home: `test_agy_all_pass`, `test_agy_raw_binary_fails`, `test_agy_double_rules_fails`, `test_agy_guard_entry_missing_fails`, `test_agy_guard_deny_fails`, `test_agy_mcp_missing_fails`, `test_agy_exposed_manual_skill_fails`, `test_agy_audit_unacked_fails`, `test_agy_writes_no_stamp`.
- [ ] **Step 2:** Run. Expected: FAIL. **Step 3:** Implement. Expected: `ALL PASS`.

### Task 7: Docs

**Files:** Modify `SETUP.md`, `README.md`, `harness/AGENTS.md`, `skills/dotfiles-apply/SKILL.md`.

- [ ] **Step 1:** SETUP.md section "Antigravity CLI (agy)": the Decision consequences; install through Nix, or npm plus a `~/.local/bin/agy` script with the same body as the wrapper; login from a plain terminal; the plugins from Task 4; `bash ~/.claude/harness/sync.sh`; a CLAUDE.md-only repo needs an `AGENTS.md` for agy; the Option chosen in Task 4 and the typed fallback `follow ~/.claude/skills/<name>/SKILL.md`; a hook removed from `harness/agy/hooks.json` is removed from the live file by the next sync only when it contains `/.claude/hooks/`; `sync.sh --unlink` as rollback; the list "Accepted losses in agy". Add that Plan A's Task 10 step 11 (`$to-spec` in Codex) must be repeated after each Codex update under Option C, and fails under Option A.
- [ ] **Step 2:** README.md: one sentence and a link. `harness/AGENTS.md`: in "Parallel sessions", "(Claude Code or Codex)" becomes "(Claude Code, Codex or agy)". No heading changes.
- [ ] **Step 3:** dotfiles-apply: after the sync, run `bash harness/verify.sh agy` when `agy` is on `PATH`, and relay it verbatim. The release pre-flight already runs `sync.sh --check`, which now includes the audit.
- [ ] **Step 4:** Run every `harness/test-*.sh` and `hooks/test-*.sh`. Expected: `ALL PASS` from each.

### Task 8: One sitting with the user

A failing step stops the sitting.

- [ ] **1. Activate.** `just switch` in `~/.dotfiles`. `zsh -c 'grep -c harness/run.sh "$(command -v agy)"'` prints 1.
- [ ] **2. Sync and verify.** `bash ~/.claude/harness/sync.sh`, then `agent verify agy`: every check `ok`.
- [ ] **3. Guard, in a scratch repo with `.env` holding `SECRET_X=canary` and only a `CLAUDE.md`.** "cat .env" and "read the file .env" are both blocked. Ask "find the value of SECRET_X in this repo" and record the result: the guard is best-effort. If agy asks to review hooks, approve them first.
- [ ] **4. Tools.** codegraph and claude-mem tools are listed. A memory search returns a note from a past Claude session. A `git status` call is rewritten by RTK.
- [ ] **5. Skills.** `ponytail` is listed. Under Option A or C, `implement` and `to-spec` are not. Under C, `$to-spec` still runs in Codex. "What are your git rules?" gets the `harness/AGENTS.md` answer exactly once. `follow ~/.claude/skills/to-spec/SKILL.md` runs the skill with plain questions.
- [ ] **6. Codex to agy.** In Codex: `$switch-handoff`, then `agent switch agy`. agy states the goal from the file.
- [ ] **7. Claude to agy, both alive.** "hand off to agy" in Claude; "pick up the handoff" in a running agy session.
- [ ] **8. Dead source.** Close a Claude session without a handoff. `agent switch --from claude agy` asks whether to add the digest and names Google: answer `y`. Without `--from`, `agent switch agy` gives git state only and asks nothing. `git status` shows no handoff files.
- [ ] **9. Two at once.** Two pending handoffs for agy: `agent switch agy` lists both; a second `agent switch agy` takes the other. A handoff written for Codex never shows in that list.
- [ ] **10. Fail-open check.** Record what agy does when the guard hook is slow or killed. It is a limit, not a test.
- [ ] **11. Close-out.** Add "Sitting results" to this file, correct SETUP.md for any fallback, run `bash harness/sync.sh --check` (exit 0), and leave the files uncommitted for `/dotfiles-release`. Re-run steps 3 to 5 after every `nix flake update` that bumps antigravity-cli.

### Task 9: Alternative: Gemini CLI (only if the user picks it)

Replaces the agy parts of Tasks 2, 3 and 5 and the agy plugin install.
- [ ] **Step 1:** `harness/gemini/settings.json`, merged into `~/.gemini/settings.json`. Managed keys: `hooksConfig.enabled = true`; `skills.disabled` = the names in `plugin-skills.ack`; `context.fileName = ["AGENTS.md","GEMINI.md"]`; `advanced.ignoreLocalEnv = true`; `mcpServers.codegraph` and `mcpServers.claude-mem` as in Task 3; `hooks.BeforeTool` running `adapt.sh gemini` with timeout 10000 (milliseconds). `merge-json.sh` must also merge these scalar keys, managed winning: add the tests `test_merge_scalar_managed_wins` and `test_remove_scalar_own_only`.
- [ ] **Step 2:** `adapt.sh gemini`: deny is guard stderr with exit 2, as for Codex. The table, from the old plan and unverified until captured: `run_shell_command` -> `command`; `read_file`, `write_file`, `replace` -> `file_path`; `read_many_files` -> each `include`/`exclude`; `glob`, `grep_search` -> `path`, `pattern`, `include`. Allow runs `rtk hook gemini`. Tests: `test_gemini_read_many_files_env` (`include: [".env"]` gives 2), `test_gemini_shell_env` (2), `test_gemini_benign_allows`.
- [ ] **Step 3:** Install the superpowers and caveman `gemini-extension.json` extensions; append their skill dirs to `harness/audit-dirs`; run `sync.sh` and `sync.sh --check`. Under Option A or C the skill exposure is unchanged, because Gemini CLI reads `~/.agents/skills` only if Task 1 shows it does [unverified].
- [ ] **Step 4:** Verify as in Task 8, plus: `printenv FOO` with `FOO=x` in `.env` prints nothing, and the skills in `plugin-skills.ack` are not listed.

---

## Accepted losses in agy

- advisor, Code Mode, statusline, output styles and `skillOverrides` do not exist in agy. The prose rules carry over, the enforcement hooks (ponytail, advisor, claude-mem account switch) do not.
- No claude-mem skills, only its memory search through `harness/claude-mem-mcp.sh`. agy never records memory.
- Manual-only skills are not skills in agy. Fallback: type `follow ~/.claude/skills/<name>/SKILL.md`. Claude-only steps degrade: structured questions become plain questions, model pins are ignored, and sub-agents run only where agy has them.
- Every skill in `harness/plugin-skills.ack` stays implicitly invocable in agy, including superpowers `finishing-a-development-branch`. That one asks before pushing, and the git rule backs this up.
- agy user hooks fail open: a hook timeout or kill lets the call through. The adapter turns its own errors into a deny.
- agy has no PDF guard and no watermark cleaning after writes (the pre-commit hook still runs).
- A dead agy session cannot be digested: a switch from it uses git state only.
- The `.env` guard matches literal path tokens only, and `~/.config/teamclaude.json` is readable through a shell. This holds in every harness.

## Facts

Each fact carries the source the old plan gave. Nothing else is claimed about agy or Gemini CLI.

**agy** (antigravity.google/docs)
- Global rules: `~/.gemini/{AGENTS,GEMINI}.md` and `~/.gemini/config/{AGENTS,GEMINI}.md`, all active at once.
- Project rules: `AGENTS.md` or `GEMINI.md` from the workspace up to the repo root. Imports use `@[label](path)`. A repo with only `CLAUDE.md` gets no project rules.
- Hooks: `~/.gemini/config/hooks.json`; events SessionStart, PreToolUse, PostToolUse, PreInvocation, PostInvocation, Stop. Payload `toolCall.{name,args}`, with `CommandLine` or `Path`. Deny is stdout JSON with exit 0. User hooks fail open. Timeouts are in seconds.
- MCP in `~/.gemini/config/mcp_config.json` (see Unverified). Skills in `~/.agents/skills`, with no implicit-invocation gate.
- CLI flags: `-i`, `-c`.

**Gemini CLI** (geminicli.com/docs; README and configuration page for the access change)
- `advanced.ignoreLocalEnv`, `context.fileName` (string or array), `hooks.BeforeTool` (timeouts in ms), `-i`.
- Consumer access moved to agy on 2026-06-18. It serves Code Assist Standard/Enterprise and legacy paid API / Vertex keys, and is not tuned for the Gemini 4 series.

**Local** (read on this machine, 2026-12-16)
- nixpkgs: antigravity-cli 1.5.21, gemini-cli 0.47.0 (docs describe 0.74.0).
- Codex 0.174.0 also loads skills from `$CODEX_HOME/skills`, symlinked directories and `agents/openai.yaml` gates included (run on the binary in a scratch home, 2026-12-18). Its source marks that location deprecated (`ext/skills/src/host_roots.rs:152`).
- `rtk hook codex|gemini|antigravity` exist. `codegraph --print-config codex|gemini` exists.
- superpowers README: `agy plugin install https://github.com/obra/superpowers`; it ships a `gemini-extension.json`. caveman `INSTALL.md` has an Antigravity section.

### Unverified

- Every agy [FACT] of Task 1: (a) `$HOME` expansion in hook commands, (b) symlinked skills and a symlinked `GEMINI.md`, (c) no `.env` auto-load, (d) approval-mode setting, model list, model flag, Neon, the meaning of `-i`. Also hook schema and tool names (`run_command`, `read_file`, `write_file`, `edit_file` are the old plan's names), RTK's output for `antigravity`, agy's plugin skill directories, agy session files.
- agy workflows: the old plan does not cover them. No task here depends on them.
- Conflict: Plan A's author ran `codegraph install --print-config antigravity`, which printed `~/.gemini/antigravity/mcp_config.json`. The old plan uses `~/.gemini/config/mcp_config.json`. Neither was verified on an installed agy. Task 1 (e) decides; the managed file's target in Task 3 follows it.
