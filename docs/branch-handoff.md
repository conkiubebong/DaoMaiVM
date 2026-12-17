# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/linux-ui-mcp`
- Project owner: DaoMaiVM Linux Manager inspector integration
- Base: `origin/main` at `c68f595`
- Scope: consume DaoMaiUI's bounded debug action queue from the Linux native
  Manager shell; preserve typed VM lifecycle and loopback-only MCP behavior.
- Required gates: Linux release build with `--features ui-debug` against the
  DaoMaiUI source backend, no-display exit, DaoMaiUI debug-server action fixture,
  and a scoped diff review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
