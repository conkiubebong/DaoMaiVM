$ErrorActionPreference = "Stop"
$targets = @("macos-x64", "macos-arm64", "android-arm64", "android-armv7")
foreach ($target in $targets) {
    $out = Join-Path $PWD ("work\portable-control-" + $target)
    & daomai build tests/portable_control.tg -o $out --path . --target=$target
    if ($LASTEXITCODE -ne 0) { throw "portable control build failed for $target" }
}
Write-Host "portable_control targets: ok"
