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
$appLinux = (wsl.exe -d Debian -- wslpath -a -u $app).Trim()
$uiRootLinux = (wsl.exe -d Debian -- wslpath -a -u $uiRoot).Trim()
$script = @'
set -eu
app="__APP__"
ui_root="__UI_ROOT__"
export DISPLAY=:114
Xvfb :114 -screen 0 1100x720x24 -ac >/tmp/daomaivm-xvfb-smoke.log 2>&1 &
xvfb=$!
cleanup() { kill "$xvfb" 2>/dev/null || true; }
trap cleanup EXIT
sleep 1
LD_LIBRARY_PATH="$ui_root/work/linux-x11-key-test" timeout 10s "$app" >/tmp/daomaivm-linux-ui-smoke.log 2>&1 &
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
kill "$runner" 2>/dev/null || true
wait "$runner" 2>/dev/null || true
echo 'linux_ui_xvfb_smoke: PASS'
'@
$script = $script.Replace("__APP__", $appLinux).Replace("__UI_ROOT__", $uiRootLinux)
# Git checkout on Windows may give this PowerShell file CRLF; bash in WSL
# requires LF for the generated script.
$script = $script.Replace("`r`n", "`n")
$script | wsl.exe -d Debian -- bash -lc 'bash -s'
if ($LASTEXITCODE -ne 0) { throw "Linux Xvfb UI smoke failed." }
