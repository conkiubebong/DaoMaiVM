# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.5`
- Project owner: DaoMaiVM release after macOS lifecycle hardening
- Base: `origin/main` at `d64a34f`
- Scope: align the Tigr package manifest with v0.1.5 after persisting a bounded
  post-install marker, avoid reinstalling an already installed macOS guest on
  every start, and releasing native handles on failures.
- Required gates: macOS native-source marker gate, locked Rust protocol smoke,
  macOS cross-compile gates, then staged-file and main/remote review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
