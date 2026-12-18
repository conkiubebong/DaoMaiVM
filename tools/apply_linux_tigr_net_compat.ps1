param([string]$ModuleRoot = "")

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
if ($ModuleRoot -eq "") {
    $ModuleRoot = Join-Path (Join-Path $repo "modules") "tigr_net"
}
$file = Join-Path (Join-Path (Join-Path $ModuleRoot "tigr_net") "linux") "sys.tg"
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
    $file = Get-ChildItem -LiteralPath $ModuleRoot -Recurse -File -Filter "sys.tg" |
        Where-Object { $_.FullName -match '[\\/]linux[\\/]sys\.tg$' } |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $file) {
    throw "tigr_net Linux module was not installed under $ModuleRoot"
}
$text = Get-Content -LiteralPath $file -Raw
if ($text.Contains("def _l_clock_gettime(clock: i32, ts: list[int]) -> i32:")) {
    Write-Output "tigr_net_linux_compat: already applied"
    exit 0
}
$normalized = $text.Replace("`r`n", "`n")
$newDecl = @'
@extern("C", dll="libc.so.6", name="clock_gettime")
def _l_clock_gettime(clock: i32, ts: list[int]) -> i32:
    pass
'@
$declPattern = '(?m)@extern\("C", dll="libc\.so\.6", name="clock_gettime"\)\r?\ndef _l_clock_gettime\(clock: i32, ts: int\) -> i32:\r?\n    pass'
if (-not [regex]::IsMatch($normalized, $declPattern)) {
    throw "tigr_net clock_gettime declaration does not match the audited compatibility shape"
}
$normalized = [regex]::Replace($normalized, $declPattern, $newDecl.TrimEnd(), 1)
$oldCalls = @'
def sys_now_ms() -> int:
    """Monotonic milliseconds (CLOCK_MONOTONIC)."""
    s: int = _s()
    _l_clock_gettime(i32(1), s + _O_TS)
    return mem.read_i64(s + _O_TS) * 1000 + mem.read_i64(s + _O_TS + 8) // 1000000

def sys_now_us() -> int:
    """Monotonic microseconds (CLOCK_MONOTONIC)."""
    s: int = _s()
    _l_clock_gettime(i32(1), s + _O_TS)
    return mem.read_i64(s + _O_TS) * 1000000 + mem.read_i64(s + _O_TS + 8) // 1000
'@
$newCalls = @'
def sys_now_ms() -> int:
    """Monotonic milliseconds (CLOCK_MONOTONIC)."""
    ts: list[int] = [0, 0]
    _l_clock_gettime(i32(1), ts)
    return ts[0] * 1000 + ts[1] // 1000000

def sys_now_us() -> int:
    """Monotonic microseconds (CLOCK_MONOTONIC)."""
    ts: list[int] = [0, 0]
    _l_clock_gettime(i32(1), ts)
    return ts[0] * 1000000 + ts[1] // 1000
'@
if (-not $normalized.Contains($oldCalls.Replace("`r`n", "`n"))) {
    throw "tigr_net clock helper methods do not match the audited compatibility shape"
}
$normalized = $normalized.Replace($oldCalls.Replace("`r`n", "`n"), $newCalls.Replace("`r`n", "`n"))
Set-Content -LiteralPath $file -Value $normalized -NoNewline
Write-Output "tigr_net_linux_compat: PASS"
