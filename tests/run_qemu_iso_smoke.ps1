$ErrorActionPreference = "Stop"
$qemu = "C:\Program Files\qemu\qemu-system-x86_64.exe"
$iso = Join-Path $PWD "work\alpine-virt-3.25.1-x86_64.iso"
$socket = Join-Path $PWD "work\alpine-iso.qmp"
$serial = Join-Path $PWD "work\alpine-serial.log"
if (-not (Test-Path $qemu)) { throw "QEMU was not found: $qemu" }
if (-not (Test-Path $iso)) { throw "Alpine ISO was not found: $iso" }
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
if (Test-Path $serial) { Remove-Item -LiteralPath $serial -Force }
$qemuArgs = @(
    "-nodefaults", "-machine", "q35", "-m", "256", "-smp", "1",
    "-accel", "tcg", "-display", "none", "-no-reboot", "-cdrom", $iso,
    "-boot", "once=d", "-nic", "none", "-serial", "file:$serial",
    "-qmp", "unix:work/alpine-iso.qmp,server=on,wait=off"
)
$process = Start-Process -FilePath $qemu -ArgumentList $qemuArgs -PassThru -WindowStyle Hidden
try {
    $ready = $false
    for ($i = 0; $i -lt 100; $i++) {
        if (Test-Path $socket) { $ready = $true; break }
        Start-Sleep -Milliseconds 100
    }
    if (-not $ready) { throw "QMP socket was not created" }
    Start-Sleep -Seconds 5
    if ($process.HasExited) { throw "QEMU exited before ISO smoke check: $($process.ExitCode)" }
    & daomai run --path . tests/qemu_iso_integration.tg
    if ($LASTEXITCODE -ne 0) { throw "ISO QMP test failed: $LASTEXITCODE" }
} finally {
    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    Start-Sleep -Milliseconds 200
    if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
}
