[CmdletBinding()]
param(
    [string] $SystemImage = "F:\Android_Build\system-images\android-35\google_apis\x86_64\system.img"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $SystemImage -PathType Leaf)) {
    Write-Output "external_android_system_smoke: SKIP image unavailable"
    exit 0
}

& daomai run --path . tests\test_external_android_system_windows.tg $SystemImage
if ($LASTEXITCODE -ne 0) { throw "external Android system image smoke failed: $LASTEXITCODE" }
Write-Output "external_android_system_smoke: PASS"
