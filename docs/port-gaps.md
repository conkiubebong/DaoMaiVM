# DaoMaiVM DaoMaiUI port manifest

The source application is DaoMaiVM's native Windows Manager; there is no
separate framework UI to preserve. The view is an immediate-mode DaoMaiUI
port: each frame rebuilds the header, menu bar, tabs, navigator, cards, VM
detail, console/log panels and context menu from typed control-plane state.

| View/component | Mapping | Status | Runtime evidence | Remaining gap |
|---|---|---|---|---|
| Manager dashboard | rows, splitter, grid, cards, search, tabs | TESTED | authenticated `/snapshot`, bounded `/screenshot`, MCP `ui.screenshot`, `ui_pick`/`ui_events`, launcher smoke, workspace-env smoke | pixel comparison against a second reference application is still outside this project scope |
| VM tabs and context menu | DaoMaiUI tabs/menu primitives + per-VM `begin_context_menu` + typed semantic actions | TESTED | authenticated MCP `ui_input` now replays bounded secondary-click and click events; smoke opens the VM context menu and activates “Use NAT localhost networking”; tabs, lifecycle, clone and forward actions remain semantic | visual screenshot comparison; arbitrary host-level input injection remains intentionally unsupported |
| Android import | file dialogs + bounded sparse/AP workers | TESTED | real Samsung image/AP preflight, AP worker smoke, nearby-AP semantic action | real guest boot still needs matching device kernel/vendor compatibility |
| Console/log panels | active-panel state + bounded log ring + typed SSH/ADB request preparation | TESTED | `test_console_request.tg`, authenticated `ssh_console_vm` UI action, MCP guest-console execution boundary | interactive terminal input and successful guest-level SSH/ADB still require a running guest/client; screenshot and focus/keyboard replay |
| Android guest readiness | MCP `vm_guest_readiness` phase report | TESTED | stopped Android reports `claim=none`; a running external Android profile reports `claim=control_only`, `framework=not_verified`, `adb=not_verified`, `boot_generation=0`; the MCP smoke checks the response | serial first-stage markers, ADB transport and `sys.boot_completed=1` evidence are not yet wired for external ARM64 images |
| Production/debug profiles | compile-time `ui-debug` feature | TESTED | `run_ui_profiles_smoke.ps1`: production excludes inspector markers, debug retains them | production ordinary-input smoke on a clean desktop host |

DaoMaiUI's current local inspector exposes health, snapshot, bounded PPM
screenshot, coordinate pick, current-frame bounded events and authenticated
semantic actions. DaoMaiVM's companion additionally converts typed MCP
`ui_input` requests into one-frame, coordinate-capped `UiInput` replay for
debug smoke/control; it does not inject host-global mouse or keyboard events.
The local project smoke verifies secondary-click context-menu opening and a
menu-item click through the authenticated MCP path. Pixel comparison against a
second reference application remains an explicit gap rather than being implied
by the smoke test.

## Skill baseline verification (2026-12-18)

- DaoMaiUI `v0.3.25` is now the verified reproducible metadata baseline. Its independently
  verified release ZIP has SHA-256
  `ce91c23bda7a34a51f932c69b0bfb7cea72cb33091d767627023a5ca39198615`;
  it contains the published Cocoa window adapter and native macOS shim. The
  separately audited v0.3.22 ZIP remains hash-valid but has stale embedded
  update metadata, as recorded in the dependency audit.
- DaoMai `0.2.32` reports `{"mcp":true,"transport":"stdio","feature":"mcp",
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
