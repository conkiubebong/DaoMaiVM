# DaoMaiVM

A virtual machine monitor and CPU emulator written entirely in [Tigr](https://github.com/conkiubebong/Tigr),
aiming to match and eventually outperform QEMU on the workloads it targets. This is a standalone
project, not a `tigr-*` module: it depends on Tigr modules (installed with `daomai install`) but is
not itself installable as one.

## Status

Early scaffold. The compiler prerequisites this project needed (raw memory mapping, atomics, native
OS threads, C-compatible struct layout, and a Linux syscall trampoline) have all landed in the Tigr
compiler; see [docs/compiler-prerequisites.md](docs/compiler-prerequisites.md) for what each one
unlocks here.

The first guest CPU core (RV32I) lives in the [tigr-daomaidbt](https://github.com/conkiubebong/tigr-daomaidbt)
module and is consumed here as a dependency, the same way any other Tigr project consumes a module.

## Project layout

```text
app_main.tg     Entry point
core/           VMM: address spaces, device dispatch, guest memory
cpu/            Guest CPU front ends (decode + interpret, later JIT)
devices/        Emulated devices
docs/           Architecture notes and design decisions
tests/          Integration tests and fixtures
```

## Building

Requires a built `daomai` (see the [Tigr repository](https://github.com/conkiubebong/Tigr) for how to
bootstrap one).

```powershell
daomai install tigr-daomaidbt
daomai run app_main.tg
```

## Documentation

- [Architecture](docs/architecture.md)
- [Compiler prerequisites](docs/compiler-prerequisites.md)
