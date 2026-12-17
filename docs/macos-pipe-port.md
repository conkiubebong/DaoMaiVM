# Darwin process-pipe port

The current Darwin process adapter has a real `posix_spawn`/`waitpid`/
process-group lifecycle, but it inherits stdout and stderr. A separate
bounded prototype now exists at
`control/macos_pipe_process_light.tg`; it is compile-gated for macOS ARM64/x64
and is now used by both the macOS MCP `vm_start`/`vm_stop` path and the
`MacosProcessSession` lifecycle API. A native macOS smoke is still required to
validate the pipe ABI and lifecycle under the real Darwin kernel.

Apple documents the `posix_spawn_file_actions_adddup2` contract, while the
Darwin open-source wrapper defines `posix_spawn_file_actions_t` as an opaque
pointer; DaoMaiVM must therefore pass an initialized action object rather than
assuming Linux struct layout. See the [Apple man page](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man3/posix_spawn_file_actions_adddup2.3.html)
and [Apple's XNU wrapper](https://github.com/opensource-apple/xnu/blob/master/libsyscall/wrappers/spawn/posix_spawn.c).

The public `tigr_posix` process module cannot be imported unchanged: it binds
Linux/glibc symbols from `libc.so.6`. There is no public Darwin pipe module in
the current Tigr catalog. The existing DaoMaiVM Darwin QMP transport is the
safe FFI reference and binds `poll`, `read`, `write` and `close` through
`libSystem.B.dylib`.

Required integration work for the separate Darwin adapter:

1. Bind `pipe`, `fcntl`, `poll`, `read` and `close` from `libSystem.B.dylib`.
2. Use `posix_spawn_file_actions_adddup2` to attach separate stdout/stderr
   pipes; do not guess Linux opaque-struct sizes without a macOS probe.
3. Set parent read ends non-blocking and drain them before/after `waitpid`.
4. Enforce the existing `max_output` bound and count dropped bytes.
5. Close/reap all descriptors on start failure, stop, EOF and repeated stop.
6. Add real macOS tests for simultaneous stdout/stderr, output larger than the
   pipe buffer, truncation, non-zero exit and repeated start/stop.

The adapter uses `execvp` rather than `execv` so validated `ssh`/`adb` client
names resolve through the host `PATH`, matching the Windows/Linux process
contracts.

Until those tests run on macOS, the platform status correctly remains
cross-build-only for pipe capture. No Linux library alias should be added to
the Darwin build.
