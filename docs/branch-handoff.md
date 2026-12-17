# DaoMaiVM branch handoff

## Active wave

- Branch: `codex/release-0.1.10`
- Project owner: DaoMaiVM Android AVD MCP lifecycle
- Base: `origin/main` at `5758535`
- Scope: route `machine=android-avd` through typed emulator argv/env, wait for
  `sys.boot_completed=1`, and stop/reap it through `WindowsMcpRuntime`.
- Required gates: AVD MCP integration smoke, `test_android_avd_plan.tg`, full
  Tigr compatibility tests, and staged-file/main review.

Before a scoped commit, run the affected Tigr/MCP gates, inspect the staged file
list, and keep this mapping with the handoff. At wave end, audit branch and
worktree state before deciding whether the changes are ready to merge.
