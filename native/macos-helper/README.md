# DaoMaiVM native host helper

This is the deliberately small Rust boundary for the optional native macOS
runtime. It is target-gated: the Virtualization framework dependency is only
compiled for macOS. `probe` checks host availability. `serve` provides the
bounded long-lived control protocol (`status`, Linux `start <id> <kernel>`, macOS
`start <id> --guest macos --restore <ipsw>`, `stop`,
`shutdown`) so the Virtualization object has one process owner. On macOS, the
restore command now creates auxiliary storage, attaches the private data disk,
runs the installer, starts the VM and keeps its handle in the session. The
protocol refuses to claim a running native VM on non-macOS hosts.

The helper accepts only argv emitted by DaoMaiVM's typed macOS bridge. It never
executes a shell or arbitrary host command. The Virtualization.framework probe
and restore lifecycle are kept in the same small Objective-C bridge, so the Rust
helper does not carry a second generated framework-binding dependency. On macOS,
the restore operation now calls that bridge to load a local IPSW, select the most featureful
 supported Apple Silicon configuration, attach storage, install, start and stop
 it through the native framework.

The one-shot `start --guest macos --restore ... --data ...` form keeps the
process alive after boot so the desktop process supervisor owns the VM. The
long-lived `serve` form provides the same ownership with explicit `status`,
`stop`, and `shutdown` lines.

The `serve` protocol is newline-delimited and intentionally small:

```text
status
start <vm-id> <kernel-path>
start <vm-id> --guest macos --restore <ipsw-path>
stop
shutdown
```

It is a lifecycle ownership seam, not a claim that a non-macOS host can run a
Virtualization.framework guest.
