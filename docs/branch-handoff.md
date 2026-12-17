# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/macos-lifecycle-restart-safety`
- Project owner: DaoMaiVM native macOS restore lifecycle
- Base: `origin/main` at `71d2810`
- Scope: persist a bounded post-install marker, avoid reinstalling an already
  installed macOS guest on every start, and release native handles on failures.
- Required gates: macOS native-source marker gate, locked Rust protocol smoke,
  macOS cross-compile gates, then staged-file and main/remote review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
