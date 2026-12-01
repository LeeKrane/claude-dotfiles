# Weekly update audit (CI)

Audit only. It lists what has a newer version and shows upstream release notes and commit titles. It never installs, commits, pushes or opens PRs, and it does no security scanning: you judge value and safety before installing.

## Files

- `.github/workflows/update-audit.yml`: Monday 06:00 UTC and manual dispatch. Runs `audit/audit.mjs`, uploads `report.md` (30 days), appends it to the job summary, and creates or updates one open issue labelled `update-audit`. Permissions: `contents: read`, `issues: write`. Actions pinned by SHA.
- `audit/inventory.json`: what to check. Kinds: `tag` (plugin, latest release tag vs baseline), `path` (commits touching a path since a pin, for skills and unreleased-version plugins), `nix-npm` / `nix-gh` (version read from `pkgs/*/package.nix` on nixos-dotfiles `main`, latest from npm or GitHub, plus open PRs there), `claude-code` (nix manifest vs `latest`/`stable`).
- `audit/baseline.json`: last-audited plugin versions and skill pins. The workflow cannot see `installed_plugins.json`, so this file is the "current" side for plugins and skills.
- `audit/audit.mjs`: resolves every component, runs `hooks/test-*.sh`, checks that claude-mem's quota-patch anchor exists in a newer bundle, writes the report, whose table lists only components with updates or unverifiable lookups. A failed lookup becomes an "unverifiable" row, never a missing one.
- `audit/snapshot.sh`: run locally after you update plugins; refreshes the plugin entries in `baseline.json`. Skill pins in `baseline.json` are edited by hand.

## Rules it follows

- Nix-managed tools (teamclaude, codegraph, caveman-cli, skillspector, claude-code) are read from nixos-dotfiles on GitHub `main`. A bump that is only in your local clone shows as an update until pushed.
- Plugins compare release tags, not `main`. Unreleased commits are not reported as updates.
- Skill pins compare by commit history on the skill's path, so same-version-string changes show up.
- Release notes and commit text are upstream-controlled: they go in code fences, truncated, and never into shell commands.

## Limits

- Hosted connectors (Linear, Claude Docs) and local-origin skills are listed as not checkable.
- Machine state (what is installed, whether Nix has rebuilt) is invisible; "current" means baseline or nixos-dotfiles `main`.
- The impact notes in `inventory.json` are static reminders of what to check, not findings.
