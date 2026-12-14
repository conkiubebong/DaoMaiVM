# Architecture

DaoMaiVM is split into:

- **Guest CPU cores** — decode and execute one guest instruction set. The first one,
  a pure-interpreter RV32I core, ships as the [tigr-daomaidbt](https://github.com/conkiubebong/tigr-daomaidbt)
  module (`GuestMemory`, `Cpu`) and is consumed here as an ordinary dependency, not vendored.
- **`core/`** — the VMM proper: address spaces, device dispatch, and anything that coordinates
  more than one CPU core or device. Empty today; the project currently runs a single guest core
  directly from [app_main.tg](../app_main.tg).
- **`devices/`** — emulated devices (none yet).

## Why a module, not vendored source

`tigr-daomaidbt` is useful on its own (anyone emulating RV32I, not just a VMM), so it lives in its
own `tigr-*` repository and is installed with `daomai install` like any other module. DaoMaiVM
itself is not reusable the same way — it is an application, not a library — so it stays a
standalone project repository instead of a `tigr-*` module.

## What is missing for the original goal

The proposal this project grew out of also wanted hardware virtualization (KVM/WHP/HVF), a JIT
reusing the compiler's own x86-64 codegen, multi-core guest scheduling, and device passthrough.
None of that exists yet. See [compiler-prerequisites.md](compiler-prerequisites.md) for what has
already landed in the Tigr compiler to unblock it, and what is still missing.
