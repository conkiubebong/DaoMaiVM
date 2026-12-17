$ErrorActionPreference = "Stop"
daomai build tests/linux_qemu_live_integration.tg --target linux-x64 --path . --path modules\tigr_fs --path modules\tigr_process --path modules\tigr_posix -o work/linux_qemu_live_integration
if ($LASTEXITCODE -ne 0) { throw "Linux live VM build failed" }
for ($i = 0; $i -lt 10; $i++) {
    wsl -- /mnt/e/github/DaoMaiVM/work/linux_qemu_live_integration
    if ($LASTEXITCODE -ne 0) { throw "Linux live VM smoke failed at iteration $i" }
}
Write-Output "linux_qemu_live_smoke: PASS iterations=10"
