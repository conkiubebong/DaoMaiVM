$ErrorActionPreference = "Stop"
$source = Join-Path $PSScriptRoot "..\desktop\daomaivm_daomaiui_mcp.tg"
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "tracked DaoMaiVM UI MCP source is missing" }
$text = Get-Content -LiteralPath $source -Raw
foreach ($marker in @('"pause_vm:"', '"network_vm:"', '"resize_data_vm:"', '"clone_vm:"', 'ui_snapshot', 'ui_pick', 'ui_input', '_allowed_input')) {
    if ($text.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) { throw "UI MCP source marker is missing: $marker" }
}
$app = Join-Path $PSScriptRoot "..\desktop\app_windows.tg"
if (-not (Test-Path -LiteralPath $app -PathType Leaf)) { throw "DaoMaiVM UI app source is missing" }
$appText = Get-Content -LiteralPath $app -Raw
foreach ($marker in @('DCT_TABS_MENU', 'dct_menu_begin', 'dct_tab_bar', 'begin_context_menu', 'menu_item', 'Open ISO/IMG', 'New Android VM', 'Use selected LAN interface', 'Clone VM with 4 GB data')) {
    if ($appText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) { throw "UI app marker is missing: $marker" }
}
Write-Host "daomaivm_ui_mcp_source: PASS"
