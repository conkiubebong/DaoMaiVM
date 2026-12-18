# DaoMaiVM desktop shell

`app_windows.tg` is the first native DaoMaiUI workspace shell. It demonstrates
the intended interaction model without starting a VM during application
startup:

* the first tab is a VM Manager;
* the Manager can choose a separate VM data folder; new Android profiles keep
  the selected system image path and place private data under that folder;
  the choice is restored from the bounded `work/data-root.txt` setting;
* `+` creates a VM session tab;
* tabs can be selected, moved and closed;
* the File menu creates Linux, Android, Windows or macOS guest profiles, with
  architecture and machine defaults selected together;
* Android profiles can be created as x86_64, ARM64 or ARMv7 directly from the
  File menu;
* Linux/board profiles can also be created as x86 32-bit, ARMv6, ARMv7, ARM64,
  RISC-V32/RISC-V64, MIPS/MIPS64, PPC64 or SPARC64;
* `New LAN VM` creates an explicit bridge-mode profile; ordinary VMs remain
  localhost-NAT by default;
* stopped VM profiles are saved to `work/workspace.json` and restored as
  stopped tabs on the next launch; process handles and live state are never
  persisted;
* `Open ISO/IMG` uses DaoMaiUI's native file dialog, backed by `tigr_fs` and
  its `tigr_win32` dependency; it filters ISO/IMG/qcow2/raw files and creates
  a validated profile from the selected path;
* selecting an Android `system.img` classifies sparse/raw-ext4 format without
  loading the image into memory and automatically looks beside it for
  `boot.img` or `boot.img.lz4`; when none is present, the profile is still
  imported but the UI explicitly reports that a kernel/boot image is required;
* `tests\run_external_android_system_smoke.ps1` verifies that an external AOSP
  `system.img` remains shared/read-only in the launch plan while each VM keeps
  a separate private data path;
* sparse Android conversion runs in a bounded worker process with an explicit
  import status and cancel action; a cancelled/failed output is removed;
* right-clicking a VM exposes open/start/stop/pause/resume/reset, SSH/ADB
  console entry points, NAT/LAN/none network switching, full clone with the
  source size or 1/2/4/8/16 GB private-data sizing, optional COW clone,
  identifier copy, and safe tab-removal guidance;
* View → Console and View → Logs switch the selected VM's visible control/log
  panel; the Console panel shows the SSH forwarding and Android ADB endpoint
  without inventing a backend-specific terminal;
* each VM keeps a bounded console/log buffer, so repeated backend output cannot
  grow the UI process without limit;
* the Windows shell starts DaoMaiUI's local inspector on `127.0.0.1:8765`; its
  MCP companion exposes `ui_snapshot` with visible text, widget kinds, bounds,
  interaction state and selected tabs, plus allowlisted semantic actions for
  manager/new VM, select/start/stop/pause/resume/reset, console/logs, close,
  NAT/LAN/none network changes, data creation/resize and clone requests;
* authenticated UI MCP can queue `open_image:<absolute-path>` for an ISO/IMG,
  raw, qcow2, IPSW or AP archive; the app validates the path and sends it
  through the same bounded background import pipeline as the native dialog;
* VM actions are routed through `VmManager` and never construct
  backend command lines in the UI.

For a packaged launch from a shortcut, optional environment overrides keep
large files outside the application directory: `DAOMAIVM_WORKSPACE` selects
the workspace document, `DAOMAIVM_DATA_DIR` selects the default VM data
directory, and `DAOMAIVM_DATA_ROOT_CONFIG` selects the small setting file that
remembers that choice. Without them the existing `work/workspace.json` and
`work/data` defaults remain active.

Build a native Windows preview from the repository root:

```powershell
daomai build desktop/app_windows.tg --path . --release -o work/daomaivm.exe
```

For the one-command workflow, run `run_daomaivm.ps1` from the repository root.
It creates the small workspace/data directories when needed, builds the
preview only when missing, and launches the Manager with those paths selected.
Use `-Workspace` and `-DataDir` to keep large images outside the checkout, or
`-BuildOnly` for packaging and CI. `-CheckOnly` validates a new workspace/data
layout without opening the UI. The launcher resolves `daomai` from `PATH` by
default and never guesses a compiler from a sibling worktree; use `-Daomai`
or `DAOMAIVM_COMPILER` when a pinned compiler is required.

The old Tigr sparse worker is compatibility-only and refuses source files over
128 MiB; it cannot be used for multi-gigabyte images. Build it only for the
small compatibility smoke:

```powershell
daomai build desktop/android_sparse_worker_windows.tg --path . --target=windows --release -o work/daomaivm-android-sparse-worker.exe
powershell -ExecutionPolicy Bypass -File tests\run_android_sparse_worker_smoke.ps1
```

Large sparse images use the native Rust helper instead of the compatibility
worker. Build it for the Windows runtime bundle with WSL/Rust:

```sh
cargo build --manifest-path native/android-sparse-stream/Cargo.toml \
  --target x86_64-pc-windows-gnu --release --offline
```

Copy `target/x86_64-pc-windows-gnu/release/daomaivm-android-sparse-stream.exe`
to `work/runtime/` (or set `DAOMAIVM_ANDROID_SPARSE_CONVERTER`). If the helper
is absent, the Manager refuses sparse conversion rather than invoking the
unbounded-memory compatibility worker.

For a portable Windows bundle, the repository wrapper also builds and copies
the helper with:

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_android_sparse_stream.ps1
```

Build the Android AP firmware worker as well. It extracts only the boot,
vendor-ramdisk and DTB artifacts needed by a selected `system.img`; the UI
uses it in the background so large firmware archives do not block rendering:

```powershell
daomai build desktop/android_ap_worker_windows.tg --path . --path modules\tigr_fs --path modules\tigr_lz4 --release -o work\daomaivm-android-ap-worker.exe
powershell -ExecutionPolicy Bypass -File tests\run_android_ap_worker_smoke.ps1
```

The Linux native shell is available as `desktop/app_linux.tg` when the DaoMaiUI
source checkout (or a release containing `daomaiui.platform.linux_x11`) is on
the module path. Use the `linux` overlay so the POSIX network layer is selected
instead of the default Windows module. It starts on the Manager tab, creates VM tabs, and exercises
the typed lifecycle model without starting a guest process during UI startup.
Right-clicking a VM tab opens the DaoMaiUI context menu with open/start/stop and
return-to-manager actions, plus NAT/none and each detected non-loopback LAN
interface while the VM is stopped. The Manager also lets a new Linux VM inherit
the selected network mode/interface. The same lifecycle and network actions
remain available through the authenticated local MCP inspector, including the
semantic `network_vm:<id>:nat|none|lan[:interface]` action:

```powershell
daomai build desktop/app_linux.tg --features ui-debug --path linux --path . --path E:\github\tigr_daomaiui --path modules\tigr_net --target linux-x64 --release -o work/daomaivm-linux
```

The Linux and macOS shells use the same control model; macOS still requires a
native DaoMaiUI platform backend before its graphical shell can be enabled.

Linux already has a headless MCP companion for automation and AI control:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run_linux_mcp_compile.ps1
```

It uses bounded newline-delimited requests and supports lifecycle,
inspection, SSH/ADB plans and bounded guest execution, LAN interface listing,
raw private-data create/resize/full clone and a bounded Unix-socket control
transport. Compile, invalid-path, live VM/QMP and MCP lifecycle smoke tests are
covered; hardware acceleration remains host-dependent.

When WSL has `xvfb`, `xdotool` and `curl`, exercise the real X11 window and a
mouse click with:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run_linux_ui_xvfb_smoke.ps1
```

## MCP stdio bridge

The Windows companion exposes the typed broker to an MCP client without a host
shell escape hatch:

```powershell
daomai build desktop/android_adb_worker_windows.tg --path . --path modules\tigr_adb --path modules\tigr_winsock --target=windows --release -o work\daomaivm-android-adb-worker.exe
daomai build desktop/mcp_windows.tg --path . --path modules\tigr_adb --path modules\tigr_winsock --path modules\tigr_daomaiui --path modules\tigr_daomaiui\daomaiui\debug\mcp --path modules\tigr_json --path modules\tigr_net --path modules\tigr_win32 -o work\daomaivm-mcp.exe
work\daomaivm-mcp.exe work\workspace.json vm-1
```

Configure the MCP client to send newline-delimited JSON-RPC over stdin/stdout.
The bridge provides VM inspection, `vm_start`/`vm_stop`, allowlisted control,
  validated SSH/ADB console requests and argv plans, and bounded `vm_ssh_exec`/`vm_adb_exec` guest execution. Android
`vm_adb_exec` uses the separate direct loopback worker when the Android VM is running. It does not
expose arbitrary host shell commands or raw monitor text. `vm_storage_plan`,
`vm_data_create`, `vm_data_resize` and `vm_clone` keep storage operations typed and bounded; clone
also preserves the full workspace registry. Output is capped and
the guest client is killed on timeout.

For the externally provisioned generic Android API 35 AVD, the repeatable
host smoke is intentionally opt-in because the image and emulator are not
bundled:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run_android_generic_boot_smoke.ps1
```

It verifies `sys.boot_completed`, records ABI/version through ADB, runs the
Tigr assertion, and reaps both the launcher and its headless child process.

For MCP lifecycle control, an Android profile with machine `android-avd` uses
the typed emulator plan. Set `DAOMAIVM_ANDROID_EMULATOR`, `DAOMAIVM_ADB`,
`DAOMAIVM_ANDROID_AVD_HOME`, `DAOMAIVM_ANDROID_AVD` and
`DAOMAIVM_ANDROID_EMULATOR_PORT`; `vm_start` waits for boot completion and
`vm_stop` reaps the process tree:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run_android_avd_mcp_smoke.ps1
```

AVD selection is architecture-aware: use `DAOMAIVM_ANDROID_AVD_X86`,
`DAOMAIVM_ANDROID_AVD_X86_64`, `DAOMAIVM_ANDROID_AVD_AARCH64`, or
`DAOMAIVM_ANDROID_AVD_ARMV7`, with matching per-architecture port variables.
The default data state is persistent; set `DAOMAIVM_ANDROID_AVD_WIPE_DATA=1`
only for an explicit clean boot.

The bridge also exposes typed `vm_forward_add` and `vm_forward_remove`
operations for stopped VMs. Forwards are loopback-only, protocol/port
validated, checked for host-port collisions across the workspace and persisted
with the workspace document.

The desktop shell and VM bridge are intentionally split: use the DaoMaiUI MCP
companion for `ui_snapshot`/semantic UI actions and `daomaivm-mcp` for typed VM
actions. The UI inspector is loopback-only and requires the local bearer token
`daomaivm-ui`; it does not expose a host shell or arbitrary mouse/keyboard
injection. Product automation and AI control should use this MCP surface rather
than host-level mouse/keyboard automation; `tests/run_daomaiui_mcp_smoke.ps1`
is the authoritative UI-control test.

Build the UI inspector companion:

```powershell
daomai build desktop/daomaivm_daomaiui_mcp.tg --path . --path modules/tigr_daomaiui --path modules/tigr_json --path modules/tigr_net --release -o work/daomaiui-mcp.exe
work/daomaiui-mcp.exe 8765
```

Repeatable lifecycle smoke:

```powershell
powershell -ExecutionPolicy Bypass -File tests\run_mcp_windows_smoke.ps1
```

Startup benchmark:

```powershell
powershell -ExecutionPolicy Bypass -File tests\benchmark_startup.ps1
```
