# Storage requirements audit

Audit scope: the shared system image, per-VM data disks, full and COW clone,
resize, and clone-path safety. This audit intentionally does not change the
control plane.

## Evidence that currently passes

| Requirement | Evidence | Result |
|---|---|---|
| Multiple profiles may reference one system path and own different data paths | `tests/test_shared_system_storage.tg` creates two data disks with the same system path, resizes one, and removes one without changing the other; `tests/run_real_system_storage_windows.ps1` hashes the supplied AOSP `system.img` before/after data creation | PASS for path/size independence and supplied-image immutability on Windows |
| Full clone with an optional larger target | `tests/test_storage.tg` seeds known bytes, verifies they are copied, overwrites the clone, and verifies the source is unchanged; `tests/test_mcp_storage_windows.tg` also persists the cloned profile | PASS for content/size independence on the exercised Windows path |
| Raw resize policy | `tests/test_storage.tg`, `tests/test_mcp_storage_windows.tg`, and `tests/storage_linux_compile.tg` cover growth and reject shrinking | PASS for bounded file-size behavior |
| COW creation and growth policy | `tests/test_storage_windows_cow.tg` creates an overlay, verifies the reported backing reference before/after growth, and rejects shrinking; the MCP test exercises the runtime route when the image utility is available | PASS for the available Windows utility |
| Basic MCP clone confinement | `tests/test_mcp_storage_windows.tg` rejects `..`/unsafe IDs; the Windows adapter also compares canonical existing parent paths | PASS for tested lexical cases; junction execution remains an open host fixture |
| Linux raw-storage companion | `tests/run_storage_linux_smoke.ps1` passed creation, growth, and full clone in WSL | PASS for the tested Linux adapter |

The latest local run passed all four Windows storage tests and the Linux raw
storage smoke. These results do not prove the broader properties below.

## Concrete gaps

1. **System-image immutability is host-specific.** The supplied Windows AOSP
   image now has a real SHA-256 before/after gate, and the control path creates
   only the private data file. Other host images and a booted read-only guest
   still need platform coverage; the read-only launch flag remains a launch
   contract rather than an OS-level permission.

2. **Full clone correctness is covered only at the file-adapter level.** The
   Windows storage test now seeds non-zero bytes, compares copied content, and
   proves that replacing the clone does not change the source. It does not
   prove guest-level partition or filesystem behavior after boot.

3. **COW correctness is verified at metadata level, not guest level.** The
   Windows adapter now rejects an overlay unless the image utility reports the
   expected backing reference, and the test checks that reference before and
   after resize. It still does not boot the chain or verify guest-level
   copy-on-write data isolation. When the optional image utility is absent, the
   test is intentionally skipped; that is not a COW pass.

4. **Path safety remains a scoped security boundary.** The Windows MCP path now
   resolves existing parent directories with the filesystem canonical-path API
   after the lexical guard. The focused test covers traversal and different
   parents, but a real junction/symlink fixture, short names, device paths and
   equivalent Windows spellings still need host coverage. Linux/macOS MCP
   guards remain lexical, and lower-level full-clone/COW adapters do not carry
   the MCP policy themselves.

5. **Resize is file truncation, not guest-filesystem expansion.** A successful
   raw or COW resize changes the virtual capacity; no test mounts or boots the
   guest and verifies that its partition/filesystem can use the added space.

6. **Platform evidence is uneven.** Windows storage has runtime evidence and
   Linux has a WSL smoke. The macOS storage companion is compile-only in
   `docs/test-matrix.md`; native macOS execution and real COW behavior remain
   unverified. The Darwin raw adapter now uses a 64-bit file offset and the
   shared 1 TB logical bound, but that larger-size path is compile-only until
   it runs on macOS hardware.

## Required follow-up tests

These are deliberately recorded as follow-up work rather than faked as green
tests. They require either a small control-plane change or host-specific test
fixtures, so they are outside this docs-only audit:

- seed a small real system image, launch two profiles, and hash it before and
  after;
- boot a full-clone guest and verify its partition/filesystem sees the
  requested capacity;
- boot a COW guest and perform a guest-level copy-on-write isolation check;
- test canonical Windows paths using a temporary junction/symlink fixture and
  reject targets outside the selected data root;
- run the storage and COW tests natively on macOS.

