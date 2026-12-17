$ErrorActionPreference = "Stop"
daomai build desktop/mcp_linux.tg --target linux-x64 --path . --path modules\tigr_fs --path modules\tigr_process --path modules\tigr_posix --path modules\tigr_json -o work/daomaivm-mcp-linux
if ($LASTEXITCODE -ne 0) { throw "Linux MCP companion build failed" }
daomai build tests/linux_mcp_compile.tg --target linux-x64 --path . --path modules\tigr_fs --path modules\tigr_process --path modules\tigr_posix --path modules\tigr_json -o work/linux_mcp_compile
if ($LASTEXITCODE -ne 0) { throw "Linux MCP module gate failed" }
wsl -- /mnt/e/github/DaoMaiVM/work/linux_mcp_compile
if ($LASTEXITCODE -ne 0) { throw "Linux MCP module runtime failed" }
$payload = @'
{"jsonrpc":"2.0","id":1,"method":"initialize"}
{"jsonrpc":"2.0","id":2,"method":"tools/list"}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"vm_describe","arguments":{"vm_id":"vm-1"}}}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"vm_ssh_plan","arguments":{"vm_id":"vm-1","user":"root","command":"uname"}}}
{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"vm_qmp","arguments":{"vm_id":"vm-1","command":"query-status"}}}
'@
$reply = $payload | wsl -- /mnt/e/github/DaoMaiVM/work/daomaivm-mcp-linux /tmp/nonexistent vm-1 /bin/true | Out-String
if ($LASTEXITCODE -ne 0 -or $reply -notmatch '"id":1' -or
    $reply -notmatch '"id":2' -or $reply -notmatch '"id":3' -or
    $reply -notmatch '"id":4' -or $reply -notmatch 'QMP socket') {
    throw "Linux MCP stdio smoke failed: $reply"
}
Write-Output "linux_mcp_compile: PASS"
