# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.8`
- Project owner: DaoMaiVM external Android system-image workflow release
- Base: `origin/main` at `3568202`
- Scope: release the bounded external AOSP `system.img` preflight and its
  shared-read-only/private-data launch-plan assertion.
- Required gates: external Android image smoke, Tigr compatibility tests,
  staged-file review, then merge and tag.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
