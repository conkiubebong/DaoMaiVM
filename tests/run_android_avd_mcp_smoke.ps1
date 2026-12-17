[CmdletBinding()]
param(
    [string] $Emulator = "F:\Android_Build\emulator\emulator.exe",
    [string] $Adb = "F:\Android_Build\daomai-adb\adb.exe",
    [string] $AvdHome = "F:\Android_Build\avd",
    [string] $AvdName = "tigr-x86-64-api35",
    [string] $Arch = "x86_64",
    [int] $Port = 0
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
    if ($Port -eq 0) {
        if ($Arch -eq "aarch64" -or $Arch -eq "arm64") { $Port = 5564 }
        elseif ($Arch -eq "armv7" -or $Arch -eq "armv7-a") { $Port = 5566 }
        else { $Port = 5560 }
    }
    $env:DAOMAIVM_ANDROID_EMULATOR = $Emulator
    $env:DAOMAIVM_ADB = $Adb
    $env:DAOMAIVM_ANDROID_AVD_HOME = $AvdHome
    $env:DAOMAIVM_ANDROID_AVD = $AvdName
    $env:DAOMAIVM_ANDROID_EMULATOR_PORT = [string]$Port
    $oldArch = $env:DAOMAIVM_ANDROID_TEST_ARCH
    $env:DAOMAIVM_ANDROID_TEST_ARCH = $Arch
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
    if ($null -eq $oldArch) { Remove-Item Env:DAOMAIVM_ANDROID_TEST_ARCH -ErrorAction SilentlyContinue } else { $env:DAOMAIVM_ANDROID_TEST_ARCH = $oldArch }
}
