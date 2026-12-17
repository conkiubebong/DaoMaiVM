[CmdletBinding()]
param(
    [string] $Emulator = "F:\Android_Build\emulator\emulator.exe",
    [string] $Adb = "F:\Android_Build\daomai-adb\adb.exe",
    [string] $AvdHome = "F:\Android_Build\avd",
    [string] $AvdName = "tigr-x86-64-api35"
)

$ErrorActionPreference = "Stop"
$ini = Join-Path $AvdHome ($AvdName + ".ini")
if (-not (Test-Path -LiteralPath $Emulator -PathType Leaf) -or
    -not (Test-Path -LiteralPath $Adb -PathType Leaf) -or
    -not (Test-Path -LiteralPath $ini -PathType Leaf)) {
    Write-Output "android_avd_mcp_smoke: SKIP assets unavailable"
    exit 0
}

$oldEmulator = $env:DAOMAIVM_ANDROID_EMULATOR
$oldAdb = $env:DAOMAIVM_ADB
$oldHome = $env:DAOMAIVM_ANDROID_AVD_HOME
$oldName = $env:DAOMAIVM_ANDROID_AVD
$oldPort = $env:DAOMAIVM_ANDROID_EMULATOR_PORT
try {
    $env:DAOMAIVM_ANDROID_EMULATOR = $Emulator
    $env:DAOMAIVM_ADB = $Adb
    $env:DAOMAIVM_ANDROID_AVD_HOME = $AvdHome
    $env:DAOMAIVM_ANDROID_AVD = $AvdName
    $env:DAOMAIVM_ANDROID_EMULATOR_PORT = "5560"
    & daomai run --path . tests\android_avd_mcp_integration.tg
    if ($LASTEXITCODE -ne 0) { throw "Android AVD MCP smoke failed: $LASTEXITCODE" }
    Write-Output "android_avd_mcp_smoke: PASS"
}
finally {
    if ($null -eq $oldEmulator) { Remove-Item Env:DAOMAIVM_ANDROID_EMULATOR -ErrorAction SilentlyContinue } else { $env:DAOMAIVM_ANDROID_EMULATOR = $oldEmulator }
    if ($null -eq $oldAdb) { Remove-Item Env:DAOMAIVM_ADB -ErrorAction SilentlyContinue } else { $env:DAOMAIVM_ADB = $oldAdb }
    if ($null -eq $oldHome) { Remove-Item Env:DAOMAIVM_ANDROID_AVD_HOME -ErrorAction SilentlyContinue } else { $env:DAOMAIVM_ANDROID_AVD_HOME = $oldHome }
    if ($null -eq $oldName) { Remove-Item Env:DAOMAIVM_ANDROID_AVD -ErrorAction SilentlyContinue } else { $env:DAOMAIVM_ANDROID_AVD = $oldName }
    if ($null -eq $oldPort) { Remove-Item Env:DAOMAIVM_ANDROID_EMULATOR_PORT -ErrorAction SilentlyContinue } else { $env:DAOMAIVM_ANDROID_EMULATOR_PORT = $oldPort }
}
