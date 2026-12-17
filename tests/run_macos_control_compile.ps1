$ErrorActionPreference = "Stop"
$targets = @("macos-x64", "macos-arm64")
foreach ($target in $targets) {
    $output = Join-Path $PWD ("work\macos-qmp-" + $target)
    & daomai build tests\macos_qmp_compile.tg -o $output --path . --path modules\tigr_json --target=$target
    if ($LASTEXITCODE -ne 0) { throw "macOS control compile failed for $target" }
    if (-not (Test-Path -LiteralPath $output)) { throw "missing output for $target" }
}
Write-Output "macos_control_compile: ok"
