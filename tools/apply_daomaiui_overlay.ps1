param(
    [string]$ModuleRoot = "",
    [string]$SourceRoot = "",
    [switch]$NoBackup
)

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
if ($ModuleRoot -eq "") { $ModuleRoot = Join-Path $repo "modules\tigr_daomaiui" }
if ($SourceRoot -eq "") { $SourceRoot = Join-Path $repo "tools\daomaiui-overlay" }

$relative = @(
    "daomaiui\debug\server.tg",
    "daomaiui\debug\snapshot.tg"
)
$sourceFiles = @()
foreach ($item in $relative) {
    $source = Join-Path $SourceRoot $item
    $target = Join-Path $ModuleRoot $item
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw "Overlay source is missing: $source. Restore the DaoMaiVM-owned overlay files first."
    }
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
        throw "Installed DaoMaiUI module is missing: $target. Run daomai install before applying the overlay."
    }
    $sourceFiles += ,@($source, $target)
}

$serverText = Get-Content -LiteralPath $sourceFiles[0][0] -Raw
$snapshotText = Get-Content -LiteralPath $sourceFiles[1][0] -Raw
foreach ($marker in @("POST /action", "/pick?x=", "_MAX_ACTIONS = 32", "def take_action")) {
    if ($serverText.IndexOf($marker, [StringComparison]::Ordinal) -lt 0) {
        throw "Source overlay is not the expected DaoMaiUI inspector patch; missing: $marker"
    }
}
if ($snapshotText.IndexOf("def dui_debug_pick", [StringComparison]::Ordinal) -lt 0) {
    throw "Source overlay is not the expected DaoMaiUI snapshot patch"
}

$backup = $null
if (-not $NoBackup) {
    $backup = Join-Path $repo ("work\daomaiui-overlay-backup\" + (Get-Date -Format "yyyyMMdd-HHmmss"))
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    foreach ($pair in $sourceFiles) {
        $destination = Join-Path $backup $relative[$sourceFiles.IndexOf($pair)]
        New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
        Copy-Item -LiteralPath $pair[1] -Destination $destination -Force
    }
}

foreach ($pair in $sourceFiles) {
    Copy-Item -LiteralPath $pair[0] -Destination $pair[1] -Force
}

& (Join-Path $PSScriptRoot "verify_daomaiui_overlay.ps1") -ModuleRoot $ModuleRoot
if ($LASTEXITCODE -ne 0) { throw "DaoMaiUI overlay verification failed after copy" }
if ($null -ne $backup) { Write-Host "Backup: $backup" }
Write-Host "daomaiui_overlay_apply: PASS"
