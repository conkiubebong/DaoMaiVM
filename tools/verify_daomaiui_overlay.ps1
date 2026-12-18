param(
    [string]$ModuleRoot = "",
    [switch]$Quiet
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
if ($ModuleRoot -eq "") {
    $ModuleRoot = Join-Path $root "modules\tigr_daomaiui"
}

$server = Join-Path $ModuleRoot "daomaiui\debug\server.tg"
$snapshot = Join-Path $ModuleRoot "daomaiui\debug\snapshot.tg"
foreach ($file in @($server, $snapshot)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "DaoMaiUI overlay file is missing: $file. Install the locked tigr_daomaiui release, then apply the DaoMaiVM-owned overlay before building ui-debug."
    }
}

$serverText = Get-Content -LiteralPath $server -Raw
$snapshotText = Get-Content -LiteralPath $snapshot -Raw
foreach ($marker in @("POST /action", "/pick?x=", "/events", "_MAX_ACTIONS = 32", "_MAX_ACTION_BYTES = 4096", "def take_action", "action endpoint requires a token")) {
    if ($serverText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "DaoMaiUI server overlay is incomplete; missing marker: $marker"
    }
}
if ($snapshotText.IndexOf("def dui_debug_pick", [StringComparison]::Ordinal) -lt 0) {
    throw "DaoMaiUI snapshot overlay is incomplete; missing def dui_debug_pick"
}

if (-not $Quiet) {
    Write-Host ("daomaiui_overlay: PASS " + $ModuleRoot)
}
exit 0
