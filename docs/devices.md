# Devices

Device dispatch works via `daomaidbt.GuestMemory.map_mmio` (tigr_daomaidbt v0.2.0+):
`Cpu.step()` reaches every load, store and instruction fetch through `GuestMemory`'s
`read_*`/`write_*` methods, and `map_mmio` lets a mapped address range call back into host code
(a plain Tigr function value) instead of touching RAM. See `core/devices.tg` for `Uart`, a
minimal write-only device, and `tests/test_devices.tg` for a guest program (`lui`/`addi`/`sb`)
that writes through it end to end.

This covers MMIO (`LW`/`SW`/`LB`/`SB`/...) — real device registers. It does **not** cover a
syscall-style ABI: a guest `ECALL` still just halts the core (`exit_reason = "ecall"`), and once
halted a `Cpu` cannot be resumed (`daomaidbt`'s own `docs/limitations.md`), so a device that needs
to be reached via `ECALL` rather than a memory-mapped register is not buildable yet.

## Writing a device

A device is any object with:

```text
read(addr: u32, width: int) -> u32
write(addr: u32, width: int, value: u32) -> None
```

(`width` is the access size in bytes: 1, 2 or 4.) Map it with `machine.map_mmio(base, size,
device.read, device.write)`. See [tigr_daomaidbt's MMIO docs](https://github.com/conkiubebong/tigr_daomaidbt/blob/main/daomaidbt/docs/mmio.md)
for the caveats (no split/misaligned access handling, no unmap, regions not checked for overlap).

## Known gap: closures can leak

A device whose `read`/`write` are bound methods captures the device instance in a closure; Tigr's
closures are not yet ownership-tracked, so each `map_mmio` call leaks that capture for the life of
the process (see tigr_daomaidbt's docs for the compiler-side root cause). A VMM that maps its
devices once at startup and keeps them for the process lifetime — the only pattern used here — is
unaffected in practice.
