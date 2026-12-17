$ErrorActionPreference = "Stop"
$adb = $env:DAOMAIVM_ADB
if ([string]::IsNullOrWhiteSpace($adb)) { $adb = "F:\Android_Build\daomai-adb\adb.exe" }
if (-not (Test-Path -LiteralPath $adb -PathType Leaf)) {
    Write-Output "mcp_windows_adb_live_smoke: SKIP (adb client unavailable)"
    exit 0
}
$deviceLines = @(& $adb devices | Where-Object { $_ -match '^\S+\s+device\s*$' })
if ($LASTEXITCODE -ne 0 -or $deviceLines.Count -eq 0) {
    Write-Output "mcp_windows_adb_live_smoke: SKIP (no online device)"
    exit 0
}
$serial = (($deviceLines[0] -split '\s+')[0])
$worker = Join-Path $PWD "work\daomaivm-android-adb-worker.exe"
$output = Join-Path $PWD "work\daomaivm-mcp-adb-live.exe"
$workspace = Join-Path $PWD "tests\workspace_fixture.json"
& daomai build desktop\android_adb_worker_windows.tg -o $worker --path . --path modules\tigr_adb --path modules\tigr_winsock --target=windows --release
if ($LASTEXITCODE -ne 0) { throw "Android ADB worker build failed: $LASTEXITCODE" }
& daomai build desktop\mcp_windows.tg -o $output --path . --path modules\tigr_adb --path modules\tigr_winsock --path modules\tigr_daomaiui --path modules\tigr_daomaiui\daomaiui\debug\mcp --path modules\tigr_json --path modules\tigr_net --path modules\tigr_win32 --path modules\tigr_process --path modules\tigr_posix --path modules\tigr_system --path modules\tigr_task --path modules\tigr_lock --path modules\tigr_time --path modules\tigr_collections --path modules\tigr_errors --path modules\tigr_codec --path modules\tigr_option --path modules\tigr_result --target=windows
if ($LASTEXITCODE -ne 0) { throw "MCP companion build failed: $LASTEXITCODE" }
$request = '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"adb_device_exec","arguments":{"serial":"' + $serial + '","command":"getprop ro.product.cpu.abi"}}}'
$reply = @($request) | & $output $workspace vm-1
if ($LASTEXITCODE -ne 0 -or ($reply -join "`n") -notmatch 'arm64-v8a|armeabi|x86_64|x86') {
    throw "MCP live ADB execution failed for $serial`: $($reply -join "`n")"
}
Write-Output "mcp_windows_adb_live_smoke: PASS serial=$serial abi=$($reply -join ' ')"
