# Devices

Device dispatch works via `daomaidbt.GuestMemory.map_mmio` (tigr_daomaidbt v0.2.0+):
`Cpu.step()` reaches every load, store and instruction fetch through `GuestMemory`'s
`read_*`/`write_*` methods, and `map_mmio` lets a mapped address range call back into host code
(a plain Tigr function value) instead of touching RAM. See `core/devices.tg` for `Uart`, a
two-register (DATA/STATUS) UART with both directions:

- [tests/test_devices.tg](../tests/test_devices.tg) — a guest program (`lui`/`addi`/`sb`) writing
  through it (host-side: `uart.text()`).
- [tests/test_uart_input.tg](../tests/test_uart_input.tg) — the host queues input with
  `uart.feed(text)`; a guest program (`lui`/`lb`/`sb`) reads it off the DATA register and echoes
  it back out, polling the STATUS register's RX-ready bit along the way.

There is no interrupt line: a guest (or test) must poll STATUS to know when input is queued.

This covers MMIO (`LW`/`SW`/`LB`/`SB`/...) — real device registers. It does **not** cover a
syscall-style ABI: a guest `ECALL` still just halts the core (`exit_reason = "ecall"`), and once
halted a `Cpu` cannot be resumed (`daomaidbt`'s own `docs/limitations.md`), so a device that needs
to be reached via `ECALL` rather than a memory-mapped register is not buildable yet.

## Uart register layout

| Offset | Register | Read | Write |
|---|---|---|---|
| `+0` | DATA | pops and returns the next queued input byte, or 0 if none is queued | appends the low byte to `output` |
| `+4` | STATUS | bit 0 = TX ready (always 1); bit 1 = RX ready (input is queued) | accepted, ignored |

`feed(text)` queues `text`'s UTF-8 bytes for a guest to read off DATA, in order. `text()` decodes
everything written to DATA so far as UTF-8. There is no FIFO-full state and no interrupt: DATA
always accepts a write, and a guest must poll STATUS before relying on DATA having real input.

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
