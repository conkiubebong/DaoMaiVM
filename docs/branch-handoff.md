# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/macos-ui-manager`
- Project owner: DaoMaiVM macOS DaoMaiUI Manager integration
- Base: `main` at `c3770c5`
- Scope: add the Cocoa DaoMaiUI window source and connect a macOS Manager shell
  to the bounded Darwin lifecycle bridge, with explicit Apple-host gates.
- Required gates: macOS UI source check, Tigr graph/target compile when SDK is
  available, existing macOS helper gates, staged-file review, then merge.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
