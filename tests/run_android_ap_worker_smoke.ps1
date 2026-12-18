$ErrorActionPreference = "Stop"
$archiveCandidates = @()
if (-not [string]::IsNullOrWhiteSpace($env:DAOMAIVM_ANDROID_AP_ARCHIVE)) {
    $archiveCandidates += $env:DAOMAIVM_ANDROID_AP_ARCHIVE
}
$archiveCandidates += @(
    "C:\Users\Admin\Downloads\SAMFW.COM_SM-G990E_XXV_G990EXXSIGYI3_fac\AP_G990EXXSIGYI3_G990EXXSIGYI3_MQB100871117_REV01_user_low_ship_MULTI_CERT_meta_OS15.tar",
    "C:\Users\Admin\Downloads\SAMFW.COM_SM-G990E_XXV_G990EXXSIGYI3_fac\AP_G990E_DaoMai_v1.0.70.tar"
)
$archive = $archiveCandidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
if ($null -eq $archive) {
    Write-Output "android_ap_worker_smoke: skipped (AP tar unavailable)"
    exit 0
}
$worker = Join-Path $PWD "work\daomaivm-android-ap-worker.exe"
& daomai build desktop\android_ap_worker_windows.tg --path . --path modules\tigr_fs --path modules\tigr_lz4 --release -o $worker
if ($LASTEXITCODE -ne 0) { throw "Android AP worker build failed: $LASTEXITCODE" }
$kernel = Join-Path $PWD "work\ap-worker-kernel.bin"
$initrd = Join-Path $PWD "work\ap-worker-initrd.img"
$vendor = Join-Path $PWD "work\ap-worker-vendor-ramdisk.img"
$dtb = Join-Path $PWD "work\ap-worker-vendor.dtb"
$temp = Join-Path $PWD "work\ap-worker-temp"
try {
    & $worker $archive $kernel $initrd $vendor $dtb $temp
    if ($LASTEXITCODE -ne 0) { throw "Android AP worker exited with $LASTEXITCODE" }
    foreach ($path in @($kernel, $initrd, $vendor, $dtb)) {
        if (-not (Test-Path -LiteralPath $path)) { throw "AP worker output missing: $path" }
    }
    Write-Host "android_ap_worker_smoke: PASS"
} finally {
    foreach ($path in @($kernel, $initrd, $vendor, $dtb, "$temp-boot.img.lz4", "$temp-vendor_boot.img.lz4", "$temp-boot.img", "$temp-vendor_boot.img")) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
}
