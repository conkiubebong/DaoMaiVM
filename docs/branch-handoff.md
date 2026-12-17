# DaoMaiVM branch handoff

## Active wave

- Branch: `main`
- Last merged wave: DaoMaiVM DaoMaiUI v0.3.24 lock/release integration (`v0.1.14`)
- Current wave: Android architecture-aware AVD routing
- Base: `main` at `5ed7b70`
- Delivered in this wave: published DaoMaiUI v0.3.24 lock update, verified
  remote ZIP hash/metadata, and release-aware documentation.
- Remaining host gate: provision ARMv7/ARM64 AVDs before claiming those live
  architecture lifecycles.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
