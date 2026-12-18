$ErrorActionPreference = "Stop"
$output = Join-Path $PWD "work\daomaivm-mcp.exe"
$socket = Join-Path $PWD "work\mcp-workspace.qmp"
$workspace = Join-Path $PWD "tests\workspace_fixture.json"
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
& daomai build desktop/android_adb_worker_windows.tg -o (Join-Path $PWD "work\daomaivm-android-adb-worker.exe") --path . --path modules\tigr_adb --path modules\tigr_winsock --target=windows --release
if ($LASTEXITCODE -ne 0) { throw "Android ADB worker build failed: $LASTEXITCODE" }
& daomai build desktop/mcp_windows.tg -o $output --path . --path modules\tigr_adb --path modules\tigr_winsock --path modules\tigr_daomaiui --path modules\tigr_daomaiui\daomaiui\debug\mcp --path modules\tigr_json --path modules\tigr_net --path modules\tigr_win32 --path modules\tigr_process --path modules\tigr_posix --path modules\tigr_system --path modules\tigr_task --path modules\tigr_lock --path modules\tigr_time --path modules\tigr_collections --path modules\tigr_errors --path modules\tigr_codec --path modules\tigr_option --path modules\tigr_result --target=windows
if ($LASTEXITCODE -ne 0) { throw "MCP companion build failed: $LASTEXITCODE" }
$request = @'
{"jsonrpc":"2.0","id":0,"method":"initialize","params":{}}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"vm_list","arguments":{}}}
{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"vm_describe","arguments":{"vm_id":"vm-1"}}}
{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"vm_guest_readiness","arguments":{"vm_id":"vm-1"}}}
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"vm_start","arguments":{"vm_id":"vm-1"}}}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"vm_qmp","arguments":{"vm_id":"vm-1","command":"query-status"}}}
{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"vm_qmp","arguments":{"vm_id":"vm-1","command":"human-monitor-command"}}}
{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"vm_network_interfaces","arguments":{}}}
{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"vm_native_api","arguments":{"vm_id":"vm-1","action":"vm.info"}}}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"vm_stop","arguments":{"vm_id":"vm-1"}}}
'@
$lines = @($request | & $output $workspace vm-1)
if ($LASTEXITCODE -ne 0) { throw "MCP companion exited with $LASTEXITCODE" }
$joined = $lines -join "`n"
if ($joined -notmatch '"id":1.*"text":"started"') { throw "MCP start response missing" }
if ($joined -notmatch '"id":2.*"text":"return"') { throw "MCP QMP response missing" }
if ($joined -notmatch '"id":3.*"text":"stopped"') { throw "MCP stop response missing" }
if ($joined -notmatch '"id":0.*protocolVersion') { throw "MCP initialize response missing" }
if ($joined -notmatch '"id":4.*vm-1') { throw "MCP list response missing" }
if ($joined -notmatch '"id":5.*state') { throw "MCP describe response missing" }
if ($joined -notmatch '"id":9.*boot_generation') { throw "MCP guest readiness response missing" }
if ($joined -notmatch '"id":6.*not allowlisted') { throw "MCP QMP allowlist response missing" }
if ($joined -notmatch '"id":7.*content') { throw "MCP network interface response missing" }
if ($joined -notmatch '"id":8.*native API is available only') { throw "MCP native API backend guard missing" }
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
Write-Host "mcp_windows_smoke: ok"
