# Platform status

| Host | Control/process path | Desktop shell | Evidence |
|---|---|---|---|
| Windows x64 | `proc_windows`, local control protocol, host hypervisor capability probe | DaoMaiUI Win32 | native UI build, ISO/profile smoke |
| Linux x64 | `proc_linux` + `tigr_posix`, workspace, bounded raw-storage filesystem adapter and lightweight MCP stdio companion | DaoMaiUI X11 Manager shell with real start/stop/reap, tabs, context menu and LAN selection; packaged lock remains v0.3.22 | Linux ELF compile, X11 C shim `-Werror`, render/key contracts, Xvfb MCP/UI smoke including lifecycle and context actions |
| macOS x64/arm64 | target-neutral core, Darwin process lifecycle, bounded pipe capture, workspace restore/save, bounded raw data create/resize/full clone and focused Unix-socket control transport; native restore helper now owns IPSW install/start/stop on Darwin | DaoMaiUI Cocoa adapter and `desktop/app_macos.tg` Manager shell; native helper owns lifecycle/reaping | Cocoa source contract and Tigr graph pass on Windows; actual macOS SDK build, IPSW install/runtime and native window smoke remain Apple-host gates |
| Android arm64/armv7 | target-neutral profile/backend/session core builds for both targets | no mobile shell/process adapter yet | `tests/run_portable_targets.ps1`; tracked as port work, not claimed complete |

Windows WHPX is now capability-probed with the correct four-byte
`WHvGetCapability` BOOL buffer and is runtime-verified through both the
compatibility runtime
launch and the DaoMaiVM profile/process/QMP path. Hosts without a working WHPX
runtime continue to resolve explicitly to TCG; optional native microVM binaries
are discovered only when present and the Windows native control pipe has a live
start/stop smoke in `tests/run_crosvm_windows_control_smoke.ps1`.

The Linux path is built with `--target=linux-x64` and the public
`tigr_posix` module, then executed in WSL. Workspace persistence now uses the
public Linux filesystem adapter with pre-parse recovery for malformed arrays.
The bounded Linux raw-storage adapter also executes in WSL. The Linux MCP
companion now uses a bounded string protocol adapter and builds and runs in
WSL. It exposes lifecycle, list/describe, SSH/ADB plan and bounded SSH/ADB
guest execution through `proc_linux`, plus raw-storage and full raw-clone
tools. It also lists Linux interface names from `/sys/class/net` so an AI
client can choose a real LAN target before calling the validated network
mutation. Guest execution never invokes a host shell; a missing client returns
a bounded MCP error.
Native Linux profiles now use a bounded process-liveness gate and a typed
native stop command; the WSL MCP live gate verifies the lifecycle/reap path.
The X11 Manager uses the same `LinuxMcpRuntime` for Start/Stop and reaps all
runtime children on window shutdown; its Xvfb smoke exercises those actions
through the UI inspector.
The native API transport is now available in both Windows and Linux MCP source
paths for the allowlisted native API backend; compatibility profiles return
an explicit guard error instead of sending a request to the wrong control
protocol.
The Linux capability probe now checks the real `/dev/kvm` device and feeds that
result into backend resolution and the launch accelerator. The Linux live gate
now launches the host compatibility runtime under WSL,
performs a real Unix-socket QMP `query-status`, and stops/reaps the process;
it runs through `tests/run_linux_qemu_live_smoke.ps1`. It is software-emulated
because this host has no `/dev/kvm`; KVM acceleration remains a separate host
gate. The KVM-specific gate is `tests/run_linux_kvm_smoke.ps1`: it runs the real
KVM/QMP lifecycle when `/dev/kvm` is exposed and emits a diagnostic skip when the
host does not expose it. The generic dynamic JSON path remains intentionally unused because it triggers
an SSA internal rejection in the long-lived POSIX build. Linux now has a
separate bounded Unix-socket QMP transport using the public POSIX read/write/
poll primitives; its live socket handshake is verified through the WSL Linux VM
and MCP smoke gates, while a native Linux host smoke remains host-dependent.
The macOS row is intentionally
explicit: Tigr can emit macOS targets, but the current DaoMaiUI package only
publishes Win32 and headless Linux support. The process lifecycle seam now has
a direct Darwin adapter in DaoMaiVM, and the MCP `vm_start` path validates the
selected profile, resolves the requested VM record, and launches its typed argv
through the bounded Darwin pipe adapter; a native desktop smoke test remains
before the desktop goal is marked cross-platform complete. The
Darwin MCP companion now validates and persists stopped-VM NAT/LAN/none network
selection; the companion now also exposes bounded SSH/ADB guest execution
through the Darwin pipe adapter. Native interface enumeration, live networking
and guest-client execution remain host gates until a macOS smoke runs.

The macOS ARM64 port gate was probed directly on 2026-12-16. Importing the
Linux process adapter fails at compile time because it declares Linux-only
symbols; this is a correct rejection, not a runtime leak or a false
compatibility claim. The replacement Darwin lifecycle adapter now cross-builds
for both macOS targets. The MCP companion also restores the bounded workspace
format through the Darwin filesystem adapter. The remaining platform task is
native pipe/socket/UI smoke testing on actual macOS hardware.

The module audit also checked the installed `tigr_window` package and
DaoMaiUI sources: the DaoMaiUI source tree now contains a bounded X11 adapter,
but DaoMaiVM's reproducible lock still points at the published v0.3.22 package
until the newer asset is uploaded and hash-verified. DaoMaiUI still has no
published Cocoa window adapter. The target registry alone does not prove a
native window backend; the missing X-server and macOS runtime smokes remain
explicit gates rather than being inferred from compilation.
