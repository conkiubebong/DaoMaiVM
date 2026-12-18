$ErrorActionPreference = "Stop"

$qemu = $env:DAOMAIVM_COMPATIBILITY_AARCH64
if ([string]::IsNullOrWhiteSpace($qemu)) { $qemu = "C:\Program Files\qemu\qemu-system-aarch64.exe" }
$image = $env:DAOMAIVM_SAMSUNG_SUPER_RAW
if ([string]::IsNullOrWhiteSpace($image)) { $image = "F:\Android_Build\images\sm-g990e-super.raw.img" }
$kernel = $env:DAOMAIVM_SAMSUNG_KERNEL
if ([string]::IsNullOrWhiteSpace($kernel)) { $kernel = "F:\Android_Build\images\sm-g990e-kernel.bin" }
$initrd = $env:DAOMAIVM_SAMSUNG_INITRD
if ([string]::IsNullOrWhiteSpace($initrd)) { $initrd = "F:\Android_Build\images\sm-g990e-initrd.img" }
$vendorRamdisk = $env:DAOMAIVM_SAMSUNG_VENDOR_RAMDISK
if ([string]::IsNullOrWhiteSpace($vendorRamdisk)) { $vendorRamdisk = "F:\Android_Build\images\sm-g990e-vendor-ramdisk.img" }
$dtb = $env:DAOMAIVM_SAMSUNG_DTB
if ([string]::IsNullOrWhiteSpace($dtb)) { $dtb = "" }
$log = Join-Path $PWD "work\samsung-arm64-first-stage-serial.log"
$stderr = Join-Path $PWD "work\samsung-arm64-first-stage-stderr.log"

foreach ($path in @($qemu, $image, $kernel, $initrd, $vendorRamdisk)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Output "samsung_arm64_first_stage_probe: SKIP (missing $path)"
        exit 0
    }
}

$merged = Join-Path $PWD "work\samsung-arm64-merged-ramdisk.img"
Remove-Item -LiteralPath $merged,$log,$stderr -Force -ErrorAction SilentlyContinue
$out = [IO.File]::Open($merged, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::Read)
try {
    foreach ($source in @($vendorRamdisk, $initrd)) {
        $input = [IO.File]::OpenRead($source)
        try { $input.CopyTo($out) } finally { $input.Dispose() }
    }
} finally { $out.Dispose() }

$append = "console=ttyAMA0,115200 androidboot.hardware=ranchu androidboot.zygote=zygote64 androidboot.qemu=1 androidboot.verifiedbootstate=orange androidboot.boot_devices=a003600.virtio_mmio androidboot.flash.locked=0 androidboot.force_normal_boot=1"
$args = @(
    "-name", "daomaivm-samsung-first-stage",
    "-machine", "virt,gic-version=3", "-cpu", "cortex-a57",
    "-m", "2048", "-smp", "2", "-nodefaults", "-accel", "tcg",
    "-kernel", $kernel, "-initrd", $merged,
    "-append", ('"' + $append + '"'),
    "-drive", "file=$image,if=none,id=android_system,format=raw,readonly=on",
    "-device", "virtio-blk-device,bus=virtio-mmio-bus.27,drive=android_system",
    "-serial", "file:$log", "-display", "none", "-no-reboot", "-no-shutdown", "-nic", "none"
)
if ($dtb -ne "") { $args += @("-dtb", $dtb) }
$process = Start-Process -FilePath $qemu -ArgumentList $args -PassThru -WindowStyle Hidden -RedirectStandardError $stderr
try {
    Start-Sleep -Seconds 45
    $alive = -not $process.HasExited
    if ($alive) { Stop-Process -Id $process.Id -Force }
    if (-not (Test-Path -LiteralPath $log)) {
        Write-Output "samsung_arm64_first_stage_probe: no_serial_board_mismatch"
        exit 0
    }
    $serial = Get-Content -LiteralPath $log -Raw
    if ($serial.Length -eq 0) {
        Write-Output "samsung_arm64_first_stage_probe: no_serial_board_mismatch log=$log"
        exit 0
    }
    $firstStage = $serial.Contains("first stage") -or $serial.Contains("zygote-start")
    $bootControl = $serial.Contains("IBootControl/default") -or $serial.Contains("Error getting bootctrl")
    $status = if ($bootControl) { "first_stage_only_bootcontrol_failure" } elseif ($firstStage) { "first_stage_observed" } else { "kernel_serial_observed" }
    Write-Output "samsung_arm64_first_stage_probe: $status log=$log"
} finally {
    if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $stderr) {
        if (Test-Path -LiteralPath $log) {
            Remove-Item -LiteralPath $stderr -Force -ErrorAction SilentlyContinue
        } else {
            Write-Output "samsung_arm64_first_stage_probe: stderr=$stderr"
        }
    }
}
