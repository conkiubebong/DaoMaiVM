$ErrorActionPreference = "Stop"

$cargo = Get-Command cargo -ErrorAction SilentlyContinue
if ($null -eq $cargo -and (Test-Path -LiteralPath "F:\Android_Build\rust-gnu\bin\cargo.exe")) {
    $cargoPath = "F:\Android_Build\rust-gnu\bin\cargo.exe"
} elseif ($null -ne $cargo) {
    $cargoPath = $cargo.Source
} else {
    Write-Output "macos_helper_check: skipped (cargo unavailable)"
    exit 0
}

$manifest = Join-Path $PSScriptRoot "..\native\macos-helper\Cargo.toml"
$env:CARGO_HOME = if (Test-Path -LiteralPath "F:\Android_Build\cargo-home") {
    "F:\Android_Build\cargo-home"
} else { $env:CARGO_HOME }

& $cargoPath check --locked --manifest-path $manifest
if ($LASTEXITCODE -ne 0) {
    throw "native macOS helper cargo check failed"
}
Write-Output "macos_helper_check: PASS (locked Rust parser/probe build)"
