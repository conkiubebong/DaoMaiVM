$ErrorActionPreference = "Stop"
& daomai build tests/workspace_linux_compile.tg --target=linux-x64 --path . --path modules\tigr_fs -o work/workspace_linux_smoke
if ($LASTEXITCODE -ne 0) { throw "Linux workspace build failed: $LASTEXITCODE" }
& wsl -- /mnt/e/github/DaoMaiVM/work/workspace_linux_smoke
if ($LASTEXITCODE -ne 0) { throw "Linux workspace runtime failed: $LASTEXITCODE" }
Write-Output "workspace_linux_smoke: ok"
