# DaoMaiVM implementation roadmap

The current repository contains a small RV32I interpreter-facing VMM. The
production path is deliberately split into a portable control plane and
replaceable host backends:

* `DaoMai` remains the reference emulator backend for RISC-V tests.
* A compatibility hypervisor is the first backend for ISO/IMG guests and host
  acceleration; the selected acceleration mode is reported explicitly.

The desktop shell is **DaoMaiUI**, the existing native Tigr UI module. DaoMaiVM
must not introduce Tauri, Electron or another web shell. DaoMaiUI already
provides native windows, tabs, docks, dialogs, tables, trees and headless
rendering. The VM manager will be a DaoMaiUI application over the same typed
control-plane API used by the CLI and MCP.

## First vertical slice

`control/profile.tg` and `control/ports.tg` validate a typed VM profile and
produce a typed hypervisor launch plan without shell interpolation. `control/backend.tg`
resolves a backend with an explicit acceleration mode and reason, while
`control/session.tg` owns lifecycle transitions independently of any backend or a Rust
VMM. `control/qmp.tg` now provides a newline codec and a small allowlisted
command builder. `control/process_windows.tg` uses the existing `tigr_process`
`proc_spawn`/`ProcChild.pump()` API for a long-lived child and bounded output;
the equivalent Linux adapter uses `proc_linux`. `control/manager.tg` now
owns the registry, backend resolution and session transitions. `control/broker.tg`
now provides the typed boundary for MCP/CLI callers: it records
bounded audit events, verifies VM identifiers, and only emits allowlisted QMP
messages. `control/qmp_transport.tg` now connects that allowlisted protocol to
the local QMP socket only, with deadline-based connect retry and automatic
`qmp_capabilities` handshake. `control/mcp_protocol.tg` supplies a bounded
newline-delimited JSON-RPC/MCP handler, and `desktop/mcp_windows.tg` packages it
as a stdio companion executable for AI clients. The UI and MCP transport call that broker
rather than keeping
their own VM state or constructing command strings themselves.

The verified initial profile matrix is:

1. x86_64 Linux/Windows/Android ISO/IMG;
2. ARM64 and RISC-V architecture profiles with explicit machine defaults;
3. UEFI/BIOS selected by profile;
4. raw or qcow2 disk;
5. NAT, none, or explicit LAN bridge networking;
6. serial and local control endpoints;
7. SSH/ADB plans plus bounded Windows, Linux and macOS guest-client execution
   through MCP; the Darwin path uses the bounded pipe/process adapter.
8. Typed MCP storage planning, data creation, full/COW clone, port reporting
   and stopped-VM NAT/LAN/none network mutation.

The Windows Manager now persists validated stopped profiles in a bounded local
workspace document and restores them as ordinary tabs; runtime process handles
and running state are intentionally excluded.
The macOS companion now also has a bounded atomic workspace writer with a
same-directory `.bak` recovery copy; native execution remains a separate host
gate.

Shared Android storage is now represented explicitly: one read-only
`system_image_path` can be referenced by many profiles, while every profile has
its own sized `data_path`. First start creates the data file and the context
menu offers either a safe full private-data copy or, when the optional image
utility is present, a qcow2-style external backing overlay. The overlay is
created through a typed argv process call, never a shell string, and the UI
labels which mode was used. Backends without verified backing-file support keep
the full-copy path. `data_format` is stored separately from the root disk
format so raw Android data images are not accidentally opened as another type.
Android profiles also retain vendor ramdisk and DTB metadata; the Manager can
merge a selected matching vendor boot with the generic boot ramdisk before
launch.

Bridge permissions, Windows TPM setup, ARM64 board-specific Android images,
native macOS runtime/UI smoke, and image-backed Windows native block storage
remain open platform work. Windows native image profiles stay on the
compatibility backend until the upstream block-tube handoff is fixed.

Workspace saves now use same-directory atomic replacement with a `.bak`
fallback, so a truncated or invalid primary document does not silently replace
the last valid VM registry.

The first typed native microVM launch plan now exists in
`control/native_microvm.tg`: it accepts a kernel path, shared read-only system
block, private data block and local control socket. It is deliberately selected
only for a resolved headless native profile; the broad ISO/desktop path remains
unchanged until a host binary is installed and runtime-smoked.
`control/launch.tg` now dispatches between that plan and the broad profile plan
from the resolved backend identifier.
The alternate Rust VMM path now has its own explicit kernel/initramfs/disk/API
argv plan; it no longer silently falls back to the broad compatibility path.
The Windows Manager now dispatches a resolved alternate native profile to its
own executable and keeps the Start action enabled when that backend is the
only native option.
The backend research and capability policy is recorded in
`docs/backend-research.md`.

Windows native discovery now checks the optional `DAOMAIVM_NATIVE_DIR` bundle,
`work\\runtime`, and the workspace Rust-VMM build output before consulting
`PATH`. A present executable is still validated as a real file; an absent or
invalid optional binary leaves the native capability disabled.

The compatibility profile path is runtime-verified with a standard x86_64 virtual ISO:
the profile builds an argv plan, `tigr_process` spawns the backend, local control performs
the handshake and status query, and the process is stopped/reaped cleanly.
The Linux WSL gate now performs the same start, real Unix-socket QMP status query,
and stop/reap sequence through the Linux process adapter; it explicitly records
software emulation when `/dev/kvm` is unavailable.
The Linux MCP companion has an end-to-end live smoke as well: it waits for the
control socket handshake before returning `started`, executes allowlisted `query-status`
through MCP, and returns `stopped` only after the child is reaped.
The macOS companion now has the same typed lifecycle shape, bounded Darwin
stdout/stderr capture, LAN membership validation, and bounded SSH/ADB guest
execution; its ARM64/x64 evidence is currently cross-build-only pending a real
macOS host smoke.

## Backend priority

The compatibility adapter is not the product architecture. Backend selection is capability-driven:

1. A Rust-native VMM for supported virtio-first Linux/Android profiles where
   its device model is sufficient.
2. The host's native virtualization API on supported macOS hosts.
3. A small native WHPX/MSHV or KVM adapter when it materially improves startup
   and the selected profile is supported.
4. The compatibility hypervisor for broad ISO/IMG support, legacy devices and
   cross-architecture emulation.
5. The existing DaoMaiVM RV32I backend for reference tests and tiny RISC-V
   workloads.

The profile resolver must report why a backend was selected and whether the
guest is accelerated or emulated. It must never silently route an unsupported
profile to a slower backend and call it accelerated.

On Windows, the desktop probe now checks for the optional host hypervisor
platform library before selecting hardware acceleration; absence is reported as
software emulation rather than guessed.

## Safety boundaries

QMP and serial endpoints stay local. Port forwards default to `127.0.0.1`.
The process layer must use an argv-based native spawn API, never a shell string.
MCP tools call the broker's typed operations and record bounded audit events;
they do not expose raw monitor text or host shell execution. Guest SSH/ADB
execution is allowed only through validated client argv, bounded output and a
timeout.
