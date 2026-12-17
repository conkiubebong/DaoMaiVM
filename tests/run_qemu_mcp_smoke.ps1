$ErrorActionPreference = "Stop"
$socket = Join-Path $PWD "work\mcp-live.qmp"
$serial = Join-Path $PWD "work\mcp-live.serial"
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
if (Test-Path $serial) { Remove-Item -LiteralPath $serial -Force }
& daomai run --path . tests/qemu_mcp_integration.tg
if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM MCP QEMU smoke failed: $LASTEXITCODE" }
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
if (Test-Path $serial) { Remove-Item -LiteralPath $serial -Force }
