# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.9`
- Project owner: DaoMaiVM Android ADB lifecycle reliability release
- Base: `origin/main` at `f17176e`
- Scope: accept decorated/single-line adb device tables while retaining exact
  serial/state matching in the managed Android API 35 boot smoke.
- Required gates: managed Android boot smoke (`sys.boot_completed=1`), Tigr
  compatibility tests, staged-file review, then merge and tag.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
