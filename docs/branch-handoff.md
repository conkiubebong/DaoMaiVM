# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/daomaivm-mcp-ledger`
- Project owner: DaoMaiVM documentation and verification ledger
- Base: `origin/main` at `bd6195b`
- Scope: refresh DaoMaiUI/Tigr MCP evidence and remove stale release/compiler
  claims; no runtime behavior change.
- Required gates: `run_daomaiui_mcp_smoke.ps1`, `daomai mcp --json`, and a
  scoped diff review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
