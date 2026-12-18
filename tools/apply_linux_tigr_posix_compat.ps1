param([string]$ModuleRoot = "")

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
if ($ModuleRoot -eq "") {
    $ModuleRoot = Join-Path (Join-Path $repo "modules") "tigr_posix"
}
$file = Join-Path (Join-Path $ModuleRoot "posix") "__init__.tg"
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
    throw "tigr_posix Linux module was not installed: $file"
}
$text = (Get-Content -LiteralPath $file -Raw).Replace("`r`n", "`n")
if ($text.Contains("def _c_clock_gettime(clock: i32, ts: list[int]) -> i32:")) {
    Write-Output "tigr_posix_linux_compat: already applied"
    exit 0
}
$oldDecl = 'def _c_clock_gettime(clock: i32, ts: int) -> i32:'
$newDecl = 'def _c_clock_gettime(clock: i32, ts: list[int]) -> i32:'
if (-not $text.Contains($oldDecl)) { throw "tigr_posix clock_gettime declaration does not match the audited compatibility shape" }
$text = $text.Replace($oldDecl, $newDecl)
$oldBody = @'
def posix_clock_ns(clock: int) -> int:
    """clock_gettime in nanoseconds (CLOCK_MONOTONIC, CLOCK_REALTIME, CLOCK_BOOTTIME); -errno."""
    b: int = posix_alloc(16)
    r: int = int(_c_clock_gettime(i32(clock), b))
    e: int = posix_errno()
    ns: int = mem.read_i64(b) * 1000000000 + mem.read_i64(b + 8)
    posix_free(b)
    if r != 0:
        return -e
    return ns
'@
$newBody = @'
def posix_clock_ns(clock: int) -> int:
    """clock_gettime in nanoseconds (CLOCK_MONOTONIC, CLOCK_REALTIME, CLOCK_BOOTTIME); -errno."""
    ts: list[int] = [0, 0]
    r: int = int(_c_clock_gettime(i32(clock), ts))
    e: int = posix_errno()
    ns: int = ts[0] * 1000000000 + ts[1]
    if r != 0:
        return -e
    return ns
'@
if (-not $text.Contains($oldBody)) { throw "tigr_posix clock helper does not match the audited compatibility shape" }
$text = $text.Replace($oldBody, $newBody)
Set-Content -LiteralPath $file -Value $text -NoNewline
Write-Output "tigr_posix_linux_compat: PASS"
