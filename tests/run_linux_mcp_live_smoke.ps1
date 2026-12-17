$ErrorActionPreference = "Stop"
& powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_linux_mcp_compile.ps1
if ($LASTEXITCODE -ne 0) { throw "Linux MCP companion build failed" }
$payload = @'
{"jsonrpc":"2.0","id":1,"method":"initialize"}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"vm_start","arguments":{"vm_id":"linux-live-mcp"}}}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"vm_qmp","arguments":{"vm_id":"linux-live-mcp","command":"query-status"}}}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"vm_stop","arguments":{"vm_id":"linux-live-mcp"}}}
'@
$reply = $payload | wsl -- /mnt/e/github/DaoMaiVM/work/daomaivm-mcp-linux /mnt/e/github/DaoMaiVM/tests/linux_live_workspace.json linux-live-mcp /usr/bin/qemu-system-x86_64 | Out-String
if ($LASTEXITCODE -ne 0 -or $reply -notmatch '"id":1' -or
    $reply -notmatch '"id":2' -or $reply -notmatch '"started"' -or
    $reply -notmatch '"id":3' -or $reply -notmatch '"return"' -or
    $reply -notmatch '"id":4' -or $reply -notmatch '"stopped"') {
    throw "Linux MCP live smoke failed: $reply"
}
Write-Output "linux_mcp_live_smoke: PASS"
