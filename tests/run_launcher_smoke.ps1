$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$launcher = Join-Path $root "run_daomaivm.ps1"
$compiler = "daomai"
$workspaceCompiler = Join-Path (Split-Path $root -Parent) "Tigr\work\daomai-feature-compiler.exe"
if (Test-Path -LiteralPath $workspaceCompiler -PathType Leaf) { $compiler = $workspaceCompiler }
$work = Join-Path $root "work"
$probe = Join-Path $work "launcher-smoke"
$workspace = Join-Path $probe "workspace.json"
$data = Join-Path $probe "data"
$exe = Join-Path $work "daomaivm.exe"
$launcherProcess = $null
try {
    if (Test-Path -LiteralPath $exe) {
        for ($attempt = 0; $attempt -lt 5 -and (Test-Path -LiteralPath $exe); $attempt++) {
            Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $exe) { Start-Sleep -Milliseconds 200 }
        }
    }
    $output = & $launcher -Daomai $compiler -CheckOnly -Workspace $workspace -DataDir $data
    if ($LASTEXITCODE -ne 0) { throw "launcher check-only failed: $output" }
    if (Test-Path -LiteralPath $exe) { throw "check-only unexpectedly built the desktop executable" }

    $output = & $launcher -Daomai $compiler -Doctor -Workspace $workspace -DataDir $data
    if ($LASTEXITCODE -ne 0 -or ($output -notmatch 'daomaivm_doctor: PASS')) { throw "launcher doctor failed: $output" }
    if ($output -notmatch 'android_helper=') { throw "launcher doctor did not report Android helper state: $output" }

    $output = & $launcher -Daomai $compiler -Rebuild -BuildOnly -Workspace $workspace -DataDir $data
    if ($LASTEXITCODE -ne 0) { throw "launcher build-only failed: $output" }
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
        throw "launcher did not produce the desktop executable"
    }

    $launcherProcess = Start-Process -FilePath "pwsh" -ArgumentList @(
        "-NoProfile", "-File", $launcher, "-Daomai", $compiler, "-UiDebug",
        "-Workspace", $workspace,
        "-DataDir", $data
    ) -PassThru
    $health = $null
    for ($i = 0; $i -lt 50 -and $null -eq $health; $i++) {
        Start-Sleep -Milliseconds 100
        try {
            $health = Invoke-WebRequest -UseBasicParsing -Headers @{ Authorization = "Bearer daomaivm-ui" } -Uri "http://127.0.0.1:8765/health" -TimeoutSec 1
        } catch { }
    }
    if ($null -eq $health -or $health.StatusCode -ne 200 -or $health.Content -notmatch '"ok":true') {
        throw "launcher did not start the DaoMaiUI Manager inspector"
    }
    Write-Output "launcher_smoke: PASS"
} finally {
    if ($null -ne $launcherProcess -and -not $launcherProcess.HasExited) {
        Stop-Process -Id $launcherProcess.Id -Force -ErrorAction SilentlyContinue
    }
    Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -eq "daomaivm.exe" -and $_.ExecutablePath -eq ([IO.Path]::GetFullPath($exe)) } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $exe) {
        for ($attempt = 0; $attempt -lt 5 -and (Test-Path -LiteralPath $exe); $attempt++) {
            Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $exe) { Start-Sleep -Milliseconds 200 }
        }
    }
    if (Test-Path -LiteralPath $probe) { Remove-Item -LiteralPath $probe -Recurse -Force }
}
