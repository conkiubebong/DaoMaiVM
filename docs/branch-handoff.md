# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.7`
- Project owner: DaoMaiVM Linux UI semantic network control release
- Base: `origin/main` at `c5b2468`
- Scope: release validated `network_vm` actions from the authenticated UI MCP
  inspector and verify the network mutation in the rendered snapshot.
- Required gates: Linux UI Xvfb smoke with MCP network assertion, Linux MCP
  compile, staged-file review, then merge and tag.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
