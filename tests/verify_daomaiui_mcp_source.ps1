$ErrorActionPreference = "Stop"
$overlay = Join-Path $PSScriptRoot "..\tools\verify_daomaiui_overlay.ps1"
& $overlay -Quiet
if ($LASTEXITCODE -ne 0) { throw "DaoMaiUI debug overlay verification failed" }
$source = Join-Path $PSScriptRoot "..\modules\tigr_daomaiui\daomaiui\debug\mcp\main.tg"
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "DaoMaiUI MCP source is missing: $source"
}
$text = Get-Content -LiteralPath $source -Raw
$required = @(
    "ui_snapshot",
    "daomaiui.debug.snapshot",
    "_serve()"
)
foreach ($marker in $required) {
    if ($text.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "DaoMaiUI MCP source is missing semantic action marker: $marker"
    }
}
$accessibility = Join-Path $PSScriptRoot "..\modules\tigr_daomaiui\daomaiui\debug\snapshot.tg"
$accessibilityText = Get-Content -LiteralPath $accessibility -Raw
foreach ($marker in @('def dui_debug_accessibility_tree', 'tigr-ui-accessibility/1', 'max_nodes')) {
    if ($accessibilityText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "DaoMaiUI native accessibility marker is missing: $marker"
    }
}
$webBridge = Join-Path $PSScriptRoot "..\modules\tigr_daomaiui\daomaiui\debug\mcp\web_bridge.tg"
if (-not (Test-Path -LiteralPath $webBridge -PathType Leaf)) {
    throw "DaoMaiUI Web MCP bridge is missing"
}
$webBridgeText = Get-Content -LiteralPath $webBridge -Raw
foreach ($marker in @('ui.inspect_tree', 'ui.accessibility_tree', 'ui.screenshot', 'ui.scenario', 'ui.stress', 'ui.watch_events')) {
    if ($webBridgeText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "DaoMaiUI Web MCP capability is missing: $marker"
    }
}
$server = Join-Path $PSScriptRoot "..\modules\tigr_daomaiui\daomaiui\debug\server.tg"
if (-not (Test-Path -LiteralPath $server -PathType Leaf)) {
    throw "DaoMaiUI debug server source is missing: $server"
}
$serverText = Get-Content -LiteralPath $server -Raw
foreach ($marker in @('POST /action', '/pick?x=', 'dui_debug_pick', '_MAX_ACTIONS = 32', '_MAX_ACTION_BYTES = 4096', 'def take_action', 'action endpoint requires a token')) {
    if ($serverText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "DaoMaiUI semantic action queue marker is missing: $marker"
    }
}
$snapshotText = Get-Content -LiteralPath (Join-Path $PSScriptRoot "..\modules\tigr_daomaiui\daomaiui\debug\snapshot.tg") -Raw
foreach ($marker in @('def dui_debug_events', 'secondary', 'len(ui.events)')) {
    if ($snapshotText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "DaoMaiUI event snapshot marker is missing: $marker"
    }
}
Write-Host "daomaiui_mcp_source: PASS"
