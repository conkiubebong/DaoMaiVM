[CmdletBinding()]
param(
    [string] $Compiler = "daomai",
    [string] $DaoMaiUI = "E:\github\tigr_daomaiui",
    [string] $Output = "work\daomaivm-linux-mcp-xvfb"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "wsl.exe is required for the Xvfb smoke."
}

& $Compiler build desktop\app_linux.tg --features ui-debug --path linux --path . `
    --path $DaoMaiUI --path modules\tigr_json --path modules\tigr_net `
    --target linux-x64 --release -o $Output
if ($LASTEXITCODE -ne 0) { throw "Linux UI build failed." }

$app = (Resolve-Path -LiteralPath $Output).Path.Replace("\", "/")
$uiRoot = (Resolve-Path -LiteralPath $DaoMaiUI).Path.Replace("\", "/")
$nativeOutput = Join-Path $DaoMaiUI "work\linux-x11-smoke"
New-Item -ItemType Directory -Path $nativeOutput -Force | Out-Null
$nativeSource = (Resolve-Path -LiteralPath (Join-Path $DaoMaiUI "native\linux-x11\daomaiui_x11.c")).Path.Replace("\", "/")
$nativeInclude = (Resolve-Path -LiteralPath (Join-Path $DaoMaiUI "native\linux-x11")).Path.Replace("\", "/")
$nativeLibrary = Join-Path $nativeOutput "libdaomaiui_x11.so"
$nativeSourceLinux = (wsl.exe -d Debian -- wslpath -a -u $nativeSource).Trim()
$nativeIncludeLinux = (wsl.exe -d Debian -- wslpath -a -u $nativeInclude).Trim()
$nativeLibraryLinux = (wsl.exe -d Debian -- wslpath -a -u ((Resolve-Path -LiteralPath $nativeOutput).Path.Replace("\", "/") + "/libdaomaiui_x11.so")).Trim()
wsl.exe -d Debian -- cc -std=c11 -Wall -Wextra -Werror -fPIC -shared `
    -I $nativeIncludeLinux $nativeSourceLinux -lX11 -o $nativeLibraryLinux
if ($LASTEXITCODE -ne 0) { throw "Linux X11 shim build failed." }
$appLinux = (wsl.exe -d Debian -- wslpath -a -u $app).Trim()
$uiRootLinux = (wsl.exe -d Debian -- wslpath -a -u $uiRoot).Trim()
$nativeOutputLinux = (wsl.exe -d Debian -- wslpath -a -u ((Resolve-Path -LiteralPath $nativeOutput).Path.Replace("\", "/"))).Trim()
$script = @'
set -eu
app="__APP__"
ui_root="__UI_ROOT__"
native_output="__NATIVE_OUTPUT__"
export DISPLAY=:114
Xvfb :114 -screen 0 1100x720x24 -ac >/tmp/daomaivm-xvfb-smoke.log 2>&1 &
xvfb=$!
cleanup() { kill "$xvfb" 2>/dev/null || true; }
trap cleanup EXIT
sleep 1
LD_LIBRARY_PATH="$native_output" timeout 10s "$app" >/tmp/daomaivm-linux-ui-smoke.log 2>&1 &
runner=$!
sleep 2
health=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/health)
test "$health" = '{"ok":true}'
snapshot=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/snapshot)
echo "$snapshot" | grep -q '"label":"New Linux VM"'
DISPLAY=:114 xdotool search --name DaoMaiVM mousemove --sync 60 153 click 1
sleep 1
after=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/snapshot)
echo "$after" | grep -q 'Linux VM 1'
curl --silent --show-error -X POST -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' -H 'Content-Type: text/plain' --data 'network_vm:linux-1:none' http://127.0.0.1:8766/action | grep -q 'accepted'
sleep 1
network=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/snapshot)
echo "$network" | grep -q 'Network: none'
curl --silent --show-error -X POST -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' -H 'Content-Type: text/plain' --data 'start_vm:linux-1' http://127.0.0.1:8766/action | grep -q 'accepted'
sleep 1
running=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/snapshot)
echo "$running" | grep -q 'State: running\|State: starting'
curl --silent --show-error -X POST -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' -H 'Content-Type: text/plain' --data 'stop_vm:linux-1' http://127.0.0.1:8766/action | grep -q 'accepted'
sleep 1
stopped=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/snapshot)
echo "$stopped" | grep -q 'State: stopped\|State: error'
DISPLAY=:114 xdotool mousemove --sync 125 60 click 3
sleep 1
context=$(curl --silent --show-error -H 'Host: 127.0.0.1:8766' -H 'Authorization: Bearer daomaivm-ui' http://127.0.0.1:8766/snapshot)
echo "$context" | grep -q 'Open tab'
echo "$context" | grep -q 'Use NAT localhost networking'
kill "$runner" 2>/dev/null || true
wait "$runner" 2>/dev/null || true
echo 'linux_ui_xvfb_smoke: PASS'
'@
$script = $script.Replace("__APP__", $appLinux).Replace("__UI_ROOT__", $uiRootLinux).Replace("__NATIVE_OUTPUT__", $nativeOutputLinux)
# Git checkout on Windows may give this PowerShell file CRLF; bash in WSL
# requires LF for the generated script.
$script = $script.Replace("`r`n", "`n")
$script | wsl.exe -d Debian -- bash -lc 'bash -s'
if ($LASTEXITCODE -ne 0) { throw "Linux Xvfb UI smoke failed." }
