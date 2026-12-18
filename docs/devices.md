# Devices

Device dispatch works via `daomaidbt.GuestMemory.map_mmio` (tigr_daomaidbt v0.2.0+):
`Cpu.step()` reaches every load, store and instruction fetch through `GuestMemory`'s
`read_*`/`write_*` methods, and `map_mmio` lets a mapped address range call back into host code
(a plain Tigr function value) instead of touching RAM. See `core/devices.tg` for `Uart`, a
two-register (DATA/STATUS) UART with both directions, and `Timer`, a tick-driven periodic timer:

- [tests/test_devices.tg](../tests/test_devices.tg) — a guest program (`lui`/`addi`/`sb`) writing
  through it (host-side: `uart.text()`).
- [tests/test_uart_input.tg](../tests/test_uart_input.tg) — the host queues input with
  `uart.feed(text)`; a guest program (`lui`/`lb`/`sb`) reads it off the DATA register and echoes
  it back out, polling the STATUS register's RX-ready bit along the way.
- [tests/test_timer_irq.tg](../tests/test_timer_irq.tg) — direct `tick()`/register checks, plus a
  guest program that runs until the timer's interrupt fires, mid-run and again right at `ebreak`.

`Uart.irq()`/`Timer.irq()` and `Machine.add_irq_source` add a host-level interrupt line on top of
this — see [Interrupts](#interrupts) for what that does and does not mean. `Timer` also needs
`Machine.add_tick_source` — see [Timer](#timer).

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

## Timer

`Timer` is the one device here that isn't purely reactive to guest loads/stores: it needs
something to drive the passage of time. There is no wall-clock anywhere in `Machine` — instead,
`Machine.add_tick_source(timer.tick)` registers a callback that `run()` calls once per guest
instruction it actually retires (never when `run` stops early for a halt or a pending interrupt).
"One tick" means "one instruction executed", nothing about real elapsed time; a guest that
executes instructions faster or slower in wall-clock terms still sees the same number of ticks
per instruction.

Three registers at `base`:

| Offset | Register | Read | Write |
|---|---|---|---|
| `+0` | COUNT | ticks since the last reload (0 if PERIOD is 0) | — |
| `+4` | PERIOD | ticks between interrupts | sets the period; 0 disables the timer |
| `+8` | STATUS | bit 0 = interrupt pending | any value acknowledges (clears) the pending bit |

When `count + 1` reaches `period`, `tick()` reloads `count` to 0 and sets the pending bit —
level-triggered the same way `Uart.irq()` is: falling behind does not queue up multiple pending
interrupts, there is just one bit that stays set until acknowledged. Register the interrupt line
the same way as `Uart`'s: `machine.add_irq_source(timer.irq)`.

## Interrupts

`daomaidbt.Cpu` implements the RV32I base integer ISA only: no Zicsr, no `mtvec`/`mip`/`mie`/
`mret`, nothing that lets a guest register a trap handler or be diverted into one. There is no
RISC-V hardware interrupt here, and `Cpu.step()` has no concept of one — it just decodes and
executes whatever is at `pc`.

What `Machine` adds instead is a **host-level, cooperative** interrupt: a level-triggered line
(`Callable[[], bool]`, registered with `add_irq_source`) that `run()` checks before every
instruction. If any registered source asserts, `run()` stops (taking zero steps if it was already
asserted when called) without touching the guest at all — no trap is delivered, `pc` does not
move, `x`-registers are untouched. The only thing a "pending interrupt" changes is whether `run()`
will advance the guest further.

This models a single-core VMM that must stop the guest and let the host service an event (drain a
device, log something, decide to inject something later) before continuing — not a guest-visible
interrupt controller. `Uart.irq()` is RX-ready, the same condition as STATUS bit 1: feed input,
`run()` stops; drain `DATA` down to empty (or otherwise make `uart.irq()` false), `run()` proceeds
again. See [tests/test_uart_irq.tg](../tests/test_uart_irq.tg) for the full sequence.

Multiple sources can be registered; `run()` stops if any of them assert. There is no priority,
vectoring, or per-source identification — `irq_pending()` only says *that* something is asserted,
not which source. A caller that needs to know which device wants attention must check each
device's own interrupt condition (or status register) itself.

## Writing a device

A device is any object with:

```text
read(addr: u32, width: int) -> u32
write(addr: u32, width: int, value: u32) -> None
```

(`width` is the access size in bytes: 1, 2 or 4.) Map it with `machine.map_mmio(base, size,
device.read, device.write)`. `Machine` rejects zero-length, overflowing, duplicate, and overlapping
ranges before registering callbacks. See [tigr_daomaidbt's MMIO docs](https://github.com/conkiubebong/tigr_daomaidbt/blob/main/daomaidbt/docs/mmio.md)
for the remaining backend caveats (no split/misaligned access handling and no unmap operation).

## Known gap: closures can leak

A device whose `read`/`write` are bound methods captures the device instance in a closure; Tigr's
closures are not yet ownership-tracked, so each successful `map_mmio` call retains that capture for
the life of the process (see tigr_daomaidbt's docs for the compiler-side root cause). `Machine`
therefore records every successful range and rejects any later overlap before another callback can
be retained. A VMM should still map each device once and keep it for the process lifetime; this is
runtime containment, not a replacement for an upstream closure/unmap fix.
