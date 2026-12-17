# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.6`
- Project owner: DaoMaiVM Linux Manager network selection release
- Base: `origin/main` at `e84e8af`
- Scope: release the Linux Manager `tigr_net.interfaces()` integration with
  NAT/none/LAN selection for new VMs and stopped-VM context-menu changes.
- Required gates: Linux UI Xvfb smoke with context-menu network assertion,
  Linux MCP compile, staged-file review, then merge and tag.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
