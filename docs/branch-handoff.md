# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/daomaivm-runtime-gates`
- Project owner: DaoMaiVM runtime/test gates
- Scope: compiler ownership-gate reliability, explicit skip policy, and the
  following console/MCP integration wave only.
- Excluded: Tigr compiler/module source changes, generated binaries, unrelated
  UI/backend research, and other agents' worktrees.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the scoped changes are ready to merge.

- DaoMaiUI inspector wave: branch codex/daomaiui-inspector; scope is native inspector framebuffer/screenshot bridge and module fixtures only; no commit yet.
