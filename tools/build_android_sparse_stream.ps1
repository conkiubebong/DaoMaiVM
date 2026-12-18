param(
    [string]$Output = "work\runtime\daomaivm-android-sparse-stream.exe"
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$manifest = Join-Path $root "native\android-sparse-stream\Cargo.toml"
$target = "x86_64-pc-windows-gnu"
$targetBinary = Join-Path $root ("native\android-sparse-stream\target\" + $target + "\release\daomaivm-android-sparse-stream.exe")
$outputPath = Join-Path $root $Output

if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) {
    throw "Android sparse helper manifest is missing: $manifest"
}
$cargo = Get-Command cargo -ErrorAction SilentlyContinue
if ($null -ne $cargo) {
    & $cargo.Source build --manifest-path $manifest --target $target --release --locked
} else {
    $wsl = Get-Command wsl.exe -ErrorAction SilentlyContinue
    if ($null -eq $wsl) { throw "cargo or WSL is required to build the Android sparse helper" }
    $wslManifest = "/mnt/" + $root.Substring(0, 1).ToLower() + $root.Substring(2).Replace("\", "/") + "/native/android-sparse-stream/Cargo.toml"
    & $wsl.Source -- bash -lc ("rustup target add " + $target + " >/dev/null 2>&1; cargo build --manifest-path '" + $wslManifest + "' --target " + $target + " --release --locked")
}
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $targetBinary -PathType Leaf)) {
    throw "Android sparse helper build did not produce a Windows PE binary"
}
$parent = Split-Path $outputPath -Parent
New-Item -ItemType Directory -Force -Path $parent | Out-Null
Copy-Item -LiteralPath $targetBinary -Destination $outputPath -Force
Write-Output ("android_sparse_stream_build: PASS " + $outputPath)
