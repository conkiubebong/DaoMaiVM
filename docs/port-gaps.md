# DaoMaiVM DaoMaiUI port manifest

The source application is DaoMaiVM's native Windows Manager; there is no
separate framework UI to preserve. The view is an immediate-mode DaoMaiUI
port: each frame rebuilds the header, menu bar, tabs, navigator, cards, VM
detail, console/log panels and context menu from typed control-plane state.

| View/component | Mapping | Status | Runtime evidence | Remaining gap |
|---|---|---|---|---|
| Manager dashboard | rows, splitter, grid, cards, search, tabs | TESTED | authenticated `/snapshot`, bounded `/screenshot`, MCP `ui.screenshot`, `ui_pick`/`ui_events`, launcher smoke, workspace-env smoke | pixel comparison against a second reference application is still outside this project scope |
| VM tabs and context menu | DaoMaiUI tabs/menu primitives + per-VM `begin_context_menu` + typed semantic actions | TESTED | source gate covers right-click/context actions; MCP select/start/stop/pause/resume/reset/network/clone/forward replay and bounded `ui_pick`; native row binding corrected so the menu follows the VM selectable | visual screenshot comparison; DaoMaiUI inspector should expose secondary-click replay/coordinates explicitly |
| Android import | file dialogs + bounded sparse/AP workers | TESTED | real Samsung image/AP preflight, AP worker smoke, nearby-AP semantic action | real guest boot still needs matching device kernel/vendor compatibility |
| Console/log panels | active-panel state + bounded log ring + typed SSH/ADB request preparation | TESTED | `test_console_request.tg`, authenticated `ssh_console_vm` UI action, MCP guest-console execution boundary | interactive terminal input and successful guest-level SSH/ADB still require a running guest/client; screenshot and focus/keyboard replay |
| Production/debug profiles | compile-time `ui-debug` feature | TESTED | `run_ui_profiles_smoke.ps1`: production excludes inspector markers, debug retains them | production ordinary-input smoke on a clean desktop host |

DaoMaiUI's current local inspector exposes health, snapshot, bounded PPM
screenshot, coordinate pick, current-frame bounded events and authenticated
semantic actions. The local project smoke verifies the same bounded screenshot
through both HTTP and the native MCP adapter. Pixel comparison against a second
reference application remains an explicit gap rather than being implied by the
smoke test.

## Skill baseline verification (2026-12-18)

- DaoMaiUI `v0.3.22` remains the verified reproducible metadata baseline. Its independently
  verified release ZIP has SHA-256
  `18b3ddbc3cebad9108a21ea9e7925c8abd42680813b0c967a20ed31782818668`;
  the embedded archive metadata is stale at `v0.3.21`, so the project pins the
  external verified entry and records the mismatch rather than trusting the
  embedded file.
- DaoMai `0.2.31` reports `{"mcp":true,"transport":"stdio","feature":"mcp",
  "implies":["ui-debug"],"ui_inspector":true,"server":"daomaiui.debug.mcp"}`.
- `tests/run_daomaiui_mcp_smoke.ps1` passes with the released compiler and
  verifies health, manager snapshot, bounded HTTP/native-MCP PPM screenshot,
  pick, events, tab selection, lifecycle actions, network/port actions and
  SSH console preparation.
- DaoMaiUI main additionally contains the merged Linux X11 window/render/key
  adapter and bounded debug action queue. DaoMaiVM's Linux shell compiles
  against that source tree with and without `ui-debug`, exits cleanly when
  `DISPLAY` is absent, and passes an Xvfb health/action/snapshot smoke when the
  `linux` tigr_net overlay is selected; it is not yet claimed as a packaged
  v0.3.23 runtime.
- The standalone DaoMaiUI fixtures pass after installing the pinned optional
  dependency roots: `test_native_accessibility.tg`, `test_web_bridge.tg`,
  `test_web_server.tg`, and `test_shared_view.tg`. This verifies the module
  contracts; it does not claim full Web parity for the native desktop manager.
