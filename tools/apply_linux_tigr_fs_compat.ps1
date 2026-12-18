param([string]$ModuleRoot = "")

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
if ($ModuleRoot -eq "") {
    $ModuleRoot = Join-Path (Join-Path $repo "modules") "tigr_fs"
}
$file = Join-Path $ModuleRoot "tigrfs_linux.tg"
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
    $file = Get-ChildItem -LiteralPath $ModuleRoot -Recurse -File -Filter "tigrfs_linux.tg" |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $file) {
    throw "tigr_fs Linux module was not installed under $ModuleRoot"
}
$text = (Get-Content -LiteralPath $file -Raw).Replace("`r`n", "`n")
if ($text.Contains("def clock_gettime(clock: i32, ts: list[int]) -> i32:")) {
    Write-Output "tigr_fs_linux_compat: already applied"
    exit 0
}
$newDecl = @'
@extern("C", dll="libc.so.6")
def clock_gettime(clock: i32, ts: list[int]) -> i32:
    pass
'@
 $declPattern = '(?m)@extern\("C", dll="libc\.so\.6"\)\r?\ndef clock_gettime\(clock: i32, ts: int\) -> i32:\r?\n    pass'
if (-not [regex]::IsMatch($text, $declPattern)) {
    throw "tigr_fs clock_gettime declaration does not match the audited compatibility shape"
}
$text = [regex]::Replace($text, $declPattern, $newDecl.TrimEnd(), 1)
$oldHelpers = @'
def monotonic_millis() -> int:
    """Milliseconds on CLOCK_MONOTONIC; only differences mean something."""
    ts: int = calloc(16, 1)
    clock_gettime(i32(1), ts)
    v: int = _u64(ts) * 1000 + _u64(ts + 8) // 1000000
    free(ts)
    return v


def _seeds() -> list[int]:
    ts: int = calloc(16, 1)
    clock_gettime(i32(1), ts)
    a: int = _u64(ts + 8) + _u64(ts) * 1000003
    free(ts)
    return [a & 2147483647, int(getpid())]
'@
$newHelpers = @'
def monotonic_millis() -> int:
    """Milliseconds on CLOCK_MONOTONIC; only differences mean something."""
    ts: list[int] = [0, 0]
    clock_gettime(i32(1), ts)
    return ts[0] * 1000 + ts[1] // 1000000


def _seeds() -> list[int]:
    ts: list[int] = [0, 0]
    clock_gettime(i32(1), ts)
    a: int = ts[1] + ts[0] * 1000003
    return [a & 2147483647, int(getpid())]
'@
$helperPattern = '(?s)def monotonic_millis\(\) -> int:\r?\n.*?(?=\r?\ndef _sync_dir)'
if (-not [regex]::IsMatch($text, $helperPattern)) {
    throw "tigr_fs clock helper methods do not match the audited compatibility shape"
}
$text = [regex]::Replace($text, $helperPattern, $newHelpers.TrimEnd(), 1)
Set-Content -LiteralPath $file -Value $text -NoNewline
Write-Output "tigr_fs_linux_compat: PASS"
