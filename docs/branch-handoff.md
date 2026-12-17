# DaoMaiVM branch handoff

## Active wave

- Branch: `main`
- Last merged wave: Android AVD architecture preflight and live MCP lifecycle (`v0.1.17`)
- Current wave: complete Android partition bundles and host-backed ARM execution
- Base: `main` at `813819d`
- Delivered in this wave: explicit per-architecture AVD registration preflight,
  persisted read-only vendor partition support, 51/51 Tigr tests, UI production
  smoke, and live x86_64 MCP boot/reap with exact process cleanup.
- Remaining host gate: run the provisioned ARMv7/ARM64 AVDs on an ARM host or a
  verified cross-architecture backend before claiming live lifecycles; native
  macOS and Linux KVM remain host-dependent.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
