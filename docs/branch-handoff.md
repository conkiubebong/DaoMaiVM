# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/linux-xvfb-self-contained`
- Project owner: DaoMaiVM Linux native UI regression smoke
- Base: `origin/main` at `895eb69`
- Scope: compile the DaoMaiUI Linux X11 shim inside the Xvfb smoke so the UI/MCP
  test is self-contained and does not depend on a prebuilt shared library.
- Required gates: C11 `-Wall -Wextra -Werror` shim build, clean compiler run of
  `run_linux_ui_xvfb_smoke.ps1`, and final main/remote status review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
