param(
    [string]$Compiler = '',
    [string]$CompilerTests = '',
    [switch]$AllowSkip
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$compilerTests = if ($CompilerTests -ne '') {
    [IO.Path]::GetFullPath($CompilerTests)
} else {
    [IO.Path]::GetFullPath((Join-Path $root '..\Tigr\compiler\tests\check_mem.ps1'))
}
$explicit = if ($Compiler -ne '') { $Compiler } else { $env:DAOMAI_MEMORY_COMPILER }
$candidates = @()
if ($explicit) { $candidates += $explicit }
$candidates += @(
    'E:\github\Tigr\work\daomai-source-current.exe',
    (Join-Path $root '..\Tigr\work\daomai-source-current.exe')
)
$compiler = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
if (-not (Test-Path -LiteralPath $compilerTests -PathType Leaf)) {
    $message = "official Tigr check_mem.ps1 not found: $compilerTests"
    if ($AllowSkip) { Write-Output "compiler_memory_gate: SKIP ($message)"; exit 0 }
    throw "compiler_memory_gate: FAIL ($message; pass -AllowSkip only for a developer compatibility run)"
}
if (-not $compiler) {
    $message = 'source-built compiler not found; set DAOMAI_MEMORY_COMPILER or pass -Compiler'
    if ($AllowSkip) { Write-Output "compiler_memory_gate: SKIP ($message)"; exit 0 }
    throw "compiler_memory_gate: FAIL ($message; pass -AllowSkip only for a developer compatibility run)"
}
Write-Output "compiler_memory_gate: running $compiler"
$gateArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $compilerTests, '-Tigr', $compiler, '-RunTimeoutSeconds', '120')
& powershell @gateArgs
$firstExit = $LASTEXITCODE
if ($firstExit -ne 0) {
    # The official driver can publish its child images just after returning on
    # Windows (the output already says `win-mem5: OK`, but the file is not yet
    # visible). Retry once after a bounded settle period; persistent ownership
    # or runtime failures still fail the gate.
    Write-Output "compiler_memory_gate: retrying after official exit $firstExit (bounded Windows image-settle retry)"
    Start-Sleep -Milliseconds 750
    & powershell @gateArgs
    $secondExit = $LASTEXITCODE
    if ($secondExit -ne 0) { throw "official compiler memory gate failed with exit codes $firstExit, $secondExit" }
}
Write-Output 'compiler_memory_gate: PASS (official 27-program ownership suite)'
