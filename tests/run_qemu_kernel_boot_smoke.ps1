$ErrorActionPreference = "Stop"
$qemu = "C:\Program Files\qemu\qemu-system-x86_64.exe"
$kernel = Join-Path $PWD "work\research\alpine-boot\vmlinuz-virt"
$initrd = Join-Path $PWD "work\research\alpine-boot\initramfs-virt"
$serial = Join-Path $PWD "work\qemu-kernel-serial.log"
$stderr = Join-Path $PWD "work\qemu-kernel-stderr.log"
if (-not (Test-Path -LiteralPath $qemu)) { throw "QEMU was not found: $qemu" }
if (-not (Test-Path -LiteralPath $kernel) -or -not (Test-Path -LiteralPath $initrd)) {
    throw "Alpine kernel/initramfs artifacts are unavailable"
}
Remove-Item -LiteralPath $serial -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $stderr -Force -ErrorAction SilentlyContinue
$qemuArgs = @(
    "-nodefaults", "-machine", "q35", "-m", "256", "-smp", "1",
    "-accel", "tcg", "-display", "none", "-no-reboot", "-nic", "none",
    "-kernel", $kernel, "-initrd", $initrd,
    "-append", "console=ttyS0",
    "-serial", "file:$serial"
)
$process = Start-Process -FilePath $qemu -ArgumentList $qemuArgs -PassThru -WindowStyle Hidden -RedirectStandardError $stderr
try {
    Start-Sleep -Seconds 8
    if (-not (Test-Path -LiteralPath $serial)) {
        $errorText = if (Test-Path -LiteralPath $stderr) { Get-Content -LiteralPath $stderr -Raw } else { "" }
        throw "QEMU did not create the serial log (exited=$($process.HasExited), code=$($process.ExitCode), stderr=$errorText)"
    }
    & daomai run --path . tests/qemu_kernel_boot_integration.tg
    if ($LASTEXITCODE -ne 0) { throw "QEMU kernel boot marker test failed: $LASTEXITCODE" }
} finally {
    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    Start-Sleep -Milliseconds 200
    if (Test-Path -LiteralPath $serial) { Remove-Item -LiteralPath $serial -Force }
    if (Test-Path -LiteralPath $stderr) { Remove-Item -LiteralPath $stderr -Force }
}
Write-Output "qemu_kernel_boot_smoke: PASS kernel/initrd/serial-marker/stop"
