---
name: dotfiles-apply-remote
description: "Run /dotfiles-apply on other machines over SSH, for example /dotfiles-apply-remote taragarmr. Use only when explicitly invoked via /dotfiles-apply-remote."
argument-hint: "<host> [host…]"
disable-model-invocation: true
---

Bring `~/.claude` up to date on each host in `$ARGUMENTS`, driven from this session. The host needs no Claude login. Without a host, ask which one and stop.

For each host, first run `ssh -o BatchMode=yes <host> true`. If it fails, report the error and go on with the next host.

Then follow `~/.claude/skills/dotfiles-apply/SKILL.md` from step 0 to its final report, "Must not" list included, with these differences:

- Every command runs on the host, and every file it names is the host's copy. Send commands to a login shell through stdin, because the host's own login shell may be fish:

  ```bash
  ssh <host> bash -l -s <<'EOF'
  cat ~/.claude/.dotfiles-version
  EOF
  ```
- Only the pull in step 0 uses agent forwarding, because a desktop's own GitHub key is locked over SSH: `ssh -A <host> git -C .claude pull --ff-only`.
- Skip an action that a later pending version undoes. Still write each version to `.dotfiles-version` in order.
- Do not run anything that needs `sudo`, a login or a terminal UI (trusting Codex hooks, restarting Claude Code). List it as manual follow-up.
- Give one final report per host.
