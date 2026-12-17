$ErrorActionPreference = "Stop"
$workspace = Join-Path $PWD "work\packaged-workspace-smoke.json"
$dataRoot = Join-Path $PWD "work\packaged-data-smoke"
$config = Join-Path $PWD "work\packaged-data-root-smoke.txt"
$fixture = Join-Path $PWD "tests\workspace_env_fixture.json"
$oldWorkspace = $env:DAOMAIVM_WORKSPACE
$oldDataRoot = $env:DAOMAIVM_DATA_DIR
$oldConfig = $env:DAOMAIVM_DATA_ROOT_CONFIG
Copy-Item -LiteralPath $fixture -Destination $workspace -Force
try {
    $env:DAOMAIVM_WORKSPACE = $workspace
    $env:DAOMAIVM_DATA_DIR = $dataRoot
    $env:DAOMAIVM_DATA_ROOT_CONFIG = $config
    & pwsh -NoProfile -File (Join-Path $PWD "tests\run_daomaiui_mcp_smoke.ps1")
    if ($LASTEXITCODE -ne 0) { throw "DaoMaiUI workspace env smoke failed: $LASTEXITCODE" }
    Write-Host "daomaivm_workspace_env_smoke: PASS"
} finally {
    $env:DAOMAIVM_WORKSPACE = $oldWorkspace
    $env:DAOMAIVM_DATA_DIR = $oldDataRoot
    $env:DAOMAIVM_DATA_ROOT_CONFIG = $oldConfig
    Remove-Item -LiteralPath $workspace,$config -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $dataRoot) {
        Remove-Item -LiteralPath $dataRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
