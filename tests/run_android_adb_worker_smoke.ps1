$ErrorActionPreference = "Stop"
$worker = Join-Path $PWD "work\daomaivm-android-adb-worker.exe"
& daomai build desktop\android_adb_worker_windows.tg --path . --path modules\tigr_adb --path modules\tigr_winsock --target=windows --release -o $worker
if ($LASTEXITCODE -ne 0) { throw "Android ADB worker build failed: $LASTEXITCODE" }
$serial = "s" * 257
$output = & $worker $serial "getprop" 2>&1
if ($LASTEXITCODE -ne 1 -or ($output -join " ") -notmatch "ADB serial is invalid") {
    throw "ADB worker validation boundary failed: $output"
}

function Read-Exact([System.Net.Sockets.NetworkStream]$stream, [int]$count) {
    $buffer = New-Object byte[] $count
    $offset = 0
    while ($offset -lt $count) {
        $n = $stream.Read($buffer, $offset, $count - $offset)
        if ($n -le 0) { throw "fake ADB server saw EOF" }
        $offset += $n
    }
    return $buffer
}

$testPort = 0
$listener = [System.Net.Sockets.TcpListener]::new([Net.IPAddress]::Parse("127.0.0.1"), $testPort)
$stdoutPath = Join-Path $PWD "work\android-adb-worker.stdout"
$stderrPath = Join-Path $PWD "work\android-adb-worker.stderr"
$child = $null
try {
    $listener.Start()
    # Use an ephemeral loopback port so a stale ADB daemon or a parallel test
    # cannot steal the fixed test port between listener setup and worker start.
    $testPort = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
    $accept = $listener.BeginAcceptTcpClient($null, $null)
    $child = Start-Process -FilePath $worker -ArgumentList @("emulator-5554", "getprop", $testPort) `
        -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath -PassThru -WindowStyle Hidden
    if (-not $accept.AsyncWaitHandle.WaitOne(5000)) { throw "fake ADB server timed out waiting for client" }
    $client = $listener.EndAcceptTcpClient($accept)
    $stream = $client.GetStream()
    try {
        $header = [Text.Encoding]::ASCII.GetString((Read-Exact $stream 4))
        $length = [Convert]::ToInt32($header, 16)
        $transport = [Text.Encoding]::ASCII.GetString((Read-Exact $stream $length))
        if ($transport -ne "host:transport:emulator-5554") { throw "unexpected ADB transport request: $transport" }
        $stream.Write([Text.Encoding]::ASCII.GetBytes("OKAY"), 0, 4)

        $header = [Text.Encoding]::ASCII.GetString((Read-Exact $stream 4))
        $length = [Convert]::ToInt32($header, 16)
        $shell = [Text.Encoding]::ASCII.GetString((Read-Exact $stream $length))
        if ($shell -ne "shell,v2,raw:getprop") { throw "unexpected ADB shell request: $shell" }
        $stream.Write([Text.Encoding]::ASCII.GetBytes("OKAY"), 0, 4)
        $frame = [byte[]](1, 5, 0, 0, 0, [byte][char]'h', [byte][char]'e', [byte][char]'l', [byte][char]'l', [byte][char]'o', 3, 1, 0, 0, 0, 0)
        $stream.Write($frame, 0, $frame.Length)
        $stream.Flush()
    } finally {
        $stream.Dispose()
        $client.Dispose()
    }
    if (-not $child.WaitForExit(5000)) { throw "ADB worker did not exit after fake response" }
    $workerOutput = if (Test-Path $stdoutPath) { Get-Content -Raw $stdoutPath } else { "" }
    $workerError = if (Test-Path $stderrPath) { Get-Content -Raw $stderrPath } else { "" }
    if (-not $child.HasExited -or $workerOutput -notmatch "hello" -or $workerError -match "ADB (loopback connection failed|shell|device selection) failed") {
        throw "fake ADB execution failed: exited=$($child.HasExited) output=$workerOutput error=$workerError"
    }
} finally {
    if ($null -ne $child -and -not $child.HasExited) { $child.Kill(); $child.WaitForExit() }
    if ($null -ne $listener) { $listener.Stop() }
    foreach ($path in @($stdoutPath, $stderrPath)) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
}
Write-Host "android_adb_worker_smoke: PASS"
exit 0
