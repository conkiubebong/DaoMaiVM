$ErrorActionPreference = "Stop"
& daomai build tests/storage_linux_compile.tg --target=linux-x64 --path . --path modules\tigr_fs -o work/storage_linux_smoke
if ($LASTEXITCODE -ne 0) { throw "Linux storage build failed: $LASTEXITCODE" }
& wsl -- /mnt/e/github/DaoMaiVM/work/storage_linux_smoke
if ($LASTEXITCODE -ne 0) { throw "Linux storage runtime failed: $LASTEXITCODE" }
Write-Output "storage_linux_smoke: ok"
