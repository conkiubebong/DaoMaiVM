# Compiler prerequisites

DaoMaiVM's original scope (hardware virtualization, a JIT, multi-core scheduling, device
passthrough) needed Tigr compiler features that did not exist when the project started. They were
tracked as compiler work in the [Tigr repository](https://github.com/conkiubebong/Tigr), not as
part of this project, since none of them are DaoMaiVM-specific. The ranked backlog and the
2026-12-13 findings behind it are in
[docs/development/design/daomaivm-prerequisites-scoping-2026-12-13.md](https://github.com/conkiubebong/Tigr/blob/main/docs/development/design/daomaivm-prerequisites-scoping-2026-12-13.md).

## Landed

All five items of that backlog are implemented in the Tigr native backend (Windows x64 primarily;
item 5 also verified on Linux under WSL). See
[docs/ffi.md](https://github.com/conkiubebong/Tigr/blob/main/docs/ffi.md) in the Tigr repository
for the `mem.*` API these expose:

1. `mem.map`/`mem.protect`/`mem.unmap` — raw page-permission memory, the prerequisite for any JIT
   that needs executable pages or a hypervisor backend that needs guest RAM shared with
   KVM/WHP.
2. `mem.atomic_load`/`store`/`add`/`cas`, `mem.fence` — native-backend atomics (not just the
   Rust-hosted interpreter).
3. `mem.thread_create`/`mem.thread_join` — real OS threads from native-backend code, entry point
   via `@callback("C")`.
4. `@struct("C"[, pack=1])` — C-compatible struct layout, for virtio/PCI/UEFI device-register
   layouts and other guest-visible ABI structs.
5. `mem.linux_syscall` — a raw Linux x64 syscall trampoline, for ioctl-based hypervisor backends
   (KVM) later.

## Still missing

None of the above adds hardware virtualization itself (no KVM/WHP/HVF bindings exist yet), a JIT
(no dynamic-binary-translation engine reusing the compiler's x86-64 codegen exists yet), or
multi-core guest scheduling (the pieces above are the building blocks, not a scheduler). Those
remain unscoped future work, now unblocked at the language level.
