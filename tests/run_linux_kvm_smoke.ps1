$ErrorActionPreference = "Stop"
$kvm = wsl -- sh -lc "test -e /dev/kvm"
if ($LASTEXITCODE -ne 0) {
    Write-Output "linux_kvm_probe: SKIP /dev/kvm unavailable"
    exit 0
}
daomai build tests/linux_kvm_integration.tg --target linux-x64 --path . --path modules\tigr_fs --path modules\tigr_process --path modules\tigr_posix -o work/linux_kvm_integration
if ($LASTEXITCODE -ne 0) { throw "Linux KVM build failed" }
wsl -- /mnt/e/github/DaoMaiVM/work/linux_kvm_integration
if ($LASTEXITCODE -ne 0) { throw "Linux KVM smoke failed" }
Write-Output "linux_kvm_smoke: PASS runtime KVM launch"
