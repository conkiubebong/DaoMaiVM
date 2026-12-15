# Architecture

DaoMaiVM is split into:

- **Guest CPU cores** — decode and execute one guest instruction set. The first one,
  a pure-interpreter RV32I core, ships as the [tigr-daomaidbt](https://github.com/conkiubebong/tigr-daomaidbt)
  module (`GuestMemory`, `Cpu`) and is consumed here as an ordinary dependency, not vendored.
- **`core/`** — the VMM proper:
  - `machine.tg` — `Machine`, one guest CPU core over one flat guest address space.
  - `loader.tg` — loads an ELF32 RISC-V executable (via the [tigr_elf](https://github.com/conkiubebong/tigr_elf)
    module) into a fresh `Machine`, copying `PT_LOAD` segments and zero-filling bss.
  - `devices.tg` — devices, dispatched through MMIO (`Machine.map_mmio`) with a host-level,
    cooperative interrupt line (`Machine.add_irq_source`/`run()`, not a RISC-V hardware trap).
    `Uart`, a two-register (DATA/STATUS) UART, and `Timer`, a periodic timer driven by
    `Machine.add_tick_source` (ticks = instructions retired, no wall-clock), so far. See
    [docs/devices.md](devices.md).

## Why modules, not vendored source

`tigr_daomaidbt` and `tigr_elf` are each useful on their own (anyone emulating RV32I, or parsing
ELF32, not just a VMM), so they live in their own `tigr-*` repositories and are installed with
`daomai install` like any other module. DaoMaiVM itself is not reusable the same way — it is an
application, not a library — so it stays a standalone project repository instead of a `tigr-*`
module.

## What is missing for the original goal

The proposal this project grew out of also wanted hardware virtualization (KVM/WHP/HVF), a JIT
reusing the compiler's own x86-64 codegen, multi-core guest scheduling, and device passthrough.
None of that exists yet. See [compiler-prerequisites.md](compiler-prerequisites.md) for what has
already landed in the Tigr compiler to unblock it, and what is still missing.
