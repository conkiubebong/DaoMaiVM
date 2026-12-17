# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/linux-vm-context-menu`
- Project owner: DaoMaiVM Linux Manager interaction parity
- Base: `origin/main` at `daf4c77`
- Scope: add a real DaoMaiUI right-click context menu to Linux VM tabs and verify
  it through the Xvfb UI/MCP smoke.
- Required gates: clean compiler run of `run_linux_ui_xvfb_smoke.ps1` including
  the context-menu snapshot assertion, then staged-file and main/remote review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
