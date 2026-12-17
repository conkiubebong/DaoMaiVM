$ErrorActionPreference = "Stop"
$qemu = "C:\Program Files\qemu\qemu-system-x86_64.exe"
$socket = Join-Path $PWD "work\whpx-probe.qmp"
$errorLog = Join-Path $PWD "work\whpx-probe.stderr.log"
if (-not (Test-Path -LiteralPath $qemu)) { Write-Host "qemu_whpx_probe: SKIP qemu unavailable"; exit 0 }
if (Test-Path -LiteralPath $socket) { Remove-Item -LiteralPath $socket -Force }
if (Test-Path -LiteralPath $errorLog) { Remove-Item -LiteralPath $errorLog -Force }
$args = @("-nodefaults", "-machine", "q35", "-m", "128", "-smp", "1",
         "-accel", "whpx", "-display", "none", "-S",
         "-qmp", "unix:work/whpx-probe.qmp,server=on,wait=off")
$process = Start-Process -FilePath $qemu -ArgumentList $args -PassThru -WindowStyle Hidden -RedirectStandardError $errorLog
try {
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        if (Test-Path -LiteralPath $socket) { $ready = $true; break }
        if ($process.HasExited) { break }
        Start-Sleep -Milliseconds 100
    }
    if ($ready -and -not $process.HasExited) {
        Write-Host "qemu_whpx_probe: PASS runtime WHPX launch"
    } else {
        $detail = if (Test-Path -LiteralPath $errorLog) { (Get-Content -LiteralPath $errorLog -Raw).Trim() } else { "no diagnostic" }
        Write-Host ("qemu_whpx_probe: SKIP unavailable: " + $detail)
    }
} finally {
    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    Start-Sleep -Milliseconds 500
    if (Test-Path -LiteralPath $socket) { Remove-Item -LiteralPath $socket -Force }
    if (Test-Path -LiteralPath $errorLog) {
        Remove-Item -LiteralPath $errorLog -Force -ErrorAction SilentlyContinue
    }
}
