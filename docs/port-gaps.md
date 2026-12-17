# DaoMaiVM DaoMaiUI port manifest

The source application is DaoMaiVM's native Windows Manager; there is no
separate framework UI to preserve. The view is an immediate-mode DaoMaiUI
port: each frame rebuilds the header, menu bar, tabs, navigator, cards, VM
detail, console/log panels and context menu from typed control-plane state.

| View/component | Mapping | Status | Runtime evidence | Remaining gap |
|---|---|---|---|---|
| Manager dashboard | rows, splitter, grid, cards, search, tabs | TESTED | authenticated `/snapshot`, MCP `ui_pick`/`ui_events`, launcher smoke, workspace-env smoke | raster screenshot API is not yet exposed by the local inspector; DaoMaiUI update should add bounded screenshot regions |
| VM tabs and context menu | DaoMaiUI tabs/menu primitives + per-VM `begin_context_menu` + typed semantic actions | TESTED | source gate covers right-click/context actions; MCP select/start/stop/pause/resume/reset/network/clone/forward replay and bounded `ui_pick`; native row binding corrected so the menu follows the VM selectable | visual screenshot comparison; DaoMaiUI inspector should expose secondary-click replay/coordinates explicitly |
| Android import | file dialogs + bounded sparse/AP workers | TESTED | real Samsung image/AP preflight, AP worker smoke, nearby-AP semantic action | real guest boot still needs matching device kernel/vendor compatibility |
| Console/log panels | active-panel state + bounded log ring + typed SSH/ADB request preparation | TESTED | `test_console_request.tg`, authenticated `ssh_console_vm` UI action, MCP guest-console execution boundary | interactive terminal input and successful guest-level SSH/ADB still require a running guest/client; screenshot and focus/keyboard replay |
| Production/debug profiles | compile-time `ui-debug` feature | TESTED | `run_ui_profiles_smoke.ps1`: production excludes inspector markers, debug retains them | production ordinary-input smoke on a clean desktop host |

DaoMaiUI's current local inspector exposes health, snapshot, bounded coordinate
pick, current-frame bounded events and authenticated semantic actions. It does
not yet expose a raster `screenshot` schema required for visual parity; that is
recorded as a framework-level follow-up rather than silently claimed.

## Skill baseline verification (2026-12-17)

- `test_native_accessibility.tg`, `test_web_bridge.tg`, `test_web_server.tg`,
  and `test_shared_view.tg` pass against the pinned DaoMaiUI v0.3.20 source
  checkout with the required public dependency paths.
- The installed DaoMai 0.2.7 CLI does not implement `daomai mcp --json` and
  exits with `unknown option`. The authenticated application MCP smoke remains
  the authoritative local adapter check; CLI discovery should be re-run after
  upgrading to the compiler baseline that provides that command.
