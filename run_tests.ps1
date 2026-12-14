# DaoMaiVM: run everything with `daomai run`.
#
#   powershell -ExecutionPolicy Bypass -File run_tests.ps1 [-Daomai path\to\daomai.exe]
param(
    [string]$Daomai = $env:DAOMAI
)
if (-not $Daomai) { $Daomai = "daomai" }

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$failed = 0

Get-ChildItem (Join-Path $here "tests") -Filter "test_*.tg" | ForEach-Object {
    & $Daomai run --path $here $_.FullName
    if ($LASTEXITCODE -ne 0) { Write-Host "FAIL: $($_.Name)"; $failed++ }
}

if ($failed -eq 0) { Write-Host "PASS: all tests"; exit 0 }
Write-Host "FAIL: $failed test(s)"; exit 1
