# Process backend contract

DaoMaiVM launches a backend as an argv vector and pumps it from the UI/control
loop. It never builds a shell command string.

| Host | Adapter | Native module |
|---|---|---|
| Windows x64 | `control/process_windows.tg` | `tigr_process.proc_windows` |
| Linux x64 | `control/process_linux.tg` | `tigr_process.proc_linux` + `tigr_posix` |
| macOS x64/arm64 | `control/process_macos.tg` | Darwin `libSystem` adapter; cross-build verified |

Both current adapters expose the same behavior:

1. Validate the `VmSession` transition.
2. Build `ProcCommand` from the typed launch plan executable and argument vector.
3. Spawn without a shell and with a bounded output buffer.
4. Call `pump(wait_ms)` from the owner loop.
5. Emit incremental stdout/stderr bytes.
6. Convert the process exit into `stopped` or `error`.

Companion EOF and desktop shutdown paths call `stop_all()` before returning;
Windows/Linux children are pumped until reaped. The Darwin child is placed in
its own process group when possible, and stop signals the group before waiting
for the parent, reducing descendant leakage.

The UI thread owns `VmSession` and applies returned events. A bounded reader
thread must only enqueue bounded events; it must never mutate DaoMaiUI state.

The Darwin adapter currently inherits the child standard streams while its
pipe-capture module is being released. It is suitable for lifecycle control,
reaping and stop/kill ownership; native execution must still be smoke-tested
on an actual macOS host before being advertised as fully supported.

The local control channel has a matching focused Darwin Unix-socket transport
in `control/qmp_transport_macos.tg`. It uses bounded packed buffers and the
same allowlist/codec as the other transports. Its compile gate is
`tests/run_macos_control_compile.ps1`; live socket verification remains a
macOS-host task.

The MCP companion additionally uses `control/qmp_transport_macos_light.tg`, a
bounded allowlisted wire path that avoids the general JSON-value runtime. The
Darwin spawn call is wrapped in an explicit exception pad so ARM64 codegen can
prove cleanup before the native process lifecycle continues.
