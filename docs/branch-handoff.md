# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/docs-linux-build-overlay`
- Project owner: DaoMaiVM Linux build reproducibility
- Base: `origin/main` at `6c8a00f`
- Scope: document the required `linux` module overlay for the X11/UI-MCP build
  and record the verified Xvfb health/action/snapshot smoke.
- Required gates: scoped documentation diff and final main/remote status review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
