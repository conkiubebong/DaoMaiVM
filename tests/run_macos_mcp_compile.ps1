$ErrorActionPreference = "Stop"
daomai build desktop/mcp_macos.tg --path . --target macos-arm64 --release -o work/daomaivm-mcp-macos
if ($LASTEXITCODE -ne 0) { throw "macos MCP ARM64 companion build failed" }
daomai build desktop/mcp_macos.tg --path . --target macos-x64 --release -o work/daomaivm-mcp-macos-x64
if ($LASTEXITCODE -ne 0) { throw "macOS MCP x64 companion build failed" }
daomai build tests/macos_mcp_compile.tg --path . --target macos-arm64 --release -o work/macos_mcp_compile
if ($LASTEXITCODE -ne 0) { throw "macos MCP module gate failed" }
daomai build tests/macos_network_compile.tg --path . --target macos-arm64 --release -o work/macos_network_compile
if ($LASTEXITCODE -ne 0) { throw "macos network module gate failed" }
daomai build tests/macos_start_plan_compile.tg --path . --target macos-arm64 --release -o work/macos_start_plan_compile
if ($LASTEXITCODE -ne 0) { throw "macos start plan gate failed" }
daomai build tests/macos_native_bridge_compile.tg --path . --target macos-arm64 --release -o work/macos_native_bridge_compile
if ($LASTEXITCODE -ne 0) { throw "macos native bridge gate failed" }
daomai build tests/macos_pipe_compile.tg --path . --target macos-arm64 --release -o work/macos_pipe_compile
if ($LASTEXITCODE -ne 0) { throw "macos pipe module gate failed" }
daomai build tests/macos_pipe_compile.tg --path . --target macos-x64 --release -o work/macos_pipe_compile-x64
if ($LASTEXITCODE -ne 0) { throw "macos pipe x64 module gate failed" }
daomai build tests/macos_workspace_compile.tg --path . --target macos-arm64 --release -o work/macos_workspace_compile
if ($LASTEXITCODE -ne 0) { throw "macos workspace module gate failed" }
daomai build tests/macos_storage_compile.tg --path . --target macos-arm64 --release -o work/macos_storage_compile
if ($LASTEXITCODE -ne 0) { throw "macos storage module gate failed" }
Write-Output "macos_mcp_compile: PASS (full ARM64/x64 companions + MCP/workspace/storage module gates)"
