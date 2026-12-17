$ErrorActionPreference = "Stop"

$binary = Join-Path $PWD "work\research\crosvm-target-win-gpu\release\crosvm.exe"
$kernel = Join-Path $PWD "work\research\alpine-boot\vmlinuz-virt"
$initrd = Join-Path $PWD "work\research\alpine-boot\initramfs-virt"
$serial = Join-Path $PWD "work\research\crosvm-alpine-serial.log"
$stdout = Join-Path $PWD "work\research\crosvm-alpine-stdout.log"
$stderr = Join-Path $PWD "work\research\crosvm-alpine-stderr.log"

if (-not (Test-Path -LiteralPath $binary) -or
    -not (Test-Path -LiteralPath $kernel) -or
    -not (Test-Path -LiteralPath $initrd)) {
    Write-Output "crosvm_windows_live_smoke: skipped (binary or Alpine boot artifacts unavailable)"
    exit 0
}

Remove-Item -LiteralPath $serial -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $stdout -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $stderr -Force -ErrorAction SilentlyContinue
$arguments = @(
    "--no-syslog", "run", "--hypervisor", "whpx",
    "--mem", "size=256", "--cpus", "num-cores=1", "--initrd", $initrd,
    "--serial", ("type=file,path=" + $serial),
    "--params", "console=ttyS0", $kernel
)
$process = Start-Process -FilePath $binary -ArgumentList $arguments -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $stdout -RedirectStandardError $stderr
try {
    Start-Sleep -Seconds 12
    $process.Refresh()
    if (-not $process.HasExited) {
        Write-Output "crosvm_windows_live_smoke: PASS WHPX process remained alive for 12s"
    } else {
        $process.WaitForExit()
        $exit = [int]$process.ExitCode
        if ($exit -eq 0) {
        $errorText = if (Test-Path -LiteralPath $stderr) { Get-Content -LiteralPath $stderr -Raw } else { "" }
        if ($errorText -notmatch "Creating Whpx" -or $errorText -notmatch "Loaded bzImage") {
            throw "crosvm exited cleanly without WHPX/kernel evidence: $errorText"
        }
        Write-Output "crosvm_windows_live_smoke: PASS WHPX/kernel clean exit"
        } else {
        $errorText = if (Test-Path -LiteralPath $stderr) { Get-Content -LiteralPath $stderr -Raw } else { "" }
        $outputText = if (Test-Path -LiteralPath $stdout) { Get-Content -LiteralPath $stdout -Raw } else { "" }
        throw "crosvm exited before the 12-second lifecycle window (exit=$exit); stderr=$errorText; stdout=$outputText"
        }
    }
} finally {
    $process.Refresh()
    if (-not $process.HasExited) {
        Stop-Process -Id $process.Id -Force
        $process.WaitForExit()
    }
}

if (-not (Test-Path -LiteralPath $serial)) {
    throw "crosvm did not create the serial log"
}
$serialBytes = (Get-Item -LiteralPath $serial).Length
Write-Output ("crosvm_windows_live_smoke: serial_bytes=" + $serialBytes)
