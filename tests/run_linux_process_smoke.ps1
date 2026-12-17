$ErrorActionPreference = "Stop"
& daomai build tests/process_linux_integration.tg --target=linux-x64 --path . --path modules\tigr_process --path modules\tigr_posix -o work/test_process_linux
if ($LASTEXITCODE -ne 0) { throw "Linux cross-build failed: $LASTEXITCODE" }
& wsl -- /mnt/e/github/DaoMaiVM/work/test_process_linux
if ($LASTEXITCODE -ne 0) { throw "Linux runtime smoke failed: $LASTEXITCODE" }
