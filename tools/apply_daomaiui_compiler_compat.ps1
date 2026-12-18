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
       'def QueryPerformanceCounter(out: list[int]) -> i32:' + "`r`n" +
       '    pass' + "`r`n`r`n" +
       '@extern("C", dll="kernel32.dll")' + "`r`n" +
       'def QueryPerformanceFrequency(out: list[int]) -> i32:' + "`r`n" +
       '    pass'
$new = '@extern("C", dll="kernel32.dll")' + "`r`n" +
       'def GetTickCount64() -> int:' + "`r`n" +
       '    pass'
$oldMethods = @'
def dui_win32_ticks() -> int:
    """`QueryPerformanceCounter` ticks."""
    t: list[int] = [0]
    QueryPerformanceCounter(t)
    return t[0]


def dui_win32_ticks_per_second() -> int:
    f: list[int] = [0]
    QueryPerformanceFrequency(f)
    if f[0] <= 0:
        return 1
    return f[0]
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
$normalized = $normalized.Replace('QueryPerformanceCounter', 'GetTickCount64')
Set-Content -LiteralPath $file -Value $normalized -NoNewline
Write-Output "daomaiui_compiler_compat: PASS"
