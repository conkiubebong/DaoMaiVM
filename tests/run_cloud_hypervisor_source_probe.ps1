$ErrorActionPreference = "Stop"
$repo = Join-Path $PWD "work\research\cloud-hypervisor"
$linuxBinary = Join-Path $repo "target\release\cloud-hypervisor"
if (-not (Test-Path -LiteralPath $linuxBinary)) {
    Write-Output "cloud_hypervisor_source_probe: skipped (source-built binary unavailable)"
    exit 0
}
$version = wsl -- bash -lc "cd /mnt/e/github/DaoMaiVM/work/research/cloud-hypervisor && ./target/release/cloud-hypervisor --version"
if ($LASTEXITCODE -ne 0 -or ($version -join "`n") -notmatch "cloud-hypervisor v") { throw "Cloud Hypervisor version probe failed" }
$help = wsl -- bash -lc "cd /mnt/e/github/DaoMaiVM/work/research/cloud-hypervisor && ./target/release/cloud-hypervisor --help"
if ($LASTEXITCODE -ne 0 -or ($help -join "`n") -notmatch "api-socket" -or ($help -join "`n") -notmatch "--kernel") { throw "Cloud Hypervisor API/boot capability probe failed" }
$kvm = wsl -- bash -lc "test -e /dev/kvm"
if ($LASTEXITCODE -eq 0) { Write-Output "cloud_hypervisor_source_probe: PASS version/API/kernel/KVM" }
else { Write-Output "cloud_hypervisor_source_probe: PASS version/API/kernel; KVM unavailable (host capability)" }
exit 0
