# DaoMaiVM completion audit

This is the current evidence ledger for the requested lightweight VM workspace.
It deliberately separates runtime evidence from cross-compilation and host-only
gates.

| Requirement | Current evidence | State |
|---|---|---|
| Manager opens first, VM tabs and right-click actions | `desktop/app_windows.tg`, `desktop/app_linux.tg`, UI source gate, DaoMaiUI MCP smoke and Linux Xvfb UI smoke | PASS on Windows and Linux X11/Xvfb |
| MCP can read/control UI | DaoMai 0.2.32 `mcp --json`; authenticated `ui_snapshot`, bounded `ui.screenshot`, `ui_events`, `ui_pick`, semantic actions and bounded `ui_input`; runtime smoke opens the VM context menu and activates “Use NAT localhost networking” through secondary-click/click replay | PASS on Windows debug build; host-global input injection is intentionally not exposed |
| Tests use Tigr/`daomai run` | `run_tests.ps1`, all `tests/test_*.tg` | PASS |
| Memory/churn regression | Pinned source-built compiler `E:\github\Tigr\work\daomai-feature-compiler.exe`: `single_live=15`, `churn_live=0`, `wide_shape_live=0`, `mmio_fixed_live=6`; MMIO overlap/zero-size guard passes; official ownership gate `27/27` | PASS for DaoMaiVM scope; installed DaoMai 0.2.29 remains rejected because it reproduces retained churn allocations |
| ISO/IMG profiles and network/storage actions | full verification: workspace, storage, NAT/LAN/ports, clone/resize; QEMU kernel/initrd boot marker smoke | PASS on Windows/WSL; ISO console-level guest marker remains image/firmware dependent |
| Shared system image with cloned VM data | `tests/test_shared_system_clone.tg` via `daomai run` | PASS: two registered Android profiles share `system.img` while using distinct data paths, QMP paths and host ports; concurrent lifecycle is reaped to an empty registry |
| Android `system.img` import | Real Samsung image classification plus AP/boot extraction smoke; live ADB worker; architecture-aware generic AVD lifecycle smoke; shared vendor/data/metadata fields; ARM64 `virtio-mmio` bus/order and `androidboot.boot_devices` launch contract; manual ARM64 first-stage/framework serial probe | PASS for import and x86_64 API 35 framework boot: cold generic smoke reached `sys.boot_completed=1`, ABI `x86_64`, release `15`; MCP lifecycle reached `booted_and_reaped`. First boot is allowed up to 420 seconds for APEX/package dexopt, with a configurable 30–900 second bound. `vendor.img`, data and optional `metadata.img` remain separate. ARM64 reaches logical partitions, APEX and `zygote-start`, but the supplied image reboots because `update_verifier` cannot obtain `android.hardware.boot.IBootControl/default`, so full ARM64 `sys.boot_completed=1` remains BLOCKED by image/backend contracts. |
| macOS 27 IPSW import | Apple Silicon restore image is stored externally and `.ipsw` profile detection/guard is tested | PASS import/guard; boot still requires the native Apple Silicon guest backend |
| Windows accelerated lifecycle | WHPX/native process/control smoke | PASS on this host |
| Cloud Hypervisor specialized backend | Source-built Linux binary plus version/API/kernel probe | PASS source/API; live start requires KVM |
| Fast launch preflight | `run_daomaivm.ps1 -Doctor` checks compiler, manifest, overlay and paths | PASS |
| Linux lifecycle | WSL process/QMP/MCP smoke and Linux Xvfb Manager lifecycle actions | PASS software path and desktop shell; KVM host-gated |
| macOS target | ARM64/x64 companion builds, macOS 15 ARM64 signed helper CI, native restore/start/stop bridge, Cocoa DaoMaiUI adapter source and `desktop/app_macos.tg` Manager shell | SDK compile/sign/protocol PASS on GitHub macOS 15 ARM64; IPSW install/boot and native window remain Apple-host gated |
| Compiler closure ownership | Source-built compiler official ownership fixtures pass 27/27; DaoMaiVM suite passes 65/65 with no new churn leak | PASS for current scope; future upstream callback extensions remain separate |
| GitHub release automation | `.github/workflows/release.yml` | Tag pushes matching `v*` create a GitHub Release and upload a tagged source ZIP plus SHA-256 sidecar through the repository token; asset digest is verified on the next workflow run |
| Portable manager binaries | `.github/workflows/portable-binaries.yml`, release `v0.1.113` | Clean Windows/Linux runners built PE/ELF manager ZIPs; release workflow and expanded asset page show both tagged assets. QEMU/WHPX/KVM remain host-provided dependencies |

## Canonical commands

```powershell
powershell -ExecutionPolicy Bypass -File .\run_tests.ps1
powershell -ExecutionPolicy Bypass -File .\tests\run_daomaiui_mcp_smoke.ps1
$env:DAOMAIVM_MEMORY_COMPILER = 'C:\path\to\daomai-0.2.32.exe'
$env:DAOMAIVM_COMPILER_TESTS = 'C:\path\to\Tigr\compiler\tests\check_mem.ps1'
powershell -ExecutionPolicy Bypass -File .\tests\run_full_verification.ps1 -SkipLive
```

The verification scripts require an explicitly pinned compiler and official
ownership-test driver. They never guess from a sibling `Tigr\work` directory;
pass `-MemoryCompiler`/`-CompilerTests` directly or set the two environment
variables shown above.

When the external generic Android API 35 AVD is installed, include its real
boot lifecycle gate with `-IncludeAndroidGeneric`.

The full verification result is only promoted to complete on a host that also
passes the relevant native macOS and Linux KVM gates. A compatibility or
cross-build result is never relabeled as native acceleration.

Latest host probe on the current Windows/WSL machine:

```text
linux_kvm_probe: SKIP /dev/kvm unavailable
macos_helper_check: PASS (locked Rust parser/probe build)
memory_audit: PASS (pinned compiler; single_live=15, churn_live=0, wide_shape_live=0, mmio_fixed_live=6)
compiler_memory_gate: PASS (official ownership suite; 27/27 programs)
test_suite: PASS (65/65 Tigr tests)
ui_profiles_smoke: PASS (production_without_inspector, debug_with_inspector)
daomaiui_mcp_smoke: PASS (health, snapshot, screenshot, tools/list, pick, actions, events)
```

Latest live Android MCP probe:

```text
android_generic_boot_integration: boot completed (serial=emulator-5590, abi=x86_64, release=15)
android_avd_mcp_integration: booted_and_reaped
android_avd_mcp_smoke: PASS
android_mcp_cleanup: PASS (exact smoke processes were reaped)

The generic boot smoke now retains `work\android-generic-boot.stdout.log` and
`work\android-generic-boot.stderr.log` on failure. The latest run showed ADB
transitioning from `offline` to `device`, followed by prolonged PackageManager
APEX/package dexopt work before reaching the framework-ready property. The
readiness guard remains strict and only accepts `sys.boot_completed=1`.
```

The ARM64 serial probe also records the exact remaining runtime gap in
`work/arm64-original-crypto-file-serial.log`: first-stage mounts and
`zygote-start` are reached, then `update_verifier` reports that
`android.hardware.boot.IBootControl/default` is unavailable and the guest
reboots. This is not a SHA-256, GPT/liblp, virtio-mmio ordering, or data-image
format failure; the next Android wave must provide a compatible boot-control
HAL/backend path or an explicitly supported debug-image policy before claiming
full framework boot.
