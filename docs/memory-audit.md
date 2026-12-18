# Memory and resource audit

## Current release-compiler recheck (2026-12-18)

The installed release compiler was rechecked before this release wave:

```text
compiler: DaoMai 0.2.29
memory_audit: single_live=10 churn_live=8000 wide_shape_live=1000 mmio_fixed_live=0
FAIL compiler/runtime retains churn allocations
```

This reproduces the historical retained-allocation shape described below. The
manager registry is empty after every iteration, so the result is not evidence
of a DaoMaiVM record-list leak. The official `check_mem.ps1` gate could not be
used as a passing ownership verdict with the available binaries: the bootstrap
compiler rejects `run --path`, while the 0.2.29 release compiler stops while
parsing `pipeline_v2.tg:17215` (`malformed numeric literal`) before its M5
fixtures run. The result is therefore **BLOCKED**, not PASS, until a compatible
source-built compiler is supplied and the official 27-program gate is rerun.

The compatible source-built compiler is now available at
`E:\github\Tigr\work\daomai-source-current.exe`. Revalidation on 2026-12-18
passed both gates:

```text
memory_audit: single_live=12 churn_live=0 wide_shape_live=0 mmio_fixed_live=5
memory_audit: PASS no material churn multiplier
SUMMARY programs=27 pass=27 fail=0 known=0
compiler_memory_gate: PASS (official 27-program ownership suite)
```

Release verification must pass this explicit compiler path (or another
source-built compiler from the same validated Tigr revision); the installed
0.2.29 binary remains rejected for memory-sensitive release work.

## Compiler evidence

The Tigr compiler has an official memory gate at
`Tigr/compiler/tests/check_mem.ps1`. Running its two relevant fixtures through
the installed `daomai` compiler on 2026-12-16 produced:

| Fixture | Result |
|---|---|
| `win_mem_test_closure` | `alloc=2 free=2 live=0` |
| `win_mem_test_list100k` | `alloc=100000 free=100000 live=0` |

The official gate was rerun through a workspace-local harness with the Tigr
pipeline/native and vendor module paths supplied explicitly:

```text
PASS      win_mem_test_closure
PASS      win_mem_test_list100k
SUMMARY programs=2 pass=2 fail=0 known=0
```

The temporary harness scratch directory was removed after the run. This covers
the closure and 100,000-node stress fixtures; it is not a proof that every
compiler path is leak-free.

The complete compiler gate was then run with the module-path fix in Tigr's
`check_mem.ps1` and the rebuilt host10 compiler: all 27 programs passed.
The former 20-block failure was traced to ten Unicode case-table globals and
their ten backing-slot lists, which were initialized in an imported runtime
module but omitted from the generated exit walk. The compiler now includes
those globals in exit cleanup; the regression is no longer allowlisted.

This proves the tested closure and iterative destruction paths are balanced. It
does not prove that the compiler has no leak: Tigr's `compiler/MEMORY.md` says
the general ownership work is staged through M0-M10, and explicitly documents
that cycles are not collected and that some kinds were historically outside the
classifier. DaoMaiVM therefore treats compiler upgrades as a gate: run the
official memory fixtures before relying on a new compiler/runtime build.

The workspace audit was also run end-to-end with the self-built compiler from
the current Tigr source tree:

```text
memory_audit: single_live=12 churn_live=0 wide_shape_live=0
memory_audit: PASS no material churn multiplier
```

The audit now also runs `tests/test_devices.tg` and reports
`mmio_fixed_live`. The current source-built baseline is `5`; the gate rejects
values above `8` as a regression while the compiler's callback ownership gap
remains open. This is a bounded regression guard, not a claim that a bound
method closure is reclaimable.

The source-built host10 compiler produces the same DaoMaiVM result:

```text
memory_audit: single_live=12 churn_live=0 wide_shape_live=0
memory_audit: PASS no material churn multiplier
```

### Revalidation with the source-built compiler

The installed `daomai 0.2.23` package still reproduces the historical failure
(`churn_live=8000`, `wide_shape_live=1000`), so it must not be used as the
leak-free release compiler. A compiler built from the current Tigr source tree
at `E:\github\Tigr\work\daomai-source-current.exe` passes the DaoMaiVM workload:

```text
memory_audit: single_live=12 churn_live=0 wide_shape_live=0
memory_audit: PASS no material churn multiplier
```

The official Tigr memory gate passes against the same compiler:

```text
SUMMARY programs=27 pass=27 fail=0 known=0
```

The source-built compiler also passes self-host fixed-point verification:

```text
FIXEDPOINT-OK stage1 == stage2 == stage3: 4640256 bytes
sha256 9d2496d1efe23735181df94897419f9b47a40432fecf6ecbaca14c9ed2a03581
```

The former `unsupported instruction call __rt_host_cwd 0` result came from the
old installed bootstrap executable and an executable-path fallback in the
fixed-point harness. The explicit source-built compiler path now resolves
correctly before the harness changes directory. The old installed package
remains a release-packaging issue; it is not evidence against the corrected
source tree.

## DaoMaiVM resource hardening

### Large Android sparse conversion gate (2026-12-18)

The existing Tigr sparse worker is bounded per call but is not safe for a
multi-gigabyte real sparse image: converting the 11.43 GiB logical Samsung
`super` image grew its private working set to about 5.48 GiB before it was
stopped. The source-built compiler did not change that result, so this is not
treated as a compiler-only regression.

`native/android-sparse-stream` now provides the bounded Rust path. The same
conversion completed with a roughly 2.9 MiB RSS and a fixed 1 MiB I/O buffer;
the helper has a 16 GiB logical-output limit and deletes incomplete targets.
Until its Windows binary is packaged by the native distribution gate, the UI
must not route arbitrary multi-gigabyte sparse images through the Tigr worker.
The compatibility worker now also refuses source files over 128 MiB at its
entrypoint, so manual invocation cannot silently reintroduce the high-retention
path for a large image.

The VM layer now:

- drains `ProcChild` after `kill` until the native child is reaped;
- architecture smoke cleanup now closes the control transport and reaps the
  child in a `finally` path, including when a QMP handshake fails;
- resets process output cursors on restart;
- unregisters stopped VM records when tabs close;
- passes a 1,000-iteration manager create/register/unregister churn test with
  zero records left after every iteration;
- bounds an incomplete QMP line to 1 MiB;
- keeps only the latest UI notice instead of an unbounded notice history.
- the generic Android API 35 lifecycle smoke reaps the emulator's
  `qemu-system-x86_64-headless` child by exact AVD/port match; the live run
  reached `sys.boot_completed=1` and left no matching process behind.

## Historical compiler limitation observed in DaoMaiVM

The logical churn test is necessary but is not sufficient evidence of native
heap reclamation. The older installed compiler package produced these direct
native counters; they are retained as regression history, not as the current
source-built result:

| Workload | `live` blocks at process exit |
|---|---:|
| `tests/test_manager.tg` | 12 |
| `tests/test_manager_churn.tg` (1,000 create/register/unregister cycles) | 8,000 |

Both programs exited successfully and the registry contained zero records
after each churn iteration. The corrected source-built compiler produces
`single_live=12`, `churn_live=0`, and `wide_shape_live=0`; the old installed
package reproduces the historical failure recorded above. The registry test is
still not a proof that every compiler shape is leak-free, so it remains a
separate compiler gate from DaoMaiVM process/socket cleanup.
The official compiler fixtures remain the authoritative ownership gate; they
do not cover every application-level object shape used here.

The DaoMaiVM wrapper now treats a missing source-built compiler or official
check script as a failure by default, so a release/full-verification run cannot
silently become green by skipping compiler ownership coverage. A developer may
pass `-AllowSkip` explicitly for a compatibility-only run. The wrapper also
retries the official gate once after a bounded 750 ms settle when Windows has
reported a successful child image build before the output file becomes visible;
the second result remains authoritative.

Historical isolation probes narrowed the old reproduction: repeatedly
reassigning a `VmProfile` reported `alloc=7003 free=3001 live=4002`, and the
memory table attributed the live blocks to 1,001 `VmProfile` objects, 1,001
list headers and slots, and 4,000 strings. This is why the project keeps the probe fixtures
`tests/test_profile_reassign_lifetime.tg` and
`tests/test_manager_pop_lifetime.tg`; changing registry bookkeeping alone
would not fix the compiler/runtime lifetime defect.

The shape probe is `tests/test_memory_shapes.tg`. A class with
one or two text attributes, and a class containing a short text list, returns
to `live=0`. Older installed compiler binaries reported
`alloc=14000 free=13000 live=1000` for a class with 23 text attributes. The
corrected source-built compiler reports `live=0` for that probe. This remains a
compiler-version gate rather than a VM registry leak, so release checks must
continue to run against the corrected source-built package.

The compiler's drop report explains this behavior: classes above its audited
field bound are conservatively marked `shared`, and no destruction mask is
emitted because shared-object retain/release (the M8 ownership work) is not
complete. Raising that bound experimentally fixes the wide standalone class,
but the VM manager still retains `VmRecord` values because the registry is a
list of shared records; that experiment was reverted as unsafe. The remaining
fix therefore belongs in the compiler's shared-object ownership implementation,
not in registry bookkeeping or a UI workaround.

The Tigr source tree has a narrower, safer ownership fix: a wide class gets a
destruction mask only when its fields are counted text/bytes or a non-array list
of a small class, and indexed pop on an M8 reference list releases the removed
list owner. With a self-built compiler from that tree, the wide-object and
profile-reassignment probes reach `live=0`; removing allocation-heavy list
literals from profile validation reduces the full VM-manager churn probe to
The first self-built run reduced the full VM-manager churn to `live=2000`; the
remaining blocks were temporary lists from the unregister state-membership
expression. Replacing that expression with static comparisons in
`VmManager.unregister` makes the exact 1,000-cycle manager workload reach
`alloc=10004 free=10004 live=0` with the source-built compiler. Those older
`churn_live=8000` and `wide_shape_live=1000` values are retained here as
historical evidence only; the current source-built DaoMaiVM gate and official
27-fixture compiler gate both pass.

The MMIO interpreter still has a known Tigr limitation: bound-method callbacks
can retain a closure for the process lifetime. DaoMaiVM maps its fixed device
set once per process; `Machine.map_mmio` now records successful ranges and
rejects zero-size, overflowing, duplicate, and overlapping remaps before a new
callback can be retained. Dynamic device removal still requires an
ownership-aware callback/unmap API. A direct native probe on the current
source-built compiler gives `tests/test_devices.tg`: `alloc=35 free=29 live=6`.
That small residual is the test/process baseline plus the fixed callback
registration and range guard; it is not treated as proof that callback captures
are reclaimable. The probe is retained as a baseline, while the manager churn
gate separately verifies that VM profile/session allocations do not grow with
tab churn.

The compiler-side root cause is now confirmed in Tigr's
`closure-value-ownership-mem01-2026-12-14.md`: the native destroy walk knows how
to release closure captures, but the ownership classifier does not classify
`TK_FUNC` as owned, so no drop is emitted for the closure value itself. The
documented probe grows linearly (`N=3000` reported `live=9000`; `N=9000`
reported `live=27000`). Fixing this safely requires a compiler-wide ownership
milestone (`TK_FUNC`, reference masks, adapters, self-hosting and cycle policy),
not a local DaoMaiVM change. DaoMaiVM therefore keeps fixed MMIO registrations
and treats dynamic callback factories as unsupported until that compiler gate
lands.

The official Tigr memory gate was re-run from the source-built compiler during
this audit, covering the current M2/M5/M8/M9 fixture set:

```text
SUMMARY programs=27 pass=27 fail=0 known=0
```

Storage profiles keep paths and sizes rather than image bytes. A shared system
image is read-only and each VM owns a separate data path, so opening or cloning
VM tabs does not cache another system image in the UI process.
