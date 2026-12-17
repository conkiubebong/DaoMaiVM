$ErrorActionPreference = "Stop"
$adb = $env:DAOMAIVM_ADB
if ([string]::IsNullOrWhiteSpace($adb)) { $adb = "F:\Android_Build\daomai-adb\adb.exe" }
if (-not (Test-Path -LiteralPath $adb -PathType Leaf)) {
    Write-Output "android_adb_live_smoke: SKIP (adb client unavailable: $adb)"
    exit 0
}
$deviceLines = @(& $adb devices | Where-Object { $_ -match '^\S+\s+device\s*$' })
if ($LASTEXITCODE -ne 0 -or $deviceLines.Count -eq 0) {
    Write-Output "android_adb_live_smoke: SKIP (no online device)"
    exit 0
}
$serial = (($deviceLines[0] -split '\s+')[0])
$worker = Join-Path $PWD "work\daomaivm-android-adb-worker.exe"
& daomai build desktop\android_adb_worker_windows.tg --path . --path modules\tigr_adb --path modules\tigr_winsock --target=windows --release -o $worker
if ($LASTEXITCODE -ne 0) { throw "Android ADB worker build failed: $LASTEXITCODE" }
$output = @(& $worker $serial "getprop ro.product.cpu.abi" 5037 2>&1)
if ($LASTEXITCODE -ne 0 -or ($output -join "`n") -notmatch 'arm64-v8a|armeabi|x86_64|x86') {
    $detail = $output -join "`n"
    throw ("live ADB worker failed for {0}: {1}" -f $serial, $detail)
}
Write-Output "android_adb_live_smoke: PASS serial=$serial abi=$($output -join ' ')"
