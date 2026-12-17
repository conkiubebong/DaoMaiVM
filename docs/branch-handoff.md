# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.4`
- Project owner: DaoMaiVM source release after verified Linux Manager work
- Base: `origin/main` at `9b06d02`
- Scope: align the Tigr package manifest with the new DaoMaiVM `v0.1.4` tag.
- Required gates: full verification already passed on the base commit; rerun the
  Linux Xvfb/MCP smoke after the manifest change, then staged-file and
  main/remote review before tagging.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
