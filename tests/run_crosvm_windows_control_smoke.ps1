$ErrorActionPreference = "Stop"

$binary = Join-Path $PWD "work\research\crosvm-target-win-gpu\release\crosvm.exe"
$kernel = Join-Path $PWD "work\research\alpine-boot\vmlinuz-virt"
$initrd = Join-Path $PWD "work\research\alpine-boot\initramfs-virt"
$pipe = "\\.\pipe\daomaivm-control-smoke"
$serial = Join-Path $PWD "work\research\crosvm-control-serial.log"
$stdout = Join-Path $PWD "work\research\crosvm-control-stdout.log"
$stderr = Join-Path $PWD "work\research\crosvm-control-stderr.log"

if (-not (Test-Path -LiteralPath $binary) -or
    -not (Test-Path -LiteralPath $kernel) -or
    -not (Test-Path -LiteralPath $initrd)) {
    Write-Output "crosvm_windows_control_smoke: skipped (native artifacts unavailable)"
    exit 0
}

Remove-Item -LiteralPath $serial,$stdout,$stderr -Force -ErrorAction SilentlyContinue
$arguments = @(
    "--no-syslog", "run", "--hypervisor", "whpx",
    "--mem", "size=256", "--cpus", "num-cores=1", "--initrd", $initrd,
    "--socket", $pipe,
    "--serial", ("type=file,path=" + $serial),
    "--params", "console=ttyS0", $kernel
)
$process = Start-Process -FilePath $binary -ArgumentList $arguments -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $stdout -RedirectStandardError $stderr
try {
    Start-Sleep -Seconds 3
    $process.Refresh()
    if ($process.HasExited) {
        throw "native process exited before control request"
    }
    # The native control endpoint is created asynchronously after the process
    # starts. Retry the typed stop request while the child is alive so a slow
    # WHPX/Windows scheduler does not turn endpoint readiness into a false
    # negative. A non-zero result after the bounded deadline remains a real
    # failure.
    $stopDeadline = [DateTime]::UtcNow.AddSeconds(8)
    $stopExit = 1
    do {
        & $binary stop $pipe | Out-Null
        $stopExit = $LASTEXITCODE
        if ($stopExit -eq 0) { break }
        $process.Refresh()
        if ($process.HasExited) { throw "native process exited before control request" }
        Start-Sleep -Milliseconds 200
    } while ([DateTime]::UtcNow -lt $stopDeadline)
    if ($stopExit -ne 0) {
        throw "native stop command failed with $stopExit"
    }
    # WHPX teardown stops vCPUs, IME and irq workers in sequence. Keep this
    # bounded, but allow the native process to reap after the control server
    # has acknowledged stop on slower Windows hosts.
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    do {
        Start-Sleep -Milliseconds 100
        $process.Refresh()
    } while (-not $process.HasExited -and [DateTime]::UtcNow -lt $deadline)
    if (-not $process.HasExited) {
        throw "native process did not exit after control stop"
    }
    $process.WaitForExit()
    $exit = [int]$process.ExitCode
    if ($exit -ne 0) {
        throw "native process exit code was $exit"
    }
    if (-not (Test-Path -LiteralPath $serial)) {
        throw "native process did not create serial output"
    }
    Write-Output ("crosvm_windows_control_smoke: PASS serial_bytes=" + (Get-Item -LiteralPath $serial).Length)
} finally {
    $process.Refresh()
    if (-not $process.HasExited) {
        Stop-Process -Id $process.Id -Force
        $process.WaitForExit()
    }
}
