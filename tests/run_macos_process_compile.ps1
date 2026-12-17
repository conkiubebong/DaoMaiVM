$ErrorActionPreference = "Stop"
$targets = @("macos-x64", "macos-arm64")
foreach ($target in $targets) {
    $output = Join-Path $PWD ("work\macos-process-" + $target)
    & daomai build tests\macos_process_compile.tg -o $output --path . --target=$target
    if ($LASTEXITCODE -ne 0) { throw "macOS process compile failed for $target" }
    if (-not (Test-Path -LiteralPath $output)) { throw "missing output for $target" }
}
Write-Output "macos_process_compile: ok"
