param([string]$ModuleRoot = "")

$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot -Parent
if ($ModuleRoot -eq "") {
    $ModuleRoot = Join-Path (Join-Path $repo "modules") "tigr_daomaiui"
}
$file = Join-Path (Join-Path (Join-Path $ModuleRoot "daomaiui") "platform") "win32.tg"
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
    throw "DaoMaiUI Win32 module was not installed: $file"
}
$text = Get-Content -LiteralPath $file -Raw
$old = '@extern("C", dll="kernel32.dll")' + "`r`n" +
       'def QueryPerformanceCounter(out: int) -> i32:' + "`r`n" +
       '    pass' + "`r`n`r`n" +
       '@extern("C", dll="kernel32.dll")' + "`r`n" +
       'def QueryPerformanceFrequency(out: int) -> i32:' + "`r`n" +
       '    pass'
$new = '@extern("C", dll="kernel32.dll")' + "`r`n" +
       'def GetTickCount64() -> int:' + "`r`n" +
       '    pass'
$oldMethods = @'
def dui_win32_ticks() -> int:
    """`QueryPerformanceCounter` ticks."""
    t: int = mem.alloc(16)
    QueryPerformanceCounter(t)
    value: int = mem.read_i64(t)
    mem.free(t)
    return value


def dui_win32_ticks_per_second() -> int:
    f: int = mem.alloc(16)
    QueryPerformanceFrequency(f)
    value: int = mem.read_i64(f)
    mem.free(f)
    if value <= 0:
        return 1
    return value
'@
$newMethods = @'
def dui_win32_ticks() -> int:
    """Monotonic Win32 milliseconds."""
    return GetTickCount64()


def dui_win32_ticks_per_second() -> int:
    return 1000
'@
if ($text.Contains("def GetTickCount64() -> int:")) {
    Write-Output "daomaiui_compiler_compat: already applied"
    exit 0
}
$normalized = $text.Replace("`r`n", "`n")
$oldNormalized = $old.Replace("`r`n", "`n")
if (-not $normalized.Contains($oldNormalized)) {
    throw "DaoMaiUI Win32 clock block does not match the audited v0.2.31 compatibility shape"
}
$normalized = $normalized.Replace($oldNormalized, $new.Replace("`r`n", "`n"))
$oldMethodsNormalized = $oldMethods.Replace("`r`n", "`n")
if (-not $normalized.Contains($oldMethodsNormalized)) {
    throw "DaoMaiUI Win32 clock methods do not match the audited v0.2.31 compatibility shape"
}
$normalized = $normalized.Replace($oldMethodsNormalized, $newMethods.Replace("`r`n", "`n"))
Set-Content -LiteralPath $file -Value $normalized -NoNewline
Write-Output "daomaiui_compiler_compat: PASS"
