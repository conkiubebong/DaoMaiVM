# DaoMaiVM

A virtual machine monitor and CPU emulator written entirely in [Tigr](https://github.com/conkiubebong/Tigr),
optimized for fast startup and low-overhead workloads. This is a standalone
project, not a `tigr_*` module: it depends on Tigr modules (installed with `daomai install`) but is
not itself installable as one.

## Status

The first Windows vertical slice is now runnable. The compiler prerequisites this project needed (raw memory mapping, atomics, native
OS threads, C-compatible struct layout, and a Linux syscall trampoline) have all landed in the Tigr
compiler; see [docs/compiler-prerequisites.md](docs/compiler-prerequisites.md) for what each one
unlocks here. Device dispatch (MMIO) works — see [docs/devices.md](docs/devices.md).

The target-neutral profile/backend/session core also builds for macOS x64,
macOS arm64, Android arm64 and Android armv7; host UI, process and socket
adapters remain platform-specific and are tracked separately in
[platform-status.md](docs/platform-status.md).

The first control-plane slice now validates typed VM profiles and produces a
shell-free hypervisor launch plan with local NAT port forwarding. The desktop target
is the existing [DaoMaiUI](https://github.com/conkiubebong/tigr-daomaiui)
module. The compatibility adapter
is only a bootstrap path while Rust-native VMMs and platform-native virtualization
backends are evaluated per profile.

The end-user Manager uses capability labels such as `Native acceleration`,
`Compatibility`, `NAT`, and `LAN`; implementation/backend names remain inside
the adapter and diagnostics layers.

The Windows process integration uses the installed `tigr_process` streaming
surface (`proc_spawn`, `ProcChild.pump` and bounded output); it does not invoke
the selected backend through a shell. Linux has the corresponding `proc_linux`
adapter, while Darwin uses a direct bounded `libSystem` process adapter.

The first guest CPU core (RV32I) lives in the [tigr_daomaidbt](https://github.com/conkiubebong/tigr_daomaidbt)
module, and ELF32 loading in the [tigr_elf](https://github.com/conkiubebong/tigr_elf) module; both
are consumed here as dependencies, the same way any other Tigr project consumes a module.

Runtime evidence is kept outside Git under `work/`: the compatibility backend
boots a standard virtual ISO through the DaoMaiVM profile/process/control path. The smoke
checks cover control handshake, status query, ISO bootloader output, and process
reaping.

## Project layout

```text
app_main.tg     Entry point: runs a Machine with a hand-encoded instruction stream
core/           The VMM: Machine (one guest CPU core over one guest address space), an ELF32
                loader, and devices (dispatched through MMIO)
control/        Typed profiles, backend resolution, sessions, manager and control planning
desktop/        DaoMaiUI native workspace shell and platform-specific frontends
docs/           Architecture notes and design decisions
tests/          Integration tests
```

## Building

Requires a built `daomai` (see the [Tigr repository](https://github.com/conkiubebong/Tigr) for how to
bootstrap one).

```powershell
daomai install tigr_daomaidbt
daomai install tigr_elf
daomai install tigr_daomaiui
daomai install tigr_process tigr_net tigr_json tigr_base64 tigr_sha256 tigr_fs tigr_win32 tigr_task tigr_system tigr_lock
daomai install tigr_lz4
daomai run --path . app_main.tg
powershell -ExecutionPolicy Bypass -File run_tests.ps1 -Daomai path\to\daomai.exe

# DaoMaiVM resource/leak audit (use the source-built compiler when available)
powershell -ExecutionPolicy Bypass -File tests\run_memory_audit.ps1 -Daomai path\to\daomai-source-current.exe

# Full regression, including live compatibility/MCP and Linux emulation gates
powershell -ExecutionPolicy Bypass -File tests\run_full_verification.ps1 `
  -Daomai path\to\daomai-source-current.exe `
  -MemoryCompiler path\to\daomai-source-current.exe

# Native DaoMaiUI Windows shell
daomai build desktop/app_windows.tg --path . --release -o work\daomaivm.exe

# One-command Manager launch
powershell -ExecutionPolicy Bypass -File .\run_daomaivm.ps1

# Check compiler, module overlay and storage paths without building or starting a VM
powershell -ExecutionPolicy Bypass -File .\run_daomaivm.ps1 -Doctor

# Build the optional native Android sparse/liblp helper (one-time per checkout)
powershell -ExecutionPolicy Bypass -File .\run_daomaivm.ps1 -BuildAndroidHelper -BuildOnly

# Keep workspace and large VM data outside the repository
powershell -ExecutionPolicy Bypass -File .\run_daomaivm.ps1 `
  -Workspace D:\DaoMaiVM\workspace.json -DataDir D:\DaoMaiVM\data
```

## Documentation

- [Architecture](docs/architectures.md)
- [Compiler prerequisites](docs/compiler-prerequisites.md)
- [Devices](docs/devices.md)
- [Verification matrix](docs/test-matrix.md)
- [Completion audit](docs/completion-audit.md)

## Test policy

The authoritative project tests are Tigr source tests. `run_tests.ps1` discovers
`tests/test_*.tg` and executes every one with `daomai run`; it does not replace
them with Python tests. PowerShell scripts only orchestrate builds, bounded
process smokes, and host-capability checks. Use the following order:

```powershell
# Fast Tigr test suite
powershell -ExecutionPolicy Bypass -File .\run_tests.ps1

# UI/MCP runtime smoke
powershell -ExecutionPolicy Bypass -File .\tests\run_daomaiui_mcp_smoke.ps1

# Full regression without host-only live gates
powershell -ExecutionPolicy Bypass -File .\tests\run_full_verification.ps1 -SkipLive
```
