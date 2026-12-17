$ErrorActionPreference = "Stop"
& daomai build tests/fs_windows_integration.tg --path . --path modules\tigr_fs --path modules\tigr_win32 --release -o work/test_fs_windows.exe
if ($LASTEXITCODE -ne 0) { throw "Windows filesystem build failed: $LASTEXITCODE" }
& .\work\test_fs_windows.exe
if ($LASTEXITCODE -ne 0) { throw "Windows filesystem smoke failed: $LASTEXITCODE" }
