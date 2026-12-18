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
if ($text.Contains("def GetTickCount64() -> int:")) {
    Write-Output "daomaiui_compiler_compat: already applied"
    exit 0
}
$normalized = $text.Replace("`r`n", "`n")
$declPattern = '(?s)@extern\("C",\s*dll="kernel32\.dll"\)\s*def QueryPerformanceCounter\(out:\s*list\[int\]\)\s*->\s*i32\s*:\s*pass\s*@extern\("C",\s*dll="kernel32\.dll"\)\s*def QueryPerformanceFrequency\(out:\s*list\[int\]\)\s*->\s*i32\s*:\s*pass'
$declReplacement = @'
@extern("C", dll="kernel32.dll")
def GetTickCount64() -> int:
    pass
'@
if (-not [regex]::IsMatch($normalized, $declPattern)) {
    throw "DaoMaiUI Win32 clock declarations do not match the audited compatibility shape"
}
$normalized = [regex]::Replace($normalized, $declPattern, $declReplacement, 1)
$ticksPattern = '(?s)def dui_win32_ticks\(\)\s*->\s*int:\s*.*?(?=\ndef )'
$ticksReplacement = @'
def dui_win32_ticks() -> int:
    """Monotonic Win32 milliseconds."""
    return GetTickCount64()

'@
$normalized = [regex]::Replace($normalized, $ticksPattern, $ticksReplacement, 1)
$frequencyPattern = '(?s)def dui_win32_ticks_per_second\(\)\s*->\s*int:\s*.*?(?=\ndef |\z)'
$frequencyReplacement = @'
def dui_win32_ticks_per_second() -> int:
    return 1000
'@
$normalized = [regex]::Replace($normalized, $frequencyPattern, $frequencyReplacement, 1)
$normalized = $normalized.Replace('QueryPerformanceCounter', 'GetTickCount64')
Set-Content -LiteralPath $file -Value $normalized -NoNewline
Write-Output "daomaiui_compiler_compat: PASS"
