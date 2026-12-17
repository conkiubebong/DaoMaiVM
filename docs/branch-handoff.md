# DaoMaiVM branch handoff

## Active wave

- Branch: `main`
- Last merged wave: Android AVD architecture preflight and live MCP lifecycle (`v0.1.17`)
- Current wave: host-backed ARM AVD provisioning and native platform gates
- Base: `main` at `813819d`
- Delivered in this wave: explicit per-architecture AVD registration preflight,
  51/51 Tigr tests, and live x86_64 MCP boot/reap with exact process cleanup.
- Remaining host gate: provision ARMv7/ARM64 AVDs before claiming those live
  architecture lifecycles; native macOS and Linux KVM remain host-dependent.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
