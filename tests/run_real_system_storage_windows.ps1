$ErrorActionPreference = "Stop"
$candidates = @(
    "C:\Users\Admin\Downloads\SAMFW\.COM_SM-G990E_XXV_G990EXXSIGYI3_fac\system.img",
    "C:\Users\Admin\Downloads\SAMFW.COM_SM-G990E_XXV_G990EXXSIGYI3_fac\system.img"
)
$system = $candidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
if ($null -eq $system) {
    Write-Output "real_system_storage: skipped (system.img unavailable)"
    exit 0
}
$before = (Get-FileHash -LiteralPath $system -Algorithm SHA256).Hash
& daomai run --path . tests\test_real_system_storage_windows.tg
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$after = (Get-FileHash -LiteralPath $system -Algorithm SHA256).Hash
if ($before -ne $after) { throw "shared system image changed during data creation" }
Write-Output ("real_system_storage: PASS sha256=" + $after)
