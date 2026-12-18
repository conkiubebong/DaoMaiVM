$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$helper = Join-Path $root "work\runtime\daomaivm-android-sparse-stream.exe"
$source = Join-Path $root "work\native-sparse-smoke.img"
$target = Join-Path $root "work\native-sparse-smoke.raw.img"
$log = Join-Path $root "work\native-sparse-smoke.log"

& (Join-Path $root "tools\build_android_sparse_stream.ps1") -Output "work\runtime\daomaivm-android-sparse-stream.exe"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $helper -PathType Leaf)) {
    throw "Native Android sparse helper was not built"
}

$bytes = [System.Collections.Generic.List[byte]]::new()
function Add-U16([int]$n) {
    $bytes.Add([byte]($n -band 255)); $bytes.Add([byte](($n -shr 8) -band 255))
}
function Add-U32([int64]$n) {
    for ($i = 0; $i -lt 4; $i++) { $bytes.Add([byte](($n -shr (8 * $i)) -band 255)) }
}

# One raw 4 KiB chunk containing the marker "DAOA".
Add-U32 0xED26FF3A; Add-U16 1; Add-U16 0; Add-U16 28; Add-U16 12
Add-U32 4096; Add-U32 1; Add-U32 1; Add-U32 0
Add-U16 0xCAC1; Add-U16 0; Add-U32 1; Add-U32 4108
$bytes.Add(0x44); $bytes.Add(0x41); $bytes.Add(0x4F); $bytes.Add(0x41)
for ($i = 4; $i -lt 4096; $i++) { $bytes.Add(0) }

foreach ($path in @($source, $target, $log)) {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
}
[IO.File]::WriteAllBytes($source, $bytes.ToArray())
try {
    $child = Start-Process -FilePath $helper -ArgumentList @($source, $target) -RedirectStandardOutput $log -PassThru -WindowStyle Hidden -Wait
    if ($child.ExitCode -ne 0) { throw "native helper exited with $($child.ExitCode)" }
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw "native helper created no output" }
    $output = [IO.File]::ReadAllBytes($target)
    if ($output.Length -ne 4096 -or $output[0] -ne 0x44 -or $output[1] -ne 0x41 -or $output[2] -ne 0x4F -or $output[3] -ne 0x41) {
        throw "native helper output mismatch"
    }
    Write-Host "android_sparse_native_smoke: PASS"
} finally {
    foreach ($path in @($source, $target, $log)) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
}
