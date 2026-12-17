$ErrorActionPreference = "Stop"
$iso = Join-Path $PWD "work\alpine-virt-3.25.1-x86_64.iso"
if (-not (Test-Path $iso)) { throw "Alpine ISO was not found: $iso" }
$socket = Join-Path $PWD "work\alpine-profile.qmp"
$serial = Join-Path $PWD "work\alpine-profile.serial"
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
if (Test-Path $serial) { Remove-Item -LiteralPath $serial -Force }
& daomai run --path . tests/qemu_profile_integration.tg
if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM QEMU profile smoke failed: $LASTEXITCODE" }
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
