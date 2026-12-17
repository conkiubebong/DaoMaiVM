$ErrorActionPreference = "Stop"
foreach ($socket in @("work\x86.qmp", "work\arm64.qmp", "work\armv7.qmp", "work\riscv32.qmp", "work\riscv64.qmp", "work\mips.qmp", "work\mips64.qmp", "work\ppc64.qmp", "work\sparc64.qmp")) {
    if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
}
& daomai run --path . tests/qemu_arch_integration.tg
if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM architecture smoke failed: $LASTEXITCODE" }
foreach ($socket in @("work\x86.qmp", "work\arm64.qmp", "work\armv7.qmp", "work\riscv32.qmp", "work\riscv64.qmp", "work\mips.qmp", "work\mips64.qmp", "work\ppc64.qmp", "work\sparc64.qmp")) {
    if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
}
