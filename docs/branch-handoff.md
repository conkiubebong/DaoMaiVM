# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/linux-ui-runtime`
- Project owner: DaoMaiVM Linux DaoMaiUI lifecycle integration
- Base: `main` at `30f8a77`
- Scope: route Linux Manager Start/Stop through `LinuxMcpRuntime`, share the
  Linux socket surface with the UI/MCP build, and exercise lifecycle through
  the Xvfb UI inspector smoke.
- Required gates: Linux Xvfb UI smoke, Linux MCP/QMP smoke, Tigr tests, staged
  file review, then merge and release.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
