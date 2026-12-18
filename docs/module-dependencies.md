# Runtime module dependencies

The native ISO/IMG picker uses the DaoMaiUI file-dialog state machine plus the
Windows filesystem adapter:

```text
tigr_daomaiui -> tigr_fs -> tigr_win32
```

DaoMaiUI's optional PNG/icon renderer also imports the public `image` package.
DaoMaiVM now installs `tigr_image v0.3.0` from the catalog so that the UI's
rendering dependency is present in the workspace rather than accidentally
being satisfied by a developer-local checkout. The Windows UI release build
and MCP smoke were rerun after installation.

The public lock entries were also refreshed and verified for `tigr_daomaiui
v0.3.25`, `tigr_net v0.3.2`, `tigr_json v0.4.3`, `tigr_base64 v0.2.2`,
`tigr_sha256 v0.4.0`, `tigr_serial v0.2.2`, and `tigr_elf v0.2.1`. The lockfile contains one entry per package; the previous
duplicate `tigr_lz4` entry was removed.

The lock is pinned to `tigr_daomaiui v0.3.25`. This workspace additionally
pairs the v0.3.25 DaoMaiUI MCP/debug surface with a local product overlay on the
installed/source debug server and snapshot module, adding a
bounded authenticated `/pick?x=&y=` and `/events` endpoints used by `ui_pick`
and `ui_events`. The patch is
currently local to the workspace because it is product-specific. The source
files live under `tools/daomaiui-overlay/`; `tools/apply_daomaiui_overlay.ps1`
copies them into the installed module, makes a timestamped backup, and invokes
`tools/verify_daomaiui_overlay.ps1`. A clean install must
pass that gate before the `ui-debug` build is allowed to claim `ui_pick`
support.

## v0.3.22 archive audit

On 2026-12-18 the local `tigr_daomaiui-v0.3.22.zip` was rehashed and matched
the published entry exactly:

```text
18b3ddbc3cebad9108a21ea9e7925c8abd42680813b0c967a20ed31782818668
```

The ZIP's embedded `update.json` is stale (`latest=v0.3.21` and no `v0.3.22`
entry). This is recorded as metadata drift, not a hash failure. The project
lock is now v0.3.25 because it contains the published Cocoa
`daomaiui.platform.macos.UiWindow` adapter and retains the newer
`UiDebugServer.poll_frame` contract; compiling the v0.3.22 module produced
duplicate inspector definitions, conflicting Win32 timer externs and no
`poll_frame`. The standalone v0.3.22 native MCP still passed initialize and
tools/list, so the archive is usable as an independently verified historical
MCP artifact but is not a compatible DaoMaiVM UI lock candidate.

The DaoMaiVM-owned UI MCP companion is tracked at
`desktop/daomaivm_daomaiui_mcp.tg`; it keeps the semantic manager-action
extension (`pause/resume/reset`, network, data, clone and `ui_pick` actions)
reproducible. The dependency gate checks both the installed module patch and
the product companion; `/pick` remains a framework patch rather than an
application-only fake.

For the public Tigr `v0.2.31` compiler, the vendored DaoMaiUI Win32 adapter
uses `GetTickCount64` for its monotonic UI clock. The compiler runtime already
owns `QueryPerformanceCounter`/`QueryPerformanceFrequency` externs and rejects
the older duplicate declarations, while the millisecond clock preserves the
UI timing contract and keeps the production/debug builds compatible. The
change is isolated to `modules/tigr_daomaiui/daomaiui/platform/win32.tg` and
is covered by the PE build plus UI/MCP smoke gates.

The Linux portable build applies the tracked
`tools/apply_linux_tigr_net_compat.ps1` patch after installing `tigr_net
v0.3.2`. The public module declared `clock_gettime` with an integer pointer,
while Tigr `v0.2.31`'s Linux runtime owns the same libc symbol with a
`list[int]` buffer. The patch changes the two monotonic-clock helpers to that
buffer contract, preventing duplicate-extern rejection while preserving the
millisecond/microsecond results. The Linux MCP/portable gate also applies the
matching `tools/apply_linux_tigr_posix_compat.ps1` and
`tools/apply_linux_tigr_fs_compat.ps1` patches because those public modules
expose the same libc symbol with the legacy pointer shape. Each patch is
shape-checked and idempotent; the standalone Linux gate applies all three
before building so regression runs cannot diverge from the release workflow.
Release `v0.1.104` compiled and published the Linux ELF after this compatibility
gate.

The Android boot-bundle diagnostic is product-owned at
`control/android_boot_preflight.tg`. It is intentionally a small typed module,
not a replacement filesystem or image parser: it reports missing kernel,
ramdisk, vendor and DTB fields before a launch plan is attempted. MCP exposes
the same bounded result as `vm_boot_preflight`, so an AI client can explain why
an external `system.img` is importable but not yet bootable without receiving
arbitrary host-shell access.

The Web MCP bridge imports `tigr_net`, `sha1` from `tigr_sha256`, and `base64`
from `tigr_base64`. The lock pins these optional dependencies explicitly so a
fresh checkout can run the DaoMaiUI Web bridge fixtures after installation;
they are not pulled into the ordinary production desktop binary.

`tigr_fs`'s Windows adapter imports `win32.*`; installing only `tigr_fs` is not
enough for a native file browser. The lockfile now records `tigr_win32 v0.2.1`,
and `tests/run_fs_windows_smoke.ps1` verifies directory/file existence through
the installed adapter.

Linux workspace and raw-storage paths use the sibling `tigrfs_linux` adapter;
`tests/run_workspace_linux_smoke.ps1` and `tests/run_storage_linux_smoke.ps1`
compile and execute those paths inside WSL.

The Linux MCP companion uses the catalog modules `tigr_process`, `tigr_posix`
and `tigr_fs`. Its protocol is intentionally bounded and does not introduce a
private replacement for the catalog JSON module; the dynamic JSON path is
currently rejected by the Linux SSA compiler in this long-lived process shape.

Android control now uses the catalog `tigr_adb v0.2.1` codec together with
`tigr_winsock v0.3.0` in a separate Windows-only worker. `tigr_winsock` and
`tigr_net` both declare WinSock FFI symbols, so they are intentionally not
linked into the main MCP companion. The companion starts the bounded worker
with typed argv only; the worker restricts ADB to loopback port 5037, caps
serial/command/frame/output sizes, and closes the socket on every path. The
fake/invalid-input worker smoke is runnable without an Android device; a live
ADB device smoke remains a host gate.

The optional lightweight data-overlay action uses the existing typed process
module to invoke a discovered image utility. It is deliberately not part of
the Tigr filesystem module: the current public filesystem API has no block
allocation or backing-chain abstraction. If that utility is absent, DaoMaiVM
keeps the verified full-copy implementation and does not label it COW.

Selected compressed firmware members use the public `tigr_lz4 v0.1.5` module
with a 128 MiB output bound. This is only an extraction step; Android boot
containers still require format-aware kernel/ramdisk inspection before they
can be used as a launch kernel.

The public `tigr_tar v0.1.0` package and its compression dependencies were
installed and audited for Samsung AP archives. Its file-backed Windows layer
declares `ReadFile`/`WriteFile`, which conflicts with `tigr_fs` in the desktop
binary, so DaoMaiVM keeps the package available for research/tests but uses a
small bounded 512-byte-header adapter for AP member extraction. This avoids
adding another Win32 FFI surface to the lightweight UI executable.
