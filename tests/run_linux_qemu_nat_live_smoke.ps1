$ErrorActionPreference = "Stop"
daomai build tests/linux_qemu_nat_live_integration.tg --target linux-x64 --path . --path modules\tigr_fs --path modules\tigr_process --path modules\tigr_posix -o work/linux_qemu_nat_live_integration
if ($LASTEXITCODE -ne 0) { throw "Linux NAT live VM build failed" }
wsl -- /mnt/e/github/DaoMaiVM/work/linux_qemu_nat_live_integration
if ($LASTEXITCODE -ne 0) { throw "Linux NAT live VM smoke failed: $LASTEXITCODE" }
Write-Output "linux_qemu_nat_live_smoke: PASS QMP/NAT/host-forward/stop-reap"
