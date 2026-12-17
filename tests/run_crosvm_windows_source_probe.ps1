$ErrorActionPreference = "Stop"

# This gate is intentionally opt-in by artifact presence. It validates the
# source-built Windows backend without making a downloaded research checkout a
# product dependency.
$binary = Join-Path $PWD "work\research\crosvm-target-win-gpu\release\crosvm.exe"
if (-not (Test-Path -LiteralPath $binary)) {
    Write-Output "crosvm_windows_source_probe: skipped (source-built binary unavailable)"
    exit 0
}

$item = Get-Item -LiteralPath $binary
if ($item.Length -lt 10000000) {
    throw "crosvm Windows binary is unexpectedly small: $($item.Length) bytes"
}

$helpOut = Join-Path $PWD "work\crosvm-source-help.stdout.log"
$helpErr = Join-Path $PWD "work\crosvm-source-help.stderr.log"
$versionOut = Join-Path $PWD "work\crosvm-source-version.stdout.log"
$versionErr = Join-Path $PWD "work\crosvm-source-version.stderr.log"
Remove-Item -LiteralPath $helpOut,$helpErr,$versionOut,$versionErr -Force -ErrorAction SilentlyContinue
$helpProcess = Start-Process -FilePath $binary -ArgumentList @("--help") -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $helpOut -RedirectStandardError $helpErr
$helpProcess.WaitForExit()
$help = ((Get-Content -LiteralPath $helpOut -Raw -ErrorAction SilentlyContinue) +
    (Get-Content -LiteralPath $helpErr -Raw -ErrorAction SilentlyContinue))
$helpExit = if ($null -eq $helpProcess.ExitCode) { 0 } else { [int]$helpProcess.ExitCode }
if ($helpExit -ne 0 -or $help -notmatch "Start a new crosvm instance" -or $help -notmatch "whpx|run") {
    throw "crosvm Windows executable probe failed: $help"
}
$versionProcess = Start-Process -FilePath $binary -ArgumentList @("version") -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $versionOut -RedirectStandardError $versionErr
$versionProcess.WaitForExit()
$version = ((Get-Content -LiteralPath $versionOut -Raw -ErrorAction SilentlyContinue) +
    (Get-Content -LiteralPath $versionErr -Raw -ErrorAction SilentlyContinue))
$versionExit = if ($null -eq $versionProcess.ExitCode) { 0 } else { [int]$versionProcess.ExitCode }
if ($versionExit -ne 0 -or $version -notmatch "crosvm") {
    throw "crosvm Windows version probe failed: $version"
}

Write-Output ("crosvm_windows_source_probe: PASS help/version/PE; bytes=" + $item.Length)
