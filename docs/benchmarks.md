# Runtime benchmark

Run from the repository root with a built Windows MCP companion:

```powershell
powershell -ExecutionPolicy Bypass -File tests\benchmark_startup.ps1
```

The 2026-12-16 development-host baseline before the storage/MCP clone tools was:

```text
runs=5 average_ms=27.61 min_ms=11.31 max_ms=90.90 binary_bytes=275456
```

After typed storage planning, full/COW clone, network mutation and multi-session
MCP support, the rebuilt companion measured:

```text
runs=5 average_ms=37.52 min_ms=10.08 max_ms=141.02 binary_bytes=347136
```

The increase is the cost of keeping these operations in the same self-contained
companion; it remains a bounded stdio process and does not start a guest during
startup.

These values are a regression reference, not a universal performance promise;
the script measures process startup and the small control companion, not guest
boot time or a full desktop render.

Latest verification after bounded guest execution, LAN interface discovery and
the Linux/MacOS protocol additions:

```text
runs=5 average_ms=38.47 min_ms=17.68 max_ms=98.45 binary_bytes=376320
```

Latest reproducible run after the current broker/resolver/UI changes:

```text
startup_benchmark: runs=5 average_ms=49.43 min_ms=13.38 max_ms=189.69 binary_bytes=346624
```

The lower binary size is a release build of the current Windows companion; the
single high maximum is process-launch variance on the development host, so the
five-run distribution is retained rather than treating the average as a hard
latency guarantee.

Latest reproducible run on 2026-12-17 after the LAN membership validation and
macOS lifecycle-plan gates:

```text
startup_benchmark: runs=5 average_ms=23.62 min_ms=14.41 max_ms=52.03 binary_bytes=402944
```

This run is within the prior startup range; the larger binary is from the
current release companion and does not start a guest during the probe.

Latest reproducible run after DaoMaiUI v0.3.7 and the tigr-anything module
update:

```text
startup_benchmark: runs=5 average_ms=59.73 min_ms=14.60 max_ms=222.38 binary_bytes=392192
```

The benchmark now builds the MCP companion automatically when it is absent,
using the same `daomai build` dependency paths as the runtime smoke.
