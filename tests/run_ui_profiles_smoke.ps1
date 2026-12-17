$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$compiler = "daomai"
$workspaceCompiler = Join-Path (Split-Path $root -Parent) "Tigr\work\daomai-feature-compiler.exe"
if (Test-Path -LiteralPath $workspaceCompiler -PathType Leaf) { $compiler = $workspaceCompiler }
$production = Join-Path $root "work\daomaivm-profile-production.exe"
$debug = Join-Path $root "work\daomaivm-profile-debug.exe"
$productionProcess = $null

Push-Location $root
try {
    & $compiler build --manifest-path tigr.toml --path . --release -o $production
    if ($LASTEXITCODE -ne 0) { throw "production UI profile build failed: $LASTEXITCODE" }
    $productionMarkers = (& rg -a -n "POST /action|action endpoint requires a token|/snapshot" $production 2>$null | Out-String)
    if ($productionMarkers.Trim() -ne "") { throw "production binary retained UI inspector markers" }
    $productionProcess = Start-Process -FilePath $production -PassThru
    Start-Sleep -Milliseconds 1200
    if ($productionProcess.HasExited) { throw "production UI process exited before runtime smoke" }
    $inspectorExposed = $false
    try {
        $probe = Invoke-WebRequest -UseBasicParsing -Headers @{ Authorization = "Bearer daomaivm-ui" } -Uri "http://127.0.0.1:8765/health" -TimeoutSec 1
        $inspectorExposed = $true
    } catch { }
    if ($inspectorExposed) { throw "production UI unexpectedly exposed inspector health" }

    & $compiler build --manifest-path tigr.toml --features ui-debug --path . --release -o $debug
    if ($LASTEXITCODE -ne 0) { throw "debug UI profile build failed: $LASTEXITCODE" }
    $debugMarkers = (& rg -a -n "POST /action|action endpoint requires a token|/snapshot" $debug 2>$null | Out-String)
    if ($debugMarkers.Trim() -eq "") { throw "debug binary did not retain the inspector contract" }
    Write-Output "ui_profiles_smoke: PASS production_without_inspector debug_with_inspector"
} finally {
    if ($null -ne $productionProcess -and -not $productionProcess.HasExited) {
        Stop-Process -Id $productionProcess.Id -Force -ErrorAction SilentlyContinue
    }
    Pop-Location
}
