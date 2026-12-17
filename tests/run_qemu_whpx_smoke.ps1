$ErrorActionPreference = "Stop"
$socket = Join-Path $PWD "work\whpx-integration.qmp"
if (Test-Path -LiteralPath $socket) { Remove-Item -LiteralPath $socket -Force }
& daomai run --path . tests/qemu_whpx_integration.tg
if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM WHPX integration failed: $LASTEXITCODE" }
if (Test-Path -LiteralPath $socket) { Remove-Item -LiteralPath $socket -Force }
