param(
    [string]$Daomai = "daomai",
    [Alias("Compiler")]
    [string]$MemoryCompiler = "",
    [string]$RuntimePath = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent

if ($MemoryCompiler -ne "") {
    $Daomai = $MemoryCompiler
}

function Get-Live([string]$source) {
    $oldErrorAction = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $runArgs = @("run", "--native", "--path", $root)
    if ($RuntimePath -ne "") { $runArgs += @("--path", $RuntimePath) }
    $runArgs += @("--mem-stats", $source)
    if ($RuntimePath -ne "") { Push-Location $RuntimePath }
    try {
        $text = (& $Daomai @runArgs 2>&1 | Out-String)
    } finally {
        if ($RuntimePath -ne "") { Pop-Location }
    }
    $ErrorActionPreference = $oldErrorAction
    if ($LASTEXITCODE -ne 0) { throw "memory workload failed: $source`n$text" }
    # A workload may print informational memory-related lines before the final
    # counters.  Always parse the last complete `mem:` record and return only
    # its live field; returning a Match/pipeline value here can be coerced by
    # PowerShell into unrelated numeric output from the workload.
    $memoryRecords = [regex]::Matches($text, "mem: alloc=(\d+) free=(\d+) live=(-?\d+)(?:\s|$)")
    if ($memoryRecords.Count -eq 0) { throw "memory counters missing: $source`n$text" }
    $match = $memoryRecords[$memoryRecords.Count - 1]
    $liveText = $match.Groups[3].Value
    $live = 0L
    if (-not [int64]::TryParse($liveText, [Globalization.NumberStyles]::Integer,
            [Globalization.CultureInfo]::InvariantCulture, [ref]$live)) {
        throw "memory live counter is not an integer: $source`n$liveText"
    }
    return $live
}

$single = Get-Live (Join-Path $root "tests/test_manager.tg")
$churn = Get-Live (Join-Path $root "tests/test_manager_churn.tg")
$shapes = Get-Live (Join-Path $root "tests/test_memory_shapes.tg")
$mmio = Get-Live (Join-Path $root "tests/test_devices.tg")
Write-Host "memory_audit: single_live=$single churn_live=$churn wide_shape_live=$shapes mmio_fixed_live=$mmio"
if ($churn -gt ($single * 10)) {
    Write-Host "memory_audit: FAIL compiler/runtime retains churn allocations"
    throw "compiler/runtime retains churn allocations"
}
if ($shapes -gt 0) {
    Write-Host "memory_audit: FAIL wide object shape retains allocations"
    throw "wide object shape retains allocations"
}
if ($mmio -gt 8) {
    Write-Host "memory_audit: FAIL fixed MMIO callback footprint grew beyond baseline"
    throw "fixed MMIO callback footprint grew beyond baseline"
}
Write-Host "memory_audit: PASS no material churn multiplier"
