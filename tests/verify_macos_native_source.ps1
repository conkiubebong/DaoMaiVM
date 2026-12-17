$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$objc = Join-Path $root 'native\macos-helper\src\vz_restore.m'
$main = Join-Path $root 'native\macos-helper\src\main.rs'
$cargo = Join-Path $root 'native\macos-helper\Cargo.toml'
foreach ($path in @($objc, $main, $cargo)) {
    if (-not (Test-Path -LiteralPath $path)) { throw "missing native source: $path" }
}
$objcText = Get-Content -Raw -LiteralPath $objc
$mainText = Get-Content -Raw -LiteralPath $main
$cargoText = Get-Content -Raw -LiteralPath $cargo
foreach ($marker in @(
    '#import <Virtualization/Virtualization.h>',
    'VZMacOSRestoreImage loadFileURL',
    'mostFeaturefulSupportedConfiguration',
    'VZMacOSBootLoader',
    'validateWithError',
    'dispatch_semaphore_wait',
    'daomaivm_vz_restore_start',
    'daomaivm_vz_stop',
    'VZMacOSInstaller',
    'VZVirtioBlockDeviceConfiguration',
    'daomaivm-installed',
    'NSDataWritingAtomic',
    'release_handle(handle)'
)) {
    if ($objcText -notlike "*$marker*") { throw "missing native restore marker: $marker" }
}
foreach ($marker in @('daomaivm_vz_restore_validate', 'native_restore_validate', 'native_restore_start', 'native_handle')) {
    if ($mainText -notlike "*$marker*") { throw "missing Rust bridge marker: $marker" }
}
if ($cargoText -notlike '*cc = "1.2"*') { throw 'native helper is missing the Objective-C build dependency' }
Write-Output 'macos_native_source: PASS (restore image loading/configuration validation bridge present)'
