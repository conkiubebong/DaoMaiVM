param(
    [string]$DaoMaiUI = ""
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($DaoMaiUI)) {
    $DaoMaiUI = $env:DAOMAIVM_DAOMAIUI_SOURCE
}
if ([string]::IsNullOrWhiteSpace($DaoMaiUI)) {
    $project = Split-Path $PSScriptRoot -Parent
    $tigr = Join-Path $project "modules\tigr_daomaiui"
    $native = Join-Path $project "native\daomaiui-macos"
} else {
    $tigr = $DaoMaiUI
    $native = $DaoMaiUI
}
$tigr = Join-Path $tigr "daomaiui\platform\macos.tg"
$header = Join-Path $native "native\macos\daomaiui_macos.h"
$objc = Join-Path $native "native\macos\daomaiui_macos.m"
if ([string]::IsNullOrWhiteSpace($DaoMaiUI)) {
    $header = Join-Path $native "daomaiui_macos.h"
    $objc = Join-Path $native "daomaiui_macos.m"
}
foreach ($path in @($tigr, $header, $objc)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "missing DaoMaiUI macOS source: $path"
    }
}
$tigrText = Get-Content -Raw -LiteralPath $tigr
$objcText = Get-Content -Raw -LiteralPath $objc
foreach ($marker in @(
    'class UiWindow',
    'libdaomaiui_macos.dylib',
    'dm_macos_open',
    'dm_macos_poll',
    'dm_macos_present'
)) {
    if ($tigrText -notlike "*$marker*") { throw "missing Tigr UI marker: $marker" }
}
foreach ($marker in @(
    '#import <Cocoa/Cocoa.h>',
    'NSWindow',
    'nextEventMatchingMask',
    'CGImageCreate',
    'dm_macos_present'
)) {
    if ($objcText -notlike "*$marker*") { throw "missing Cocoa marker: $marker" }
}
Write-Output "macos_ui_source: PASS (Cocoa window/event/framebuffer bridge present)"
