Instructions for an agent setting up Claude Code from this repo.
Run steps in order; verify each. Do not edit tracked files unless the user asks.

**Routing comes from the shell, not `settings.json`:** on NixOS hosts managed by `~/.dotfiles`, the login environment exports `ANTHROPIC_BASE_URL=http://localhost:3456` (teamclaude), and that repo also ships the fish functions; on other machines step 3b adds the export. The fish function `claude` unsets the base URL and runs Claude Code with experimental Code Mode through `HTTPS_PROXY` to teamclaude's MITM (`127.0.0.1:3456`), trusting its CA via `NODE_EXTRA_CA_CERTS`; it refuses to start while teamclaude is down, and if that CA is missing it warns and falls back to teamclaude's base URL without Code Mode. `claude-plain` is stock Claude Code: no teamclaude, no Code Mode (it still loads `settings.json`, including the 250K `autoCompactWindow`, and clears its `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` opt-in with `--settings`; NixOS hosts need `~/.dotfiles` at `68d3b11` or later for that). `settings.json` must not set `ANTHROPIC_BASE_URL`: its `env` overrides the launch environment, which would disable Code Mode in `claude`. Until teamclaude runs (step 3b), use `claude-plain`, or `env -u ANTHROPIC_BASE_URL claude` where the export exists but the fish functions don't (`env` runs the binary, not a fish function). **Upgrading an older checkout:** releases up to v30 set `ANTHROPIC_BASE_URL` in `settings.json`. After pulling a newer one, NixOS hosts get the export from `~/.dotfiles` (switch, then log in again); on other machines add `export ANTHROPIC_BASE_URL=http://localhost:3456` to the shell profile, or `claude` silently skips teamclaude. Releases v31–v33 shipped billion-context and v33 added `claude-cm`; both are gone, `claude` now includes Code Mode: switch, then relaunch open sessions.

## 1. Prerequisites

- `git`, `bash`, `curl`.
- Claude Code itself: `claude --version`. If missing, install per https://docs.claude.com/en/docs/claude-code.

## 2. Clone

```
git clone <repo-url> ~/.claude
```

If `~/.claude` already exists:

```
mv ~/.claude ~/.claude.bak.$(date +%s)
git clone <repo-url> ~/.claude
```

Then copy back from the backup anything the user wants to keep (`.credentials.json`, `projects/`, `history.jsonl`, etc.).

## 3. Tools

| Tool | Purpose | Install | Verify |
|---|---|---|---|
| jq | statusline, `.env` block hook, ponytail hooks | `sudo dnf install jq` (Debian: `apt install jq`) | `jq --version` |
| rtk | PreToolUse hook, permissions | no distro package — install from https://github.com/rtk-ai/rtk releases (or its install script) into PATH | `rtk --version` |
| codegraph | UserPromptSubmit hook, MCP server | project's own installer (see its repo/docs); installs a `~/.local/bin/codegraph` symlink; update later with `codegraph upgrade` | `codegraph --version` |
| Nerd Font | optional; statusline cache-glyph (flame U+F0238) renders as tofu without one | install any Nerd Font and set it as the terminal font | — |

Ensure `~/.local/bin` is on PATH.

## 3b. teamclaude (mandatory)

[teamclaude](https://github.com/KarpelesLab/teamclaude) pools the Team/Enterprise seats and rotates on quota. Once the shell exports `ANTHROPIC_BASE_URL=http://localhost:3456`, `claude` cannot connect until this proxy runs — do this step before the first `claude` start (or bypass it as described in the note at the top). Non-NixOS machines: after this step, export `ANTHROPIC_BASE_URL=http://localhost:3456` in the shell profile yourself. Never export `HTTPS_PROXY` globally: only the `claude` wrapper sets it, per launch, because it routes all HTTPS through teamclaude's MITM. teamclaude stores and refreshes the seat tokens itself in `~/.config/teamclaude.json` (untracked, never copy it into this repo).

**NixOS hosts managed by `~/.dotfiles`:** skip the `npm install -g` and `teamclaude service install` below. The global npm prefix is read-only in the Nix store there, so both fail. `~/.dotfiles` ships teamclaude instead: `pkgs/teamclaude/package.nix` pins the version, and its wrapper sets `TEAMCLAUDE_DISABLE_AUTOUPDATE=1`. `modules/home/common/teamclaude.nix` adds a `systemd.user.services.teamclaude` unit on every host, desktops, servers and Pis. Run `just switch <host>` in `~/.dotfiles`, then continue with `teamclaude login` and the `autoUpdate` step below. To bump the version, edit `version` and `hash` in `pkgs/teamclaude/package.nix` together with the pin here, then switch again.

Needs Node.js 20+. Install the pinned version (prefix `sudo` if `npm config get prefix` is a system path like `/usr/local`):

```
npm install -g @karpeleslab/teamclaude@1.1.21
```

Add every seat (browser OAuth, run once per seat):

```
teamclaude login
```

Disable self-update so a compromised npm release is never installed automatically — do this before starting the service:

```
f=~/.config/teamclaude.json; t=$(mktemp) && jq '.autoUpdate = false' "$f" > "$t" && mv "$t" "$f"
```

Run it as a per-user service (systemd `--user` unit on Linux, LaunchAgent on macOS):

```
teamclaude service install
```

Verify: `teamclaude accounts` lists every seat, `teamclaude status` shows the proxy up, `jq .autoUpdate ~/.config/teamclaude.json` prints `false`. NixOS hosts: `curl -sk --noproxy '' --proxy http://127.0.0.1:3456 https://www.example.org/ -o /dev/null && grep -q 'END CERTIFICATE' ~/.config/teamclaude-ca.pem` succeeds (the MITM CA `claude` needs for Code Mode).

Updating later is manual: bump the pinned version here, then `npm install -g @karpeleslab/teamclaude@<version>` and `systemctl --user restart teamclaude`.

## 4. Log in

Run `claude` and log in (`/login`) — `.credentials.json` is not tracked. On a reinstall it can be copied back from the backup made in step 2.

## 5. MCP server

```
claude mcp add codegraph --scope user -- codegraph serve --mcp
```

Verify: `claude mcp list` shows `codegraph`.

## 6. Plugins

`settings.json` already lists marketplaces (`extraKnownMarketplaces`) and plugins (`enabledPlugins`). Start `claude` once, exit, then `claude plugin list`. For anything missing, run:

```
claude plugin marketplace add JuliusBrussee/caveman
claude plugin marketplace add obra/superpowers
claude plugin marketplace add thedotmack/claude-mem
claude plugin marketplace add pbakaus/impeccable
claude plugin marketplace add guillaumemeyer/watermarks-remover
```

```
claude plugin install caveman@caveman
claude plugin install superpowers@superpowers-dev
claude plugin install claude-mem@thedotmack
claude plugin install impeccable@impeccable
claude plugin install watermarks-remover@watermarks-remover
claude plugin install security-guidance@claude-plugins-official
claude plugin install rust-analyzer-lsp@claude-plugins-official
claude plugin install skill-creator@claude-plugins-official
```

(`claude-plugins-official` ships with Claude Code — no `marketplace add` needed.)

Verify: `claude plugin list` shows all 8: 6 enabled, `impeccable` and `skill-creator` disabled (`enabledPlugins: false` in `settings.json`).

Note: watermarks-remover patches `settings.json` on install (adds `env.WATERMARKS_HOOK_MODE`, writes a `settings.json.bak-wm` backup). The key is already tracked, so there should be no diff. If `git -C ~/.claude status --short` shows `settings.json` modified afterwards, inspect the diff; discard with `git -C ~/.claude checkout -- settings.json` unless the change is wanted. `settings.json.bak-wm` is gitignored and can be deleted.

## 6b. Skills installed via the skills CLI (skills.sh)

The `skills/` directory is tracked in this repo, so the clone already contains every skill — nothing to install. To register them with the skills CLI so `npx skills update` can pull upstream updates on this machine, optionally re-run the original installs (they overwrite with identical content):

```
npx -y skills@latest add mattpocock/skills --skill handoff --skill wayfinder --skill research --skill domain-modeling --skill prototype --skill grilling --skill setup-matt-pocock-skills --agent claude-code --global --yes
npx -y skills@latest add cursor/plugins --skill technical-writing --skill blast-radius --skill unslop --agent claude-code --global --yes
npx -y skills@latest add ngmeyer/skills --skill council-review --agent claude-code --global --yes
```

After an update run, review the diff before committing — skills are re-vetted on refresh (see CHANGELOG v3).

`skills/to-spec/`, `to-tickets/`, `implement/`, `implement-spec/`, `spec-review/`, `improve-codebase-architecture/`, `teach/`, `to-questionnaire/`, `wizard/`, `codebase-design/` and `triage/` are pinned copies of mattpocock/skills@d653911 with local edits (see the provenance comment in each SKILL.md), not CLI installs. Do not add them with `npx skills`: that would overwrite the edits (see CHANGELOG v32).

`skills/ponytail/` is a pinned copy of DietrichGebert/ponytail@96608e0 (core skill only), not a CLI install. Do not re-install it with `npx skills` or the ponytail plugin marketplace: the plugin brings hooks this setup deliberately skips (see CHANGELOG v27).

skill-scout's search calls `npx skills find <term>` (same CLI, already covered above) and, when `FINDSKILLS_API_KEY` is set (free key via `npx findskills auth` or findskills.org/developers), the findskills.org API.

## 6c. Repo-scoped skills

`REPO-SKILLS.md` lists skills that are vetted but never installed globally (currently `video-shotcraft`, `brag`, `obsidian-notes-creator`, and for `krane-solutions-business-orchestration` `hormozi-offer`, `pricing-strategy`, `business-model`, `objection-destroyer`, `marketing-council` (manual-only), for `KraneticFitness` the 11-skill `replica-skill` pack, `convert-documents-to-markdown` (anydoc, vendored with local edits in `vendor/`, needs the `anydoc` CLI from the NixOS dotfiles), `pdf-to-obsidian-notes` (self-authored in `vendor/`, `Requires` the anydoc and obsidian-notes-creator entries), for both `KraneticFitness` and `krane-solutions-business-orchestration` `condom` (manual-only), `playwright-cli`, `security-audit` and `create-formal-verification-skill`). It also holds `plugin`-type entries for skills that `settings.json` `skillOverrides` turns off globally (`engineering-skills`, `codebase-cleanup`, `office-documents`, `pocock-extras`) and for the globally disabled impeccable plugin (`frontend-design`). Nothing to do on a fresh machine. In a project that wants one, run `/repo-skills`. It installs a pinned copy into that project's `.claude/skills/` only, or for a `plugin` entry writes its `skillOverrides` `"on"` or `enabledPlugins` fragment into that project's `.claude/settings.local.json`.

## 6d. Codex (optional)

This repo also drives OpenAI Codex. `harness/` and `hooks/adapt.sh` link the rules, skills, hooks and MCP servers into `~/.codex` and `~/.agents`, so Codex works from the same source as Claude Code.

**What you get:**

| Want | Do |
|---|---|
| start Codex or Claude | `codex` / `claude`, or `agent codex` / `agent claude` |
| pass the task to the other agent | say "hand off to codex" (or `/switch-handoff`, `$switch-handoff`), then "pick up the handoff" in the other session |
| start the other agent on the task | `agent switch codex` / `agent switch claude` |
| the source session is dead | the same `agent switch`. It asks before it adds a digest of the last conversation; `--digest` and `--git-only` answer in advance |
| `agent switch codex` refuses (verify failed) | fix what verify names, or start `codex` directly and say "pick up the handoff" |
| reuse the last handoff | `agent switch --last codex` |
| check the setup | `agent verify codex`, and `--live` after a Codex update that touched hooks |

**Install.** On NixOS hosts managed by `~/.dotfiles`, `modules/home/desktop/agents.nix` installs two wrappers, `codex` and `agent`; run `just switch` there. On other systems, install Codex with npm and add the same two wrappers as scripts in `~/.local/bin`. They must be scripts, not shell functions: zsh and `agent.sh` would bypass a fish or bash function. Print the real binary path once with `echo "$(npm prefix -g)/bin/codex"` and paste that absolute path in place of `CODEX_BIN` below:

```
npm install -g @openai/codex
```

`~/.local/bin/codex`:

```
#!/usr/bin/env bash
exec "$HOME/.claude/harness/run.sh" codex CODEX_BIN "$@"
```

`~/.local/bin/agent`:

```
#!/usr/bin/env bash
exec "$HOME/.claude/harness/agent.sh" "$@"
```

Make both executable with `chmod +x`, and keep `~/.local/bin` first on `PATH`. The `codex` wrapper must live in a different directory than the real binary, and come first on `PATH`; otherwise it would exec itself. Then run `bash ~/.claude/harness/sync.sh`.

Only the `codex` on `PATH` gets the overrides and the environment scrub. On NixOS hosts managed by `~/.dotfiles`, the same module installs the ChatGPT desktop app (it holds the Codex view) with that wrapper as its agent binary, so the app gets the overrides too; start it with `chatgpt`. The app reads the overrides when it starts: restart it after a change to `harness/codex/overrides`. Elsewhere, a Codex desktop app or IDE extension starts the raw binary: it still gets the rules, skills and hooks, but no `CLAUDE.md` fallback and no MCP servers.

**First sitting.** Each step names what proves it. A step that fails stops the sitting; the fallback is in brackets.

1. **Activate.** `just switch` in `~/.dotfiles`. Proof: `grep -c harness/run.sh "$(command -v codex)"` prints 1, in fish and in `zsh -c`. If the `CLAUDE.md` change that points Claude at `harness/AGENTS.md` was deferred: make it now, start a new Claude session, and check that `/memory` lists `harness/AGENTS.md` [if it does not: restore `CLAUDE.md` from git. Claude then keeps its full file and Codex reads `harness/AGENTS.md`].
2. **Log in.** `codex login` in a plain terminal, not inside a `claude` session. Pick the model inside Codex.
3. **Trust.** Start `codex` directly; `agent codex` refuses until the hooks are trusted. In the "Hooks need review" dialog, or in `/hooks`, trust the hooks. Trust the project when asked.
4. **Plugins.** Note `sha256sum ~/.claude/harness/AGENTS.md`. Install superpowers through `/plugins` in Codex, and caveman with `npx -y github:JuliusBrussee/caveman -- --only codex`. The hash must be unchanged afterwards: an installer that appends to `~/.codex/AGENTS.md` would write through the link into the repo [if it changed: move the added text out]. Then `bash ~/.claude/harness/sync.sh`, restart `codex`, and trust the hooks the plugins added. `agent verify codex` warns with the install command when either plugin is missing.
5. **Verify.** `agent verify codex`: every check `ok` [if `FAIL guard-trust` stays although `/hooks` shows the guard as trusted: Codex writes the trust record in another form than the tests expect. Look at the `hooks.state` entries in `~/.codex/config.toml` and fix the pattern of check 11 and its tests]. Then `agent verify codex --live`: `ok live` [if it says `inconclusive` although a `wc -c` on a `.env` file asked for in the TUI is blocked: neither signal reaches the script, and the block in the TUI is the live proof].
6. **Claude to Codex, both alive.** In Claude, mid-task: "hand off to codex". In a running Codex session in the same repo: "pick up the handoff". Codex states the goal from the file and continues. `git status` shows no handoff file.
7. **Codex to Claude.** In Codex: `$switch-handoff`, then `agent switch claude` in a new terminal.
8. **Dead source.** Close a Claude session mid-task without a handoff. `agent switch codex` asks whether to add the digest and names OpenAI: answer `y`. Codex states the goal from the digest and waits for confirmation. Read the `.digest.md` once: it must hold conversation text only [if it reports no session, the slug rule is wrong for this path]. Repeat with the answer `n`: the file holds the git state only. With several recent sessions it lists them first: pick by number.
9. **Two at once.** Two pending handoffs for Codex in one repo: `agent switch codex` lists both goals; pick one. A second `agent switch codex` takes the other without asking. A handoff written for Claude never shows in that list.
10. **Parallel review.** With Claude still working in a repo, hand a review of its diff to Codex. Codex reviews, changes nothing it was not asked to, and hands the result back.
11. **Manual-only skill.** In Codex, `$to-spec` runs the skill, and `/skills` shows `ponytail` [if `$to-spec` is not found: type `follow ~/.claude/skills/to-spec/SKILL.md`].
12. **Tools.** In Codex: a memory search returns a note from a past Claude session; `/mcp` lists codegraph and claude-mem; a `git status` call shows as `rtk git status`.

**Optional lines for `~/.codex/config.toml`** (your choice): `sandbox_mode = "workspace-write"`, and under `[sandbox_workspace_write]`: `network_access = true` and `writable_roots = ["~/.local/share/rtk"]`. The last one lets RTK record its savings from inside the sandbox.

**A repo whose `CLAUDE.md` uses `@` imports:** Codex does not expand them. Move the body to `AGENTS.md` and make `CLAUDE.md` the single line `@AGENTS.md`.

**Removing a managed hook:** an entry removed from `harness/codex/hooks.json` later is removed from the live file by the next sync, because it still contains `/.claude/hooks/`. An entry without that marker must be deleted by hand.

**Rollback:** `bash ~/.claude/harness/sync.sh --unlink`. It also removes a `codegraph prompt-hook` entry.

### What differs in Codex

Claude-only, with what replaces it:

- advisor, statusline, output styles: nothing.
- Code Mode: `harness/codex/overrides` switches it on (`features.code_mode=true`); Codex 0.174.0 marks it under development. The guard was seen blocking a shell call and an `apply_patch` made through the exec tool on 2026-12-20; `agent verify codex --live` re-checks it after a Codex update.
- Memory: `harness/codex/overrides` switches on Codex's own memory (`features.memories=true`). Codex summarises finished chats in the background on the Codex quota and adds the result to new sessions. The store is `~/.codex/memories*`, per machine and apart from claude-mem: Claude does not see it, and Codex sessions are still not recorded in claude-mem.
- the hooks that enforce ponytail, inject the advisor and ponytail into sub-agents, log the advisor (`log-advisor.sh`), switch the claude-mem account and patch its quota (`patch-claude-mem-quota.sh`): the prose rules carry over, the enforcement does not.
- the PDF guard: the `pdf2md` skill is linked, nothing blocks a direct read.
- watermark cleaning after writes: the pre-commit hook still runs.
- the Read/Grep denies for `node_modules`, `dist`, `.nuxt`, `.output`, `.data`, `.cache`: nothing.
- claude.ai connectors (Linear, Docs): nothing.
- claude-mem: search, and recording through four hooks (`hooks/claude-mem-codex.sh` on SessionStart, UserPromptSubmit, PostToolUse and Stop). The hooks send the session to the local claude-mem worker and do nothing when it is not running; Claude Code starts it. `CLAUDE_MEM_PROVIDER_BY_SOURCE` in `~/.claude-mem/settings.json` is `{"codex":"codex"}`, so the worker summarises Codex sessions through the Codex login and not through Claude. Set that key once per machine: `jq '.CLAUDE_MEM_PROVIDER_BY_SOURCE = "{\"codex\":\"codex\"}"'` into a temp file, then move it over the settings file. Without the key, Codex sessions are summarised by Claude on the Claude account.
- ponytail for sub-agents: `hooks/inject-ponytail-agent.sh` runs on SubagentStart and prints the ponytail line for sub-agents that may write code (not for `explorer`, `Plan`, investigators and reviewers). After a sync that adds it, trust the new hook in Codex.
- model tiers for sub-agents: Codex picks; an optional `[agents]` default in `config.toml` is your choice.

Limits in Codex:

- A hook runs only after the user trusted it. Codex asks at startup in the TUI. `codex exec` skips an untrusted hook without a message. `verify.sh` fails on a missing or switched-off trust record; a changed declaration shows only in the TUI dialog and in `--live`.
- The guard checks shell commands and `apply_patch` only. MCP tools and the other Codex tools are not checked, and `write_stdin` and hosted tools fire no PreToolUse hook at all. Hooks are "a guardrail, not a complete enforcement boundary".
- Codex runs each hook through `$SHELL -lc`, so a login shell starts per tool call (about 50 ms with fish here). Text that the shell's startup files print would break the RTK rewrite, not the guard. `verify.sh` check 9 runs the hook the same way.
- Handoffs need a git repo. Elsewhere, paste the handoff text into the other session.
- The workspace sandbox mounts `.git`, `.agents` and `.codex` read-only, and `~/.local/share/rtk` with the rest of the home, so RTK works but records no savings unless that path is a writable root.
- `-c` overrides beat a repo's own `.codex/config.toml` for the same key. That concerns `project_doc_fallback_filenames` and the two MCP servers only.
- If another tool that reads `~/.agents/skills` is installed (agy), it sees the eight manual-only skills without a gate. The Google plan handles that.

Limits in both agents: the `.env` guard matches literal path tokens only, and `~/.config/teamclaude.json` is readable through a shell.

### Not covered

- **The Google harness (agy, Gemini CLI):** `docs/superpowers/plans/2026-12-18-google-harness.md`.
- **Codex sessions in the Agents side panel.** The panel reads `claude agents --json`.
- **A notice when Claude's quota runs out** that offers `agent switch codex`.
- **A Codex account pool through teamclaude.** There are 0 Codex accounts today.
- **Headless cross-review** (`codex exec` called from a Claude session). The handoff covers review with both sessions open.

## 7. Verify

```
jq --version && rtk --version && codegraph --version
bash ~/.claude/hooks/test-block-env-access.sh   # prints ALL PASS
bash ~/.claude/hooks/test-patch-claude-mem-quota.sh   # prints ALL PASS
bash ~/.claude/hooks/test-require-ponytail.sh   # prints ALL PASS
bash ~/.claude/hooks/test-inject-ponytail-agent.sh   # prints ALL PASS
bash ~/.claude/hooks/test-claude-mem-account-switch.sh   # prints ALL PASS
bash ~/.claude/hooks/test-inject-advisor.sh   # prints ALL PASS
bash ~/.claude/hooks/test-log-advisor.sh   # prints ALL PASS
bash ~/.claude/hooks/test-block-pdf-read.sh   # prints ALL PASS
teamclaude status
claude mcp list
claude plugin list
```

Then start `claude` in any directory and confirm:

- statusline renders
- `/advisor` prints `Advisor: Opus 5.5` (needs `CLAUDE_CODE_ENABLE_EXPERIMENTAL_ADVISOR_TOOL=1` from `settings.json`)
- `/council-review`, `/repo-skills`, `/handoff`, `/dotfiles-release`, `/pdf2md`, `/to-spec`, `/spec-review` appear in the slash-command list, and `/cleanup-session-codebase`, `/context-audit`, `/wayfinder`, `/wizard`, `/codebase-design`, `/triage` do not (turned off by `skillOverrides`)
- `git -C ~/.claude status --short` is empty
- `autoMode` (auto-mode environment context) is not tracked; `permissions.defaultMode: auto` in `settings.json` is, so auto mode is on by default — run auto-mode setup on this machine if prompted

## 8. Record the installed dotfiles version

This repo tracks changes in `CHANGELOG.md` (integer versions, newest first). Now that setup is complete, mark this machine as current with the latest version:

```
grep -m1 -oP '## v\K[0-9]+' ~/.claude/CHANGELOG.md > ~/.claude/.dotfiles-version
```

`.dotfiles-version` is local and gitignored — it is not part of the repo.

**This is a one-time step.** For later updates, do not re-run this file: run `/dotfiles-apply`, which pulls `~/.claude`, reads `CHANGELOG.md` and brings the machine up to date with whatever changed since the version recorded here.
