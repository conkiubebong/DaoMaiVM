$ErrorActionPreference = "Stop"
$worker = Join-Path $PWD "work\daomaivm-android-sparse-worker.exe"
$daomai = (Get-Command daomai -ErrorAction SilentlyContinue)
if ($null -eq $daomai) { throw "daomai is required to build the sparse worker" }
& $daomai.Source build desktop\android_sparse_worker_windows.tg --path . --path modules\tigr_fs --path modules\tigr_lz4 --release -o $worker
if ($LASTEXITCODE -ne 0) { throw "Android sparse worker build failed: $LASTEXITCODE" }
$source = Join-Path $PWD "work\worker-sparse.img"
$target = Join-Path $PWD "work\worker-sparse.raw.img"
$workerLog = Join-Path $PWD "work\android-sparse-worker.log"
if (Test-Path -LiteralPath $source) { Remove-Item -LiteralPath $source -Force }
if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
if (Test-Path -LiteralPath $workerLog) { Remove-Item -LiteralPath $workerLog -Force }
$bytes = [System.Collections.Generic.List[byte]]::new()
function Add-U16([int]$n) { $bytes.Add([byte]($n -band 255)); $bytes.Add([byte](($n -shr 8) -band 255)) }
function Add-U32([int64]$n) { for($i=0;$i -lt 4;$i++){ $bytes.Add([byte](($n -shr (8*$i)) -band 255)) } }
Add-U32 0xED26FF3A; Add-U16 1; Add-U16 0; Add-U16 28; Add-U16 12
Add-U32 4096; Add-U32 1; Add-U32 1; Add-U32 0
Add-U16 0xCAC1; Add-U16 0; Add-U32 1; Add-U32 4108
$bytes.Add(0x44); $bytes.Add(0x41); $bytes.Add(0x4F); $bytes.Add(0x4D)
for($i=4; $i -lt 4096; $i++){ $bytes.Add(0) }
[IO.File]::WriteAllBytes($source, $bytes.ToArray())
try {
    $child = Start-Process -FilePath $worker -ArgumentList @($source, $target) -RedirectStandardOutput $workerLog -PassThru -WindowStyle Hidden -Wait
    if (Test-Path -LiteralPath $workerLog) { Get-Content -LiteralPath $workerLog }
    if ($child.ExitCode -ne 0) { throw "worker exited with $($child.ExitCode)" }
    if (-not (Test-Path -LiteralPath $target)) { throw "worker created no output" }
    if ((Get-Item -LiteralPath $target).Length -ne 4096) { throw "worker output size is incorrect" }
    Write-Host "android_sparse_worker_smoke: ok"
} finally {
    if (Test-Path -LiteralPath $source) { Remove-Item -LiteralPath $source -Force }
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
    if (Test-Path -LiteralPath $workerLog) { Remove-Item -LiteralPath $workerLog -Force }
}
