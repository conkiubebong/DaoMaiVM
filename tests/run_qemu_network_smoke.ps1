$ErrorActionPreference = "Stop"
$socket = Join-Path $PWD "work\nat-integration.qmp"
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }
& daomai run --path . tests/qemu_network_integration.tg
if ($LASTEXITCODE -ne 0) { throw "DaoMaiVM QEMU network smoke failed: $LASTEXITCODE" }
if (Test-Path $socket) { Remove-Item -LiteralPath $socket -Force }

# Confirm QEMU's user-mode network actually owns a host listener.  The Tigr
# test above validates the typed DaoMaiVM plan; this small host assertion
# validates the OS-visible side effect without requiring a guest service.
$qemu = "C:\Program Files\qemu\qemu-system-x86_64.exe"
$probeSocket = Join-Path $PWD "work\nat-port-probe.qmp"
$probePort = 22998
if (Test-Path $probeSocket) { Remove-Item -LiteralPath $probeSocket -Force }
$probeArgs = @(
    "-nodefaults", "-machine", "q35", "-m", "128", "-smp", "1",
    "-accel", "tcg", "-display", "none",
    "-nic", "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:$probePort-:22",
    "-qmp", "unix:work/nat-port-probe.qmp,server=on,wait=off"
)
$probe = Start-Process -FilePath $qemu -ArgumentList $probeArgs -PassThru -WindowStyle Hidden
try {
    $bound = $false
    for ($i = 0; $i -lt 40; $i++) {
        try {
            $client = [System.Net.Sockets.TcpClient]::new()
            $async = $client.BeginConnect("127.0.0.1", $probePort, $null, $null)
            if ($async.AsyncWaitHandle.WaitOne(100)) {
                $client.EndConnect($async)
                $bound = $true
                $client.Close()
                break
            }
            $client.Close()
        } catch { }
        Start-Sleep -Milliseconds 100
    }
    if (-not $bound) { throw "QEMU did not bind the NAT host-forward port" }
} finally {
    if ($probe -and -not $probe.HasExited) { Stop-Process -Id $probe.Id -Force }
    Start-Sleep -Milliseconds 100
    if (Test-Path $probeSocket) { Remove-Item -LiteralPath $probeSocket -Force }
}
