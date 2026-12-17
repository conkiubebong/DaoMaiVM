# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/fix-xvfb-crlf`
- Project owner: DaoMaiVM Linux native UI regression smoke
- Base: `origin/main` at `d25ab29`
- Scope: normalize the generated WSL smoke script to LF after Windows checkout.
- Required gates: clean compiler run of `run_linux_ui_xvfb_smoke.ps1` and final
  main/remote status review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
