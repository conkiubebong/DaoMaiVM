$ErrorActionPreference = "Stop"
$output = Join-Path $PWD "work\daomaivm-mcp-linux"
if (-not (Test-Path -LiteralPath $output)) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_linux_mcp_compile.ps1
    if ($LASTEXITCODE -ne 0) { throw "Linux MCP build failed" }
}
$payload = '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"vm_adb_exec","arguments":{"vm_id":"vm-1","serial":"emulator-5554","command":"getprop"}}}'
$reply = $payload | wsl -- /mnt/e/github/DaoMaiVM/work/daomaivm-mcp-linux /tmp/nonexistent vm-1 /bin/true
if ($LASTEXITCODE -ne 0 -or $reply -notmatch '"id":1' -or $reply -notmatch 'program not found') {
    throw "Linux guest exec smoke failed: $reply"
}
Write-Output "linux_guest_exec_smoke: PASS"
