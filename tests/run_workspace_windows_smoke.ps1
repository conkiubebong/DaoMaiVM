$ErrorActionPreference = "Stop"
& daomai build tests/workspace_windows_integration.tg --path . --path modules\tigr_fs --path modules\tigr_win32 --path modules\tigr_json --release -o work/test_workspace_windows.exe
if ($LASTEXITCODE -ne 0) { throw "Workspace Windows build failed: $LASTEXITCODE" }
& .\work\test_workspace_windows.exe
if ($LASTEXITCODE -ne 0) { throw "Workspace Windows smoke failed: $LASTEXITCODE" }
