param(
    [string]$Archive = "E:\github\tigr_daomaiui\releases\tigr_daomaiui-v0.3.22.zip"
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $Archive -PathType Leaf)) {
    throw "DaoMaiUI v0.3.22 archive is unavailable: $Archive"
}

$expected = "18b3ddbc3cebad9108a21ea9e7925c8abd42680813b0c967a20ed31782818668"
$actual = (Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $expected) { throw "v0.3.22 hash mismatch: $actual" }

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Archive))
try {
    $entry = $zip.Entries | Where-Object FullName -eq "update.json"
    if ($null -eq $entry) { throw "v0.3.22 archive has no embedded update.json" }
    $reader = [IO.StreamReader]::new($entry.Open())
    try { $metadata = $reader.ReadToEnd() } finally { $reader.Dispose() }
} finally { $zip.Dispose() }

if ($metadata -notmatch '"latest"\s*:\s*"v0\.3\.21"') {
    throw "expected embedded stale latest=v0.3.21 was not found"
}
if ($metadata -match '"v0\.3\.22"\s*:') {
    throw "embedded metadata unexpectedly contains v0.3.22"
}

$lock = Get-Content (Join-Path (Split-Path $PSScriptRoot -Parent) "tigr.modules.lock") -Raw
if ($lock -notmatch 'name = "tigr_daomaiui"\s+version = "v0\.3\.25"') {
    throw "DaoMaiVM lock must remain on compatible v0.3.25"
}
Write-Host "daomaiui_v0322_metadata: PASS (hash verified; embedded metadata stale and recorded)"
