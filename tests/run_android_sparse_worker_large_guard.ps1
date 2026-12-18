$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$worker = Join-Path $root "work\daomaivm-android-sparse-worker.exe"
$source = Join-Path $root "work\legacy-guard-129m.img"
$target = Join-Path $root "work\legacy-guard-target.raw.img"
$log = Join-Path $root "work\legacy-guard.log"

if (-not (Test-Path -LiteralPath $worker -PathType Leaf)) {
    & daomai build desktop\android_sparse_worker_windows.tg --path . --path modules\tigr_fs --path modules\tigr_lz4 --release -o $worker
    if ($LASTEXITCODE -ne 0) { throw "Compatibility worker build failed: $LASTEXITCODE" }
}
foreach ($path in @($source, $target, $log)) {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
}
try {
    $stream = [IO.File]::Open($source, [IO.FileMode]::CreateNew,
        [IO.FileAccess]::Write, [IO.FileShare]::None)
    $stream.SetLength(134217729)
    $stream.Dispose()
    $child = Start-Process -FilePath $worker -ArgumentList @($source, $target) `
        -RedirectStandardOutput $log -PassThru -WindowStyle Hidden -Wait
    $text = if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Raw } else { "" }
    if ($child.ExitCode -eq 0 -or $text -notmatch "over 128 MiB") {
        throw "legacy worker large-input guard failed: exit=$($child.ExitCode) output=$text"
    }
    Write-Host "android_sparse_worker_large_guard: PASS"
} finally {
    foreach ($path in @($source, $target, $log)) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
}
