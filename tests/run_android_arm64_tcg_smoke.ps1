$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$qemu = if ([string]::IsNullOrWhiteSpace($env:DAOMAIVM_QEMU_AARCH64)) {
    "C:\Program Files\qemu\qemu-system-aarch64.exe"
} else { $env:DAOMAIVM_QEMU_AARCH64 }
$imageDir = if ([string]::IsNullOrWhiteSpace($env:DAOMAIVM_ANDROID_ARM64_IMAGE_DIR)) {
    "F:\Android_Build\system-images\android-34\google_apis\arm64-v8a"
} else { $env:DAOMAIVM_ANDROID_ARM64_IMAGE_DIR }
$kernel = Join-Path $imageDir "kernel-ranchu"
$ramdisk = Join-Path $imageDir "ramdisk.img"
$system = Join-Path $imageDir "system.img"
$vendor = Join-Path $imageDir "vendor.img"
$data = Join-Path $root "work\android-arm64-tcg-data.img"
$serial = Join-Path $root "work\android-arm64-tcg-serial.log"
$stderr = Join-Path $root "work\android-arm64-tcg-stderr.log"
$append = "console=ttyAMA0,115200 androidboot.hardware=ranchu androidboot.zygote=zygote64 androidboot.qemu=1 androidboot.qemu.gles=0 androidboot.qemu.vulkan=0 androidboot.verifiedbootstate=orange androidboot.boot_devices=a003600.virtio_mmio androidboot.flash.locked=0 androidboot.force_normal_boot=1"

foreach ($path in @($qemu, $kernel, $ramdisk, $system, $vendor)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Output "android_arm64_tcg_smoke: SKIP (missing $path)"
        exit 0
    }
}
foreach ($path in @($data, $serial, $stderr)) {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
}
$stream = [IO.File]::Open($data, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
$stream.SetLength(2147483648)
$stream.Dispose()
$args = @(
    "-name", "daomaivm-android-arm64-tcg", "-machine", "virt,gic-version=3",
    "-cpu", "cortex-a57", "-accel", "tcg", "-m", "2048", "-smp", "2",
    "-nodefaults", "-display", "none", "-monitor", "none", "-no-reboot",
    "-nic", "none", "-kernel", $kernel, "-initrd", $ramdisk,
    "-append", ('"' + $append + '"'),
    "-drive", ("file=" + $system + ",if=none,id=android_system,format=raw,readonly=on"),
    "-device", "virtio-blk-device,bus=virtio-mmio-bus.27,drive=android_system",
    "-drive", ("file=" + $vendor + ",if=none,id=android_vendor,format=raw,readonly=on"),
    "-device", "virtio-blk-device,bus=virtio-mmio-bus.28,drive=android_vendor",
    "-drive", ("file=" + $data + ",if=none,id=android_data,format=raw"),
    "-device", "virtio-blk-device,bus=virtio-mmio-bus.29,drive=android_data",
    "-serial", ("file:" + $serial)
)
$process = Start-Process -FilePath $qemu -ArgumentList $args -RedirectStandardError $stderr -PassThru -WindowStyle Hidden
$passed = $false
try {
    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline -and -not (Test-Path -LiteralPath $serial)) {
        if ($process.HasExited) { break }
        Start-Sleep -Seconds 2
    }
    Start-Sleep -Seconds 5
    & daomai run --path . tests\android_arm64_tcg_integration.tg
    if ($LASTEXITCODE -ne 0) { throw "ARM64 TCG integration assertion failed: $LASTEXITCODE" }
    Write-Output "android_arm64_tcg_smoke: PASS kernel/first-stage evidence under TCG"
    $passed = $true
} finally {
    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 300
    if (-not $passed) {
        Write-Output "android_arm64_tcg_smoke: retained diagnostics under work\\android-arm64-tcg-*.log"
    }
    foreach ($path in @($data, $serial, $stderr)) {
        if ($passed -and (Test-Path -LiteralPath $path)) { Remove-Item -LiteralPath $path -Force }
    }
}
