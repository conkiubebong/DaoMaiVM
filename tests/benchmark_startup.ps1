param(
    [string]$Daomai = "daomai"
)

$ErrorActionPreference = "Stop"

$exe = Join-Path $PWD "work\daomaivm-mcp.exe"
New-Item -ItemType Directory -Path (Split-Path -Parent $exe) -Force | Out-Null
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
    & $Daomai build desktop\mcp_windows.tg -o $exe --path . `
        --path modules\tigr_adb --path modules\tigr_winsock `
        --path modules\tigr_daomaiui --path modules\tigr_daomaiui\daomaiui\debug\mcp `
        --path modules\tigr_json --path modules\tigr_net --path modules\tigr_win32 `
        --path modules\tigr_process --path modules\tigr_posix --path modules\tigr_system `
        --path modules\tigr_task --path modules\tigr_lock --path modules\tigr_time `
        --path modules\tigr_collections --path modules\tigr_errors --path modules\tigr_codec `
        --path modules\tigr_option --path modules\tigr_result --target=windows --release
    if ($LASTEXITCODE -ne 0) { throw "MCP companion build failed: $LASTEXITCODE" }
}
$durations = @()
for ($i = 0; $i -lt 5; $i++) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $reply = @('{"jsonrpc":"2.0","id":1,"method":"ping"}') | & $exe tests\workspace_fixture.json vm-1
    $sw.Stop()
    if ($LASTEXITCODE -ne 0 -or ($reply -notmatch '"id":1')) { throw "startup probe failed" }
    $durations += $sw.Elapsed.TotalMilliseconds
}
$average = ($durations | Measure-Object -Average).Average
$size = (Get-Item -LiteralPath $exe).Length
Write-Host ("startup_benchmark: runs=5 average_ms={0:N2} min_ms={1:N2} max_ms={2:N2} binary_bytes={3}" -f $average, ($durations | Measure-Object -Minimum).Minimum, ($durations | Measure-Object -Maximum).Maximum, $size)
