# DaoMaiVM branch handoff

## Active wave

- Branch: `main`
- Last merged wave: DaoMaiVM macOS DaoMaiUI Manager integration (`v0.1.12`)
- Base: `main` at `5d84ef9`
- Delivered: Cocoa DaoMaiUI source adapter, `desktop/app_macos.tg` Manager
  shell, bounded Darwin lifecycle bridge integration, and source/contract gates.
- Remaining host gate: build/link the Cocoa shim and run IPSW/window lifecycle
  on a real macOS x64 or Apple Silicon host before claiming native runtime.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
