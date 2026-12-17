# Backend research and capability policy

For Android-specific project selection and license-aware porting guidance, see
[android-project-research.md](android-project-research.md). That document is
the source of truth for what to reuse as a contract, what to reimplement, and
what to keep out of the core product.

The research pass confirms that no single lightweight Rust VMM currently
covers every host, guest ISA, desktop image, and Android phone firmware. The
project therefore uses a capability contract and keeps storage independent of
the process backend.

## Policy

- The Manager shows capabilities such as hardware acceleration, virtio,
  snapshot, COW and external DTB; backend implementation names stay in
  diagnostics rather than user menus.
- A read-only Android `system.img` is shared by profiles. Each VM owns its
  writable data image and optional overlay.
- VM-state snapshots and disk COW are separate features. A backend snapshot
  must not be confused with a storage clone.
- A backend may be selected only when its launch plan supports the profile;
  unsupported fields cause an explicit error instead of a silent fallback.

## Capability dimensions

```text
host: windows | macos | linux
acceleration: whpx | hvf | kvm | software
guest_arch: x86 | x86_64 | armv7 | aarch64 | riscv32 | riscv64
boot: kernel | firmware | iso
initrd: supported | unsupported
dtb: generated | external | unsupported
storage: readonly-system | private-data | external-cow | reflink
control: serial | local-socket | api-socket
snapshot: none | vm-state | vm-state-plus-memory-cow
```

## Research outcome

The first Rust-native adapters should target virtio-first Linux/Android
profiles on Windows and Linux, then a macOS ARM64 adapter through a pinned
stable ABI. Broad ISO/desktop and cross-ISA profiles remain on the existing
compatibility path until the native adapter has an actual host smoke test.

The supplied Samsung firmware is a phone-specific image. Its vendor DTB and
ramdisk can be extracted and merged, but a generic ARM virtual board does not
become an Exynos board by accepting that DTB. Booting the original phone image
still needs a matching board/device model, vendor/product partitions, verified
boot metadata and compatible device drivers.

The launch-plan tests now cover both the primary and alternate typed native
plans. On Windows, acceleration discovery loads the optional platform library
and queries its `hypervisor present` capability; a DLL existing on disk alone
is no longer reported as usable acceleration. Native binary execution remains
a separate host gate.

The primary native plan now follows the verified crosvm CLI contract: `run`,
`-m`, `-c`, `--block path=...,root=true,ro=true`, `-s` for the control socket,
and `--hypervisor=kvm|whpx` when hardware acceleration is selected. The adapter
rejects NAT/LAN and host forwards until a real tap/forwarding helper is added;
this prevents a profile from appearing connected while its network settings
were silently discarded. Backend resolution now includes the profile network
mode, so profiles needing the current NAT/LAN/SSH forwarding path resolve to
the compatibility backend before launch.

The native adapter also emits crosvm's `--initrd` when a merged Android
ramdisk is present and rejects profiles carrying a separate vendor ramdisk or
external DTB. The manager passes that boot-artifact capability into resolution,
so such Android profiles fall back to the compatibility backend when available
instead of silently dropping required boot data.

The resolver also refuses to advertise a host-native macOS backend while the
typed launch adapter is absent. A host capability flag is not treated as an
executable backend; compatible macOS profiles instead report explicit HVF
acceleration when that path is available.

Cloud Hypervisor's documented local API is now represented by
`control/cloud_hypervisor_api.tg`. It permits only `/api/v1` ping, VM info,
create, lifecycle and selected device-management actions, and validates JSON
objects before a transport can send them. The project still needs an installed
binary and host socket smoke before this boundary is promoted to automatic
backend selection.

`control/cloud_hypervisor_http.tg` now supplies the small local Unix-socket
HTTP transport for that boundary. It uses no general URL client, rejects
chunked and oversized responses, and keeps the backend API local to the socket
path supplied by the host adapter.

The Windows MCP bridge exposes this as `vm_native_api` only for records resolved
to the Cloud Hypervisor backend. Compatibility profiles receive an explicit
error, and the action/body remain allowlisted and JSON-validated.

On 2026-12-16, the shallow Cloud Hypervisor source checkout was built in WSL
from its current v56.0.0 tree. The optimized Linux binary is 7,290,936 bytes;
`--version` and `--help` expose the API socket, kernel, disk and net contracts.
The current WSL host has no `/dev/kvm`, so this is a source/build/API probe only
and is not promoted to a live VM backend yet.

The same source tree's MSHV mode is a Linux root-partition integration through
`/dev/mshv`; its Windows references describe Windows as a guest. It is therefore
not treated as a native Windows-host binary path for DaoMaiVM. On Windows the
adapter remains capability-gated until a separately verified host backend is
available.

The crosvm source checkout also contains an explicit Windows path: its feature
table defines `whpx`, `slirp` and the `all-msvc64` platform set, and its Windows
build guide uses `cargo build --features all-msvc64,whpx`. The same source tree
labels Windows builds as work in progress, and this host has no native Windows
Rust/MSVC toolchain installed. Therefore DaoMaiVM records crosvm/WHPX as a
candidate backend contract, but does not ship or claim a Windows-native binary
until a native Windows build and a real launch/stop smoke test pass.

Using the supplied Windows GNU toolchain at `F:\Android_Build`, with the
missing `third_party/minijail` submodule initialized, the full
`all-mingw64,whpx` build completed on this host and produced a 25,517,723-byte
PE binary. The first executable probe returned Windows error `0xC0000135`:
the upstream prebuilt `r8Brain.dll` imports debug CRT DLLs that are not present.
A reduced feature attempt then exposed upstream Windows feature-gating errors.
This proves source compilation but not a distributable crosvm runtime; the
DaoMaiVM resolver must keep the executable and dependency probe mandatory.

Adding the `gpu` feature while omitting the optional audio device produced a
usable Windows PE binary (19,957,546 bytes). Its real `--help` and `version`
process probes both pass after placing the downloaded `libslirp-0.dll` and
`r8Brain.dll` beside it. This is now a source probe artifact, not a shipped
dependency: DaoMaiVM still requires an explicitly packaged, dependency-complete
backend before enabling WHPX automatically.

The first live WHPX smoke kept the Alpine kernel/initramfs process alive for
12 seconds (and subsequent runs also accept a clean guest exit) while capturing
serial output before clean reap.
Adding an ISO block exposed an upstream Windows crosvm assertion where the
vhost-user block tube list is empty while one disk is configured. DaoMaiVM must
route image-backed Windows profiles through the compatibility backend until
that upstream block lifecycle is fixed and re-tested; it must not silently
send such profiles to the native adapter.

The source audit narrows the failure to the Windows broker handoff: the CLI
places each `--block` disk in `disks_auto_vhost_user`, while the Windows device
frontend requires one `block_vhost_user_tube` per disk. In the reproduced run
the frontend receives `left: 0, right: 1` at `src/sys/windows.rs:435` even
though the broker appends the tube during block-backend startup. This is an
upstream Windows IPC/config lifecycle defect, not an image-format or WHPX
failure. The product guard therefore remains mandatory until a source-level
round-trip test proves one and two disk cases through clean start/stop/reap.

## macOS native adapter candidate

The current Tigr catalog does not provide a published Virtualization.framework
binding. The viable port boundary is therefore a small macOS-only helper rather
than a direct Tigr implementation of Apple's Objective-C object graph:

1. Keep DaoMaiVM's target-neutral profile, storage and MCP contracts in Tigr.
2. Build a Rust helper against `objc2-virtualization` (or an equivalent
   reviewed binding) for `VZVirtualMachineConfiguration`, Linux boot assets,
   virtio-block, virtio-net and lifecycle callbacks.
3. Expose a narrow C ABI: create, start, stop, state, serial output and bounded
   error text. No arbitrary Objective-C selector or host-shell surface crosses
   the boundary.
4. Package the helper with the required
   `com.apple.security.virtualization` entitlement and gate it on a native
   macOS smoke host before advertising `host-native`.
5. Add a new Tigr module only for the stable ABI/types actually consumed by
   DaoMaiVM; do not copy the binding crate into the UI or core.

This remains an implementation task, not a capability claim: the current
macOS path stays cross-build verified and compatibility-routed until the helper
has a real Apple Silicon/x64 start, console, network and stop/reap smoke.

The first implementation boundary is now present in
`control/macos_native_bridge.tg`. It emits only typed `start`/`stop` argv for a
future helper, with separate Linux-kernel and Apple Silicon `.ipsw` restore
contracts. The restore plan requires an ARM64 macOS profile and never treats an
IPSW as a generic ISO. `tests/macos_native_bridge_compile.tg` and
`tests/test_macos_restore_plan.tg` compile this contract for macOS ARM64;
it is a boundary test, not evidence of a native macOS runtime.

The current platform contract was rechecked against the official API references
on 2026-12-17: a Linux guest uses `VZLinuxBootLoader` with a kernel and optional
initial ramdisk, the configuration must be validated before constructing the VM,
and the process needs the `com.apple.security.virtualization` entitlement. The
Rust binding exposes the same configuration and validation surface. See [Apple's
Linux VM guide](https://developer.apple.com/documentation/virtualization/creating-and-running-a-linux-virtual-machine),
[the Virtualization framework overview](https://developer.apple.com/documentation/virtualization),
and [`objc2-virtualization`'s configuration API](https://docs.rs/objc2-virtualization/latest/objc2_virtualization/struct.VZVirtualMachineConfiguration.html).
The helper implementation must add serial and virtio storage/network attachments
before its first real start smoke; a helper that only reports availability is not
accepted as a completed backend.

`native/macos-helper` now contains the target-gated Rust package, entitlement
template, bounded argv parser and Objective-C restore/start/stop bridge. The
bridge keeps the VM object in the long-lived helper, writes a bounded sidecar
only after a successful first installation, and skips reinstalling the guest on
subsequent starts. Windows `cargo check` passes through the
non-macOS path and `probe` returns an explicit unavailable result; this is a
cross-platform packaging/parser gate, not a substitute for native macOS
execution.

For the macOS guest path, Apple's required sequence is now recorded explicitly:
load the local IPSW through `VZMacOSRestoreImage`, read
`mostFeaturefulSupportedConfiguration`, create a matching
`VZMacPlatformConfiguration` with hardware model, auxiliary storage and machine
identifier, attach `VZMacOSBootLoader` plus the main storage/graphics/input
devices, validate the `VZVirtualMachineConfiguration`, then install with
`VZMacOSInstaller` before the first start. The repository now contains that
lifecycle implementation, but it still does not claim native runtime completion
until it is exercised on Apple Silicon with the required entitlement and a real
IPSW. See [Apple's macOS
VM installation guide](https://developer.apple.com/documentation/virtualization/installing-macos-on-a-virtual-machine)
and [`VZMacOSRestoreImage` in objc2-virtualization](https://docs.rs/objc2-virtualization/latest/objc2_virtualization/struct.VZMacOSRestoreImage.html).

The helper also exposes a bounded persistent `serve` protocol with `status`,
`start`, `stop` and `shutdown` messages. This establishes the ownership shape
needed by Virtualization.framework: one helper process can retain the VM object
across lifecycle calls. It deliberately refuses to claim a running VM until
the framework configuration, entitlement, serial/storage attachments and a
real macOS smoke are wired; the protocol smoke is a control-plane gate only.
