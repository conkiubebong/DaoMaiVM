$ErrorActionPreference = "Stop"
$Daomai = "daomai"
$workspaceCompiler = Join-Path (Split-Path (Get-Location) -Parent) "Tigr\work\daomai-feature-compiler.exe"
if (Test-Path -LiteralPath $workspaceCompiler -PathType Leaf) { $Daomai = $workspaceCompiler }
$ui = Join-Path $PWD "work\daomaivm-ui-mcp-smoke.exe"
$inspector = Join-Path $PWD "work\daomaiui-mcp.exe"
$nativeMcp = Join-Path $PWD "work\daomaiui-native-mcp-screenshot.exe"
$mcpImage = Join-Path $PWD "work\ui-mcp-image.smoke.img"
& $Daomai build --manifest-path tigr.toml --features ui-debug --path . --path modules\tigr_daomaiui --path modules\tigr_json --path modules\tigr_net --path modules\tigr_fs --path modules\tigr_win32 --release -o $ui
if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM UI build failed: $LASTEXITCODE" }
& $Daomai build desktop/android_ap_worker_windows.tg --path . --path modules\tigr_fs --path modules\tigr_lz4 --release -o $inspector.Replace("daomaiui-mcp.exe", "daomaivm-android-ap-worker.exe")
if ($LASTEXITCODE -ne 0) { throw "Android AP worker build failed: $LASTEXITCODE" }
& $Daomai build desktop\daomaivm_daomaiui_mcp.tg --path . --path modules\tigr_daomaiui --path modules\tigr_json --path modules\tigr_net --release -o $inspector
if ($LASTEXITCODE -ne 0) { throw "DaoMaiUI MCP build failed: $LASTEXITCODE" }
& $Daomai build modules\tigr_daomaiui\daomaiui\debug\mcp\main.tg --path modules\tigr_daomaiui --path modules\tigr_json --path modules\tigr_net --release -o $nativeMcp
if ($LASTEXITCODE -ne 0) { throw "native DaoMaiUI MCP build failed: $LASTEXITCODE" }
$process = Start-Process -FilePath $ui -PassThru
try {
    $health = $null
    for ($i = 0; $i -lt 100 -and $null -eq $health; $i++) {
        Start-Sleep -Milliseconds 100
        try { $health = Invoke-WebRequest -UseBasicParsing -Headers @{ Authorization = "Bearer daomaivm-ui" } -Uri "http://127.0.0.1:8765/health" -TimeoutSec 1 } catch { }
    }
    if ($null -eq $health -or $health.StatusCode -ne 200 -or $health.Content -notmatch '"ok":true') { throw "DaoMaiUI inspector health check failed" }
    Start-Sleep -Milliseconds 300
    [IO.File]::WriteAllBytes($mcpImage, [byte[]](0..255))
    $openImageObject = @{ jsonrpc = "2.0"; id = 20; method = "tools/call"; params = @{ name = "ui_action"; arguments = @{ action = "open_image:" + [IO.Path]::GetFullPath($mcpImage) } } }
    $openImageRequest = $openImageObject | ConvertTo-Json -Compress -Depth 8
    $openImageReply = @()
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        $openImageReply = @($openImageRequest) | & $inspector 8765 daomaiivm-ui
        if (($openImageReply -join "`n") -match 'accepted.*true') { break }
        Start-Sleep -Milliseconds 100
    }
    if (($openImageReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP open_image action was not accepted: $($openImageReply -join '`n')" }
    $snapshot = Invoke-WebRequest -UseBasicParsing -Headers @{ Authorization = "Bearer daomaivm-ui" } -Uri "http://127.0.0.1:8765/snapshot" -TimeoutSec 2
    if ($snapshot.StatusCode -ne 200 -or $snapshot.Content -notmatch 'DaoMaiVM' -or $snapshot.Content -notmatch 'Manager') { throw "DaoMaiUI snapshot did not expose the rendered manager" }
    $screenshot = Invoke-WebRequest -UseBasicParsing -Headers @{ Authorization = "Bearer daomaivm-ui" } -Uri "http://127.0.0.1:8765/screenshot?x=0&y=0&w=64&h=64" -TimeoutSec 2
    $screenshotText = [Text.Encoding]::ASCII.GetString([byte[]]$screenshot.Content)
    if ($screenshot.StatusCode -ne 200 -or $screenshotText -notmatch '^P3\s+64 64\s+255') { throw ("DaoMaiUI native screenshot endpoint did not return the bounded PPM frame: status=" + $screenshot.StatusCode + " prefix=" + $screenshotText.Substring(0, [Math]::Min(120, $screenshotText.Length))) }
    $nativeScreenshotRequest = '{"jsonrpc":"2.0","id":15,"method":"tools/call","params":{"name":"ui.screenshot","arguments":{"x":0,"y":0,"w":32,"h":32}}}'
    $nativeScreenshotReply = @($nativeScreenshotRequest) | & $nativeMcp 8765 daomaivm-ui
    $nativeScreenshotRpc = ($nativeScreenshotReply -join "`n") | ConvertFrom-Json
    $nativeScreenshotText = $nativeScreenshotRpc.result.content[0].text
    if ($nativeScreenshotText -notmatch '^P3\r?\n32 32\r?\n255') { throw "native DaoMaiUI MCP ui.screenshot did not return the bounded PPM frame" }
    $toolsRequest = '{"jsonrpc":"2.0","id":3,"method":"tools/list"}'
    $toolsReply = @($toolsRequest) | & $inspector 8765 daomaivm-ui
    if (($toolsReply -join "`n") -notmatch 'ui_events' -or ($toolsReply -join "`n") -notmatch 'ui_input' -or ($toolsReply -join "`n") -notmatch 'pause/resume/reset' -or ($toolsReply -join "`n") -notmatch 'network mode' -or ($toolsReply -join "`n") -notmatch 'clone' -or ($toolsReply -join "`n") -notmatch 'port forwards' -or ($toolsReply -join "`n") -notmatch 'open_image') { throw "DaoMaiUI MCP tool description did not expose manager actions, image import, input replay or event reader" }
    $eventsRequest = '{"jsonrpc":"2.0","id":13,"method":"tools/call","params":{"name":"ui_events","arguments":{}}}'
    $eventsReply = @($eventsRequest) | & $inspector 8765 daomaivm-ui
    $eventsRpc = ($eventsReply -join "`n") | ConvertFrom-Json
    if ($null -eq $eventsRpc.result -or $eventsRpc.result.content.Count -lt 1) { throw "DaoMaiUI MCP ui_events returned an invalid JSON-RPC result" }
    $eventsPayload = $eventsRpc.result.content[0].text | ConvertFrom-Json
    if ($null -eq $eventsPayload.events -or $null -eq $eventsPayload.secondary -or $null -eq $eventsPayload.frame) { throw "DaoMaiUI MCP ui_events returned an invalid event payload" }
    $pickRequest = '{"jsonrpc":"2.0","id":12,"method":"tools/call","params":{"name":"ui_pick","arguments":{"x":20,"y":20}}}'
    $pickReply = @($pickRequest) | & $inspector 8765 daomaivm-ui
    if (($pickReply -join "`n") -notmatch 'x.*20.*y.*20') { throw "DaoMaiUI MCP ui_pick did not return coordinates: $($pickReply -join '`n')" }
    $androidApRequest = '{"jsonrpc":"2.0","id":11,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"extract_nearby_android_ap"}}}'
    $androidApReply = @($androidApRequest) | & $inspector 8765 daomaivm-ui
    if (($androidApReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP nearby Android AP action was not accepted" }
    $actionRequest = '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"select_vm:vm-1"}}}'
    $actionReply = @($actionRequest) | & $inspector 8765 daomaivm-ui
    if (($actionReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP semantic action was not accepted: $($actionReply -join '`n')" }
    Start-Sleep -Milliseconds 250
    $snapshotRequest = '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"ui_snapshot","arguments":{}}}'
    $mcpSnapshot = @($snapshotRequest) | & $inspector 8765 daomaivm-ui
    if (($mcpSnapshot -join "`n") -notmatch 'DaoMaiVM' -or ($mcpSnapshot -join "`n") -notmatch 'Manager' -or ($mcpSnapshot -join "`n") -notmatch 'selected.*VM 1') { throw "DaoMaiUI MCP snapshot did not reflect the selected VM tab" }
    $secondaryRequest = '{"jsonrpc":"2.0","id":16,"method":"tools/call","params":{"name":"ui_input","arguments":{"kind":"secondary","x":100,"y":360}}}'
    $secondaryReply = @($secondaryRequest) | & $inspector 8765 daomaivm-ui
    if (($secondaryReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiVM MCP secondary-click input was not accepted" }
    Start-Sleep -Milliseconds 300
    $menuSnapshotRequest = '{"jsonrpc":"2.0","id":17,"method":"tools/call","params":{"name":"ui_snapshot","arguments":{}}}'
    $menuSnapshot = @($menuSnapshotRequest) | & $inspector 8765 daomaivm-ui
    if (($menuSnapshot -join "`n") -notmatch 'Use NAT|Use selected LAN interface|Open SSH console') { throw "DaoMaiVM MCP secondary-click did not expose VM context menu" }
    $menuClickRequest = '{"jsonrpc":"2.0","id":18,"method":"tools/call","params":{"name":"ui_input","arguments":{"kind":"click","x":180,"y":372}}}'
    $menuClickReply = @($menuClickRequest) | & $inspector 8765 daomaivm-ui
    if (($menuClickReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiVM MCP context-menu click was not accepted" }
    Start-Sleep -Milliseconds 300
    $afterMenuRequest = '{"jsonrpc":"2.0","id":19,"method":"tools/call","params":{"name":"ui_snapshot","arguments":{}}}'
    $afterMenuSnapshot = @($afterMenuRequest) | & $inspector 8765 daomaivm-ui
    if (($afterMenuSnapshot -join "`n") -notmatch 'NAT localhost networking enabled') { throw "DaoMaiVM MCP context-menu click did not apply Use NAT" }
    $startRequest = '{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"start_vm:vm-1"}}}'
    $startReply = @($startRequest) | & $inspector 8765 daomaivm-ui
    if (($startReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP start action was not accepted" }
    $stopRequest = '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"stop_vm:vm-1"}}}'
    $stopReply = @($stopRequest) | & $inspector 8765 daomaivm-ui
    if (($stopReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP stop action was not accepted" }
    Start-Sleep -Milliseconds 250
    $forwardAddRequest = '{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"forward_add_vm:vm-1:tcp:22997:22"}}}'
    $forwardAddReply = @($forwardAddRequest) | & $inspector 8765 daomaivm-ui
    if (($forwardAddReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP forward add action was not accepted" }
    $forwardRemoveRequest = '{"jsonrpc":"2.0","id":10,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"forward_remove_vm:vm-1:0"}}}'
    $forwardRemoveReply = @($forwardRemoveRequest) | & $inspector 8765 daomaivm-ui
    if (($forwardRemoveReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP forward remove action was not accepted" }
    Start-Sleep -Milliseconds 500
    $sshConsoleRequest = '{"jsonrpc":"2.0","id":14,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"ssh_console_vm:vm-1"}}}'
    $sshConsoleReply = @($sshConsoleRequest) | & $inspector 8765 daomaivm-ui
    if (($sshConsoleReply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI SSH console request was not accepted" }
    foreach ($action in @("pause_vm:vm-1", "resume_vm:vm-1", "reset_vm:vm-1", "console_vm:vm-1", "logs_vm:vm-1", "network_vm:vm-1:nat")) {
        $request = '{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"ui_action","arguments":{"action":"' + $action + '"}}}'
        $reply = @($request) | & $inspector 8765 daomaivm-ui
        if (($reply -join "`n") -notmatch 'accepted.*true') { throw "DaoMaiUI MCP action was not accepted: $action" }
    }
    Write-Host "daomaiui_mcp_smoke: PASS"
} finally {
    if ($null -ne $process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    if (Test-Path -LiteralPath $mcpImage) { Remove-Item -LiteralPath $mcpImage -Force }
}
