# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/daomaivm-web-deps`
- Project owner: DaoMaiVM Web/MCP dependency lock and verification ledger
- Base: `origin/main` at `b9c2d35`
- Scope: pin the optional Web/MCP dependency set and refresh the module ledger;
  no runtime behavior change.
- Required gates: the four DaoMaiUI module fixtures, `run_full_verification.ps1
  -SkipLive` with the released compiler, and a scoped diff review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
