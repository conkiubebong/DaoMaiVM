# Android VM projects worth porting from

This document separates reusable behavior and integration contracts from code
that should not be copied directly. DaoMaiVM/Tigr remains the product and UI;
the projects below are references or optional backend components only.

## Recommended projects

| Project | What it is useful for | Reuse decision |
|---|---|---|
| [crosvm](https://github.com/google/crosvm) | Rust VMM used by Android virtualization, virtio devices, Android sparse block images, sandboxed device processes, and Linux/Android KVM plus Windows hypervisor paths | **Primary backend reference.** Port the launch/profile contract, device capability model, image handling rules, and host integration. Do not copy the whole VMM into the UI. BSD-3-Clause. |
| [Android Virtualization Framework](https://source.android.com/docs/core/virtualization) | Android boot expectations, GKI/AVF architecture, protected/unprotected VM behavior, and the Android-side contract around crosvm | **Primary Android behavior reference.** Use it to validate boot bundles and guest assumptions. Keep the implementation modular in Tigr. |
| [Android Cuttlefish](https://github.com/google/android-cuttlefish) | Android device/guest profiles, kernel/initramfs/system/vendor image layout, ADB and virtual-device workflows | **Use as a compatibility and test reference.** It is a large Android platform stack, so porting it wholesale would make DaoMaiVM heavy. Check the license of every copied file; AOSP components are commonly Apache-2.0, but repositories can contain exceptions and third-party code. |
| [Alioth](https://github.com/google/alioth) | Small Rust VMM architecture, virtio devices, Linux KVM, and Apple Hypervisor integration | **Secondary backend reference**, especially for the macOS host adapter. Apache-2.0. |
| [EmuZip](https://github.com/LuisPeixoto/EmuZip) | Lightweight emulator manager workflow: image catalog, verification, launch profiles, embedded screen, shell/logcat/network side panels | **UX reference.** Borrow the workflow and panel ideas, not the Slint implementation. MIT. |
| [Vetro](https://github.com/1vcian/Vetro) | Full-system ARM64 Android, a `virt`-style board, GIC/timer/UART/virtio layout, ADB channel, and WebAssembly/native split | **Architecture study only unless AGPL-3.0 obligations are explicitly accepted.** Do not copy code into the core product by default. |
| [Gfxstream](https://github.com/google/gfxstream) | Android graphics streaming and host/guest GPU integration | **Later graphics plugin.** Keep it out of the first bootable vertical slice; verify the exact license of each imported component before reuse. |

### Rust backend candidate: simee

The local read-only research checkout is pinned at `work/research/simee`
commit `aa983a0`. Its published project is Apache-2.0 and is the closest match
found so far for DaoMaiVM's Android-only fast path: it has a Rust VMM, an x86_64
Windows WHPX crate, arm64 KVM/HVF paths, Android system-image/AVD handling,
per-AVD writable data, in-memory copy-on-write system/vendor storage, user-mode
NAT with port redirection, ADB, and an MCP command surface.

The useful boundary is `emu-vmm` plus the Android launcher contract, not the
whole workspace. DaoMaiVM should invoke a separately versioned backend through
typed argv/JSON and consume its readiness evidence. The existing Tigr manager,
storage profile and DaoMaiUI remain the product boundary; no simee source is
copied into the core.

The candidate is not yet a shipped DaoMaiVM backend. Before promotion,
the backend must pass: build on the target Windows toolchain, boot a known-good
generic ARM64 Android image to `sys.boot_completed=1`, preserve an external
read-only system image across two independent data profiles, exercise ADB and
LAN redirection, stop/restart cleanly, and pass the existing memory/process
leak gates. A Samsung phone `system.img` remains a separate compatibility case;
the AVD contract cannot be assumed from Treble alone.

### Windows build evidence (2026-12-18)

The previously reported missing-toolchain condition was rechecked against the
machine's existing portable toolchain under `F:\Android_Build`. With Rust
1.99.1 and the installed Windows GNU target:

- `simee-emu-vmm` and the complete `simee-emu` launcher pass
  `cargo check --target x86_64-pc-windows-gnu --locked`;
- a native Windows GNU build produces and runs `emu.exe`, including `-version`,
  `-accel-check`, `-list-avds`, and AVD `-dry-run`;
- the MSVC executable link is not available because this host has no
  `link.exe` from Visual C++ Build Tools;
- the built launcher reports that Windows cannot boot a guest in its current
  capability matrix; its `-accel-check` fails instead of claiming WHPX.

This is useful compile evidence, not Android runtime evidence. The source has a
WHPX crate and Windows display/control plumbing, but its launcher compile-time
boot gates still exclude Windows. DaoMaiVM therefore must not select this
backend for a Windows Android profile yet. The next implementation task is a
small, separately versioned Windows boot path (or an explicit adapter around a
backend that already boots there), followed by a real generic-AVD boot and
ADB/LAN/stop/reap smoke. Until then the existing DaoMaiVM Windows backend and
its capability resolver remain authoritative.

The Windows-native lower layers were tested separately after the build:
`simee-emu-whpx` passed 17 executable unit tests (one diagnostic report test is
intentionally ignored), and the x86 machine-model filter passed 99/99 tests.
Those tests cover WHPX register/exit/injection behavior, guest RAM mapping,
interrupt routing, ACPI/PCI/legacy devices, bzImage/initrd placement and the
serial path. They do not prove an Android framework boot; the missing evidence
is specifically the application lifecycle wiring plus a graphics-capable guest
device contract.

### DaoMaiVM adapter boundary (2026-12-18)

DaoMaiVM now contains `control/simee_android.tg`, an opt-in argv-only plan for
the external `emu` executable. It supports an AVD name, explicit AVD home,
read-only system/vendor/kernel/ramdisk overrides, a per-VM data image, and a
bounded console port. It is intentionally not selected automatically: the
current Windows build's `-accel-check` returns exit 1 and says that boot is
currently limited to Apple Silicon Hypervisor.framework, arm64 Linux KVM, or
x86_64 Linux software mode. The adapter records the reusable contract without
claiming a Windows Android runtime that has not passed boot/ADB/stop tests.

## What should be ported first

### 2026-12-16 source audit

The current crosvm checkout was inspected at commit `4da51e8` (BSD-3-Clause).
The Tigr Anything analyzer was run against both `src/main.rs` and
`src/crosvm.rs`. It correctly identified the entry points but reported
conditional/alternate module paths and unresolved `crate::sys` paths; this is
an analyzer boundary, not evidence that the whole crosvm workspace is ready to
port. The checkout contains a large multi-crate workspace with platform
backends, so importing the complete tree would violate the lightweight-manager
goal.

The smallest useful contract observed in crosvm is narrower than its full
device model: a run profile needs kernel/firmware, initrd, read-only system
block, writable data block, control socket, hypervisor selection and an
explicit network device. DaoMaiVM already has typed fields for these and uses
`tigr_process` for argv-only lifecycle control. The next native backend should
therefore remain an executable adapter, with crosvm as an optional installed
binary; only if a host smoke proves the binary and its network/control contract
should its capability be promoted in the resolver.

The catalog audit found reusable installed/public modules for the current
boundary: `tigr_fs`, `tigr_process`, `tigr_net`, `tigr_lz4`, `tigr_adb`,
`tigr_json`, `tigr_posix`, `tigr_win32`, and `tigr_daomaiui`. No missing module
was invented for the crosvm adapter. A future virtio/device-model port would be
a separate `tigr_*` module only after its public API, license, test vectors and
Rust/Go comparison are defined.

DaoMaiVM already has typed VM profiles, storage/network abstractions, a
crosvm-style native launch plan, Android image classification, MCP tools, and a
VM Manager UI. The next port wave should be narrow and testable:

1. **Boot preflight contract**
   Validate architecture, kernel, initramfs/ramdisk, DTB, system, vendor,
   vendor_boot, AVB mode, and image format before launch. A `system.img` by
   itself is an importable disk artifact, not a universal boot bundle.

2. **crosvm-compatible native runner**
   Add a capability probe for the selected host accelerator and execute the
   typed launch plan with bounded stdout/stderr, cancellation, and an explicit
   process tree. Keep NAT/LAN/port forwarding behind a verified network helper;
   never silently claim networking when only a kernel and block device were
   started.

3. **Android device profile**
   Add a reusable profile manifest containing `arch`, `kernel`, `ramdisk`,
   `dtb`, `system`, `vendor`, `vendor_boot`, `data`, console, ADB/vsock, and
   graphics capability. Keep `system.img` external and allow many data disks or
   copy-on-write overlays to share it read-only.

4. **Host adapters**
   Implement one adapter at a time: Windows hypervisor first, Linux KVM next,
   then macOS Hypervisor. Keep the device model and profile format common; only
   the accelerator/process/network glue should be platform-specific.

5. **Guest tooling and UI panels**
   Add ADB/SSH readiness checks, serial console, logcat/guest logs, network
   interface view, and port-forward editor as tabs or context-menu actions.
   Graphics acceleration belongs after reliable boot, storage, and networking.

## Do not port as a first step

- A complete Android build or Cuttlefish platform tree: too large for a fast,
  lightweight desktop manager.
- Vetro code: its AGPL-3.0 license and WASM/native architecture do not match a
  default closed-core integration.
- Gfxstream before the guest boot path and memory/process supervision are
  stable.
- Unmaintained container-style Android projects as the main VM backend; they do
  not provide the same kernel, device, architecture, and isolation contract.

## Porting and license gate

For every candidate file, record the source URL, commit, license, and whether
the change is a clean-room reimplementation, an API/behavior reference, or
copied code. Prefer reimplementing small Tigr interfaces from documented
behavior. Keep third-party code in an isolated module with its license notice,
tests, and an explicit build feature.

## Immediate acceptance tests

- Android sparse and raw-ext4 `system.img` are classified without loading the
  whole image into memory.
- Missing kernel/ramdisk/vendor/DTB produces a clear preflight error.
- Native microVM selection rejects an external vendor ramdisk/DTB until the
  selected binary's launch contract represents them; the current crosvm-style
  adapter passes a single merged initrd and refuses unsupported external DTBs.
- A matching external boot bundle can be selected automatically or overridden.
- The same read-only system image can back multiple VMs with independent data.
- Start/stop/cancel does not leak child processes, file handles, or buffers.
- MCP can list, describe, start, stop, inspect logs, and plan ADB/SSH without
  exposing arbitrary host shell execution.
- The UI remains responsive while import, boot, log streaming, and image clone
  operations run asynchronously.
