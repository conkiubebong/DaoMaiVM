param(
    [string]$Daomai = "daomai",
    [string]$Workspace = "",
    [string]$DataDir = "",
    [switch]$Rebuild,
    [switch]$UiDebug,
    [switch]$BuildOnly,
    [switch]$CheckOnly,
    [switch]$Doctor,
    [switch]$BuildAndroidHelper
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $root
try {
    # Do not silently select an arbitrary compiler from a sibling Tigr
    # worktree. Those binaries may be stale or built from an unrelated dirty
    # branch. Keep the normal PATH resolution reproducible; a caller that
    # intentionally wants a specific compiler can pass -Daomai or set the
    # task-scoped DAOMAIVM_COMPILER environment variable.
    if ($Daomai -eq "daomai" -and -not [string]::IsNullOrWhiteSpace($env:DAOMAIVM_COMPILER)) {
        $Daomai = $env:DAOMAIVM_COMPILER
    }
    $work = Join-Path $root "work"
    $exe = Join-Path $work "daomaivm.exe"
    $defaultWorkspace = Join-Path $work "workspace.json"
    $defaultData = Join-Path $work "data"
    New-Item -ItemType Directory -Path $work -Force | Out-Null
    if ($Workspace -eq "") { $Workspace = $defaultWorkspace }
    if ($DataDir -eq "") { $DataDir = $defaultData }
    $workspaceParent = Split-Path -Parent $Workspace
    if ($workspaceParent -ne "") { New-Item -ItemType Directory -Path $workspaceParent -Force | Out-Null }
    New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
    $workspaceAbsolute = [IO.Path]::GetFullPath($Workspace)
    $dataAbsolute = [IO.Path]::GetFullPath($DataDir)
    $dataRootConfig = Join-Path (Split-Path -Parent $workspaceAbsolute) "data-root.txt"

    $androidHelper = $env:DAOMAIVM_ANDROID_SPARSE_CONVERTER
    if ([string]::IsNullOrWhiteSpace($androidHelper)) {
        $androidHelper = Join-Path $root "work\runtime\daomaivm-android-sparse-stream.exe"
    }
    if ($BuildAndroidHelper) {
        & (Join-Path $root "tools\build_android_sparse_stream.ps1") -Output "work\runtime\daomaivm-android-sparse-stream.exe"
        if ($LASTEXITCODE -ne 0) { throw "Android sparse helper build failed with exit code $LASTEXITCODE" }
    }
    $androidHelperState = if (Test-Path -LiteralPath $androidHelper -PathType Leaf) {
        "ready=" + [IO.Path]::GetFullPath($androidHelper)
    } else {
        "missing (run -BuildAndroidHelper to enable Android super.img import)"
    }

    if ($Doctor) {
        $compilerCommand = Get-Command $Daomai -ErrorAction SilentlyContinue
        if ($null -eq $compilerCommand -and -not (Test-Path -LiteralPath $Daomai -PathType Leaf)) {
            throw "DaoMai compiler was not found: $Daomai"
        }
        & (Join-Path $root "tools\verify_daomaiui_overlay.ps1") -Quiet
        if (-not $?) { throw "DaoMaiUI overlay check failed" }
        if (-not (Test-Path -LiteralPath (Join-Path $root "tigr.toml") -PathType Leaf)) {
            throw "tigr.toml is missing"
        }
        Write-Output ("daomaivm_doctor: PASS compiler=" + $Daomai +
            " workspace=" + $workspaceAbsolute + " data=" + $dataAbsolute +
            " android_helper=" + $androidHelperState)
        exit 0
    }

    if ($CheckOnly) {
        Write-Output ("daomaivm_launcher: PASS workspace=" + $workspaceAbsolute + " data=" + $dataAbsolute)
        exit 0
    }
    if ($Rebuild -or $UiDebug -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) {
        $buildArgs = @("build", "--manifest-path", "tigr.toml", "--path", ".", "--release")
        if ($UiDebug) { $buildArgs += @("--features", "ui-debug") }
        $buildArgs += @("-o", $exe)
        & $Daomai @buildArgs
        if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM build failed with exit code $LASTEXITCODE" }
    }
    if ($BuildOnly) {
        Write-Output ("daomaivm_launcher: built " + $exe)
        exit 0
    }
    $env:DAOMAIVM_WORKSPACE = $workspaceAbsolute
    $env:DAOMAIVM_DATA_DIR = $dataAbsolute
    $env:DAOMAIVM_DATA_ROOT_CONFIG = $dataRootConfig
    & $exe
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
