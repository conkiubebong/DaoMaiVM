$ErrorActionPreference = "Stop"
$qemu = "C:\Program Files\qemu\qemu-system-x86_64.exe"
$socket = Join-Path $PWD "work\qemu-runtime.qmp"
if (-not (Test-Path $qemu)) { throw "QEMU was not found: $qemu" }
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
$qemuArgs = @(
    "-nodefaults", "-machine", "q35", "-m", "128", "-smp", "1",
    "-accel", "tcg", "-display", "none", "-S",
    "-qmp", "unix:work/qemu-runtime.qmp,server=on,wait=off"
)
$process = Start-Process -FilePath $qemu -ArgumentList $qemuArgs -PassThru -WindowStyle Hidden
try {
    $ready = $false
    for ($i = 0; $i -lt 100; $i++) {
        if (Test-Path $socket) { $ready = $true; break }
        Start-Sleep -Milliseconds 100
    }
    if (-not $ready) { throw "QMP socket was not created" }
    & daomai run --path . tests/qemu_runtime_integration.tg
    if ($LASTEXITCODE -ne 0) { throw "QMP runtime test failed: $LASTEXITCODE" }
} finally {
    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    Start-Sleep -Milliseconds 200
    if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
}
