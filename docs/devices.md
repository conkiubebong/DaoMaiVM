# Devices

There is no device dispatch yet, and no `devices/` directory: `daomaidbt.Cpu` reads and writes
`daomaidbt.GuestMemory` directly with no callback or trap on any access, so there is nothing today
to intercept an MMIO region with. A guest `ECALL` halts the core (`exit_reason = "ecall"`) instead
of trapping into host code, and once halted a `Cpu` cannot be resumed (see tigr-daomaidbt's
`docs/limitations.md`), so even a syscall-style device model is not buildable yet.

Once `tigr-daomaidbt` grows one of:

- a memory-access hook on `GuestMemory` (so a write to a configured MMIO range calls back into a
  device instead of touching RAM), or
- a resumable halt (so an `ECALL` can be handled on the host side and execution continued),

this document turns into the actual device-bus design. Until then, device dispatch stays
undesigned rather than speculative.
