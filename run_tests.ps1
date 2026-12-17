# DaoMaiVM: run everything with `daomai run`.
#
#   powershell -ExecutionPolicy Bypass -File run_tests.ps1 [-Daomai path\to\daomai.exe]
param(
    [string]$Daomai = $env:DAOMAI
)
if (-not $Daomai) { $Daomai = "daomai" }

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$failed = 0
$tests = @(Get-ChildItem (Join-Path $here "tests") -Filter "test_*.tg" -File | Sort-Object Name)
if ($tests.Count -eq 0) {
    Write-Error "No Tigr tests found under tests\test_*.tg"
    exit 2
}
$adbPath = Join-Path $here "modules\tigr_adb"
$winsockPath = Join-Path $here "modules\tigr_winsock"
$extraPaths = @()
if (Test-Path -LiteralPath $adbPath -PathType Container) { $extraPaths = @("--path", $adbPath) }
if (Test-Path -LiteralPath $winsockPath -PathType Container) { $extraPaths += @("--path", $winsockPath) }

foreach ($test in $tests) {
    Write-Host "TIGR: daomai run $($test.Name)"
    & $Daomai run --path $here @extraPaths $test.FullName
    if ($LASTEXITCODE -ne 0) { Write-Host "FAIL: $($test.Name)"; $failed++ }
}

if ($failed -eq 0) { Write-Host "PASS: all $($tests.Count) Tigr tests"; exit 0 }
Write-Host "FAIL: $failed test(s)"; exit 1
