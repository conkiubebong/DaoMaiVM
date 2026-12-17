$ErrorActionPreference = "Stop"
$cargo = if (Test-Path -LiteralPath "F:\Android_Build\rust-gnu\bin\cargo.exe") {
    "F:\Android_Build\rust-gnu\bin\cargo.exe"
} else {
    $found = Get-Command cargo -ErrorAction SilentlyContinue
    if ($null -eq $found) { "" } else { $found.Source }
}
if ($cargo -eq "") { Write-Host "macos_helper_protocol_smoke: SKIP (cargo unavailable)"; exit 0 }
$manifest = Join-Path $PSScriptRoot "..\native\macos-helper\Cargo.toml"
$env:CARGO_HOME = if (Test-Path -LiteralPath "F:\Android_Build\cargo-home") {
    "F:\Android_Build\cargo-home"
} else { $env:CARGO_HOME }
& $cargo build --locked --manifest-path $manifest --release
if ($LASTEXITCODE -ne 0) { throw "macOS helper build failed" }
$binary = Join-Path $PSScriptRoot "..\native\macos-helper\target\release\daomaivm-native-host-helper.exe"
if (-not (Test-Path -LiteralPath $binary)) { throw "macOS helper binary missing" }
$input = "status`nstart vm-test Cargo.toml`nstatus`nstop`nshutdown`n"
$reply = $input | & $binary serve
$joined = $reply -join "`n"
if ($joined -notmatch '"state":"stopped"' -or
    $joined -notmatch 'native macOS lifecycle unavailable' -or
    $joined -match '"state":"running"' -or
    $joined -notmatch '"event":"shutdown"') {
    throw "unexpected helper session protocol output: $joined"
}
$restore = Join-Path $env:TEMP "daomaivm-macos-restore-smoke.ipsw"
Set-Content -LiteralPath $restore -Value "restore-contract" -NoNewline
try {
    try {
        $oneShot = & $binary start --id vm-restore --guest macos --restore $restore --memory-mb 2048 --cpus 2 --network none 2>&1
    } catch {
        $oneShot = @($_.Exception.Message)
    }
    if ($LASTEXITCODE -eq 0 -or ($oneShot -join "`n") -notmatch "native start is not enabled|native macOS lifecycle unavailable") {
        throw "restore argv was not rejected at the native capability boundary: $($oneShot -join ' ')"
    }
} finally {
    Remove-Item -LiteralPath $restore -Force -ErrorAction SilentlyContinue
}
Write-Host "macos_helper_protocol_smoke: PASS (persistent contract; native lifecycle host-gated)"
