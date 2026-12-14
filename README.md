# DaoMaiVM

A virtual machine monitor and CPU emulator written entirely in [Tigr](https://github.com/conkiubebong/Tigr),
aiming to match and eventually outperform QEMU on the workloads it targets. This is a standalone
project, not a `tigr_*` module: it depends on Tigr modules (installed with `daomai install`) but is
not itself installable as one.

## Status

Early scaffold. The compiler prerequisites this project needed (raw memory mapping, atomics, native
OS threads, C-compatible struct layout, and a Linux syscall trampoline) have all landed in the Tigr
compiler; see [docs/compiler-prerequisites.md](docs/compiler-prerequisites.md) for what each one
unlocks here. Device dispatch (MMIO) works — see [docs/devices.md](docs/devices.md).

The first guest CPU core (RV32I) lives in the [tigr_daomaidbt](https://github.com/conkiubebong/tigr_daomaidbt)
module, and ELF32 loading in the [tigr_elf](https://github.com/conkiubebong/tigr_elf) module; both
are consumed here as dependencies, the same way any other Tigr project consumes a module.

## Project layout

```text
app_main.tg     Entry point: runs a Machine with a hand-encoded instruction stream
core/           The VMM: Machine (one guest CPU core over one guest address space), an ELF32
                loader, and devices (dispatched through MMIO)
docs/           Architecture notes and design decisions
tests/          Integration tests
```

## Building

Requires a built `daomai` (see the [Tigr repository](https://github.com/conkiubebong/Tigr) for how to
bootstrap one).

```powershell
daomai install tigr_daomaidbt
daomai install tigr_elf
daomai run --path . app_main.tg
powershell -ExecutionPolicy Bypass -File run_tests.ps1 -Daomai path\to\daomai.exe
```

## Documentation

- [Architecture](docs/architecture.md)
- [Compiler prerequisites](docs/compiler-prerequisites.md)
- [Devices](docs/devices.md)
