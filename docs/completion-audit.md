# DaoMaiVM completion audit

This is the current evidence ledger for the requested lightweight VM workspace.
It deliberately separates runtime evidence from cross-compilation and host-only
gates.

| Requirement | Current evidence | State |
|---|---|---|
| Manager opens first, VM tabs and right-click actions | `desktop/app_windows.tg`, `desktop/app_linux.tg`, UI source gate, DaoMaiUI MCP smoke and Linux Xvfb UI smoke | PASS on Windows and Linux X11/Xvfb |
| MCP can read/control UI | DaoMai 0.2.32 `mcp --json`; authenticated `ui_snapshot`, bounded `ui.screenshot`, `ui_events`, `ui_pick`, semantic actions; runtime smoke | PASS on Windows debug build |
| Tests use Tigr/`daomai run` | `run_tests.ps1`, all `tests/test_*.tg` | PASS |
| Memory/churn regression | `run_memory_audit.ps1` with DaoMai 0.2.32: `single_live=5`, `churn_live=0`, `wide_shape_live=0`, `mmio_fixed_live=0`; compiler `check_mem.ps1`: 54/54 | PASS |
| ISO/IMG profiles and network/storage actions | full verification: workspace, storage, NAT/LAN/ports, clone/resize; QEMU kernel/initrd boot marker smoke | PASS on Windows/WSL; ISO console-level guest marker remains image/firmware dependent |
| Android `system.img` import | real Samsung image classification plus AP/boot extraction smoke; live ADB worker; architecture-aware generic AVD lifecycle smoke; shared vendor and metadata partition fields; ARM64 userspace probe | PASS import and live ADB on the connected device; x86_64 AVD boots through MCP (`sys.boot_completed=1`, Android 15), persistent data is default and clean wipe is explicit; `vendor.img` and optional `metadata.img` beside a generic system image are persisted separately; ARM64 API 34 reaches Android userspace under software emulation but the exact `virtio_mmio` fstab bus/order contract is not yet wired, so complete ARM boot remains open |
| macOS 27 IPSW import | Apple Silicon restore image is stored externally and `.ipsw` profile detection/guard is tested | PASS import/guard; boot still requires the native Apple Silicon guest backend |
| Windows accelerated lifecycle | WHPX/native process/control smoke | PASS on this host |
| Cloud Hypervisor specialized backend | Source-built Linux binary plus version/API/kernel probe | PASS source/API; live start requires KVM |
| Fast launch preflight | `run_daomaivm.ps1 -Doctor` checks compiler, manifest, overlay and paths | PASS |
| Linux lifecycle | WSL process/QMP/MCP smoke and Linux Xvfb Manager lifecycle actions | PASS software path and desktop shell; KVM host-gated |
| macOS target | ARM64/x64 companion builds, signed helper CI, native restore/start/stop bridge, Cocoa DaoMaiUI adapter source and `desktop/app_macos.tg` Manager shell | Source/contract PASS; actual SDK build, IPSW install/boot and native window remain Apple-host gated |
| Compiler closure ownership | DaoMai 0.2.32 official ownership fixtures pass 54/54; no new leak in the DaoMaiVM audit | PASS for current scope; future upstream callback extensions remain separate |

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
compiler_memory_gate: PASS (54/54, DaoMai 0.2.32)
memory_audit: PASS (single_live=5, churn_live=0, wide_shape_live=0, mmio_fixed_live=0)
```

Latest live Android MCP probe:

```text
android_avd_mcp_integration: booted_and_reaped
android_avd_mcp_smoke: PASS
android_mcp_cleanup: PASS (no emulator remained on port 5560)
```
