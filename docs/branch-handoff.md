# DaoMaiVM branch handoff

## Active wave

- Branch: `main`
- Last merged wave: DaoMaiVM macOS DaoMaiUI Manager integration (`v0.1.12`)
- Current wave: Android architecture-aware AVD routing
- Base: `main` at `5d84ef9`
- Delivered in this wave: per-architecture AVD keys/ports, persistent-data
  default, explicit wipe opt-in, and live x86_64 MCP boot/reap verification.
- Remaining host gate: provision ARMv7/ARM64 AVDs before claiming those live
  architecture lifecycles.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
