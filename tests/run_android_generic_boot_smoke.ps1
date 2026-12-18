$ErrorActionPreference = "Stop"

# Optional host smoke for the generic API 35 image already provisioned outside
# this repository. The AVD uses a temporary data partition and is never added
# to the default verification list because emulator startup is host-dependent.
$emu = $env:DAOMAIVM_ANDROID_EMULATOR
if ([string]::IsNullOrWhiteSpace($emu)) { $emu = "F:\Android_Build\emulator\emulator.exe" }
$avdHome = $env:DAOMAIVM_ANDROID_AVD_HOME
if ([string]::IsNullOrWhiteSpace($avdHome)) { $avdHome = "F:\Android_Build\avd" }
$avdName = $env:DAOMAIVM_ANDROID_AVD
if ([string]::IsNullOrWhiteSpace($avdName)) { $avdName = "tigr-x86-64-api35" }
$adb = $env:DAOMAIVM_ADB
if ([string]::IsNullOrWhiteSpace($adb)) { $adb = "F:\Android_Build\daomai-adb\adb.exe" }
$port = $env:DAOMAIVM_ANDROID_EMULATOR_PORT
if ([string]::IsNullOrWhiteSpace($port)) { $port = "5560" }
$bootTimeoutSeconds = 420
if (-not [string]::IsNullOrWhiteSpace($env:DAOMAIVM_ANDROID_BOOT_TIMEOUT_SECONDS)) {
    $parsedTimeout = 0
    if ([int]::TryParse($env:DAOMAIVM_ANDROID_BOOT_TIMEOUT_SECONDS, [ref]$parsedTimeout)) {
        $bootTimeoutSeconds = $parsedTimeout
    }
}
if ($bootTimeoutSeconds -lt 30) { $bootTimeoutSeconds = 30 }
if ($bootTimeoutSeconds -gt 900) { $bootTimeoutSeconds = 900 }
$serial = "emulator-$port"
$marker = Join-Path $PWD "work\android-generic-boot.marker"
$stdout = Join-Path $PWD "work\android-generic-boot.stdout.log"
$stderr = Join-Path $PWD "work\android-generic-boot.stderr.log"

if (-not (Test-Path -LiteralPath $emu -PathType Leaf)) {
    Write-Output "android_generic_boot_smoke: SKIP (emulator unavailable: $emu)"
    exit 0
}
if (-not (Test-Path -LiteralPath $adb -PathType Leaf)) {
    Write-Output "android_generic_boot_smoke: SKIP (adb unavailable: $adb)"
    exit 0
}
if (-not (Test-Path -LiteralPath (Join-Path $avdHome ($avdName + ".ini")) -PathType Leaf)) {
    Write-Output "android_generic_boot_smoke: SKIP (AVD registration unavailable: $avdName)"
    exit 0
}
$configPath = Join-Path $avdHome ($avdName + ".avd\config.ini")
if (Test-Path -LiteralPath $configPath -PathType Leaf) {
    $configText = Get-Content -LiteralPath $configPath -Raw
    $cpuMatch = [regex]::Match($configText, '(?m)^hw\.cpu\.arch=(.+)$')
    $hostArch = $env:PROCESSOR_ARCHITEW6432
    if ([string]::IsNullOrWhiteSpace($hostArch)) { $hostArch = $env:PROCESSOR_ARCHITECTURE }
    if ($cpuMatch.Success -and ($cpuMatch.Groups[1].Value.Trim() -eq "arm64" -or
            $cpuMatch.Groups[1].Value.Trim() -eq "aarch64") -and
            ($hostArch -eq "AMD64" -or $hostArch -eq "x86_64" -or $hostArch -eq "x86")) {
        Write-Output ("android_generic_boot_smoke: SKIP (AVD architecture " +
            $cpuMatch.Groups[1].Value.Trim() + " requires a matching ARM64 host; host=" + $hostArch + ")")
        exit 0
    }
}

New-Item -ItemType Directory -Force -Path (Split-Path $marker) | Out-Null
Remove-Item -LiteralPath $marker,$stdout,$stderr -Force -ErrorAction SilentlyContinue
$oldAvdHome = $env:ANDROID_AVD_HOME
$env:ANDROID_AVD_HOME = $avdHome
$process = $null
$passed = $false
try {
    $args = @(
        "-avd", $avdName, "-port", $port,
        "-no-window", "-no-audio", "-no-boot-anim",
        "-gpu", "swiftshader", "-no-snapshot", "-wipe-data"
    )
    $process = Start-Process -FilePath $emu -ArgumentList $args -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru -WindowStyle Hidden
    $deadline = (Get-Date).AddSeconds($bootTimeoutSeconds)
    $ready = $false
    $serialPattern = [regex]::Escape($serial)
    while ((Get-Date) -lt $deadline -and -not $process.HasExited) {
        # Some adb-compatible clients render the device table as one decorated
        # line instead of one record per line. Match the serial/state tokens,
        # not an end-of-line layout, while still requiring the exact device.
        $devices = ((& $adb devices 2>$null) -join "`n")
        if ($devices -match ("(^|\s)" + $serialPattern + "\s+device(\s|$)")) {
            $ready = $true
            break
        }
        Start-Sleep -Seconds 5
    }
    if ($process.HasExited -and -not $ready) {
        $detail = Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
        if ($null -eq $detail) { $detail = "" } else { $detail = $detail.Trim() }
        if ($detail -eq "") { $detail = Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue }
        if ($null -eq $detail) { $detail = "" } else { $detail = $detail.Trim() }
        if ($detail.Length -gt 500) { $detail = $detail.Substring($detail.Length - 500) }
        throw "Android emulator exited before ADB became ready (code=$($process.ExitCode)): $detail"
    }
    if (-not $ready) { throw "Android generic AVD did not reach ADB within $bootTimeoutSeconds seconds" }

    $boot = ""
    while ((Get-Date) -lt $deadline) {
        $boot = ((& $adb -s $serial shell getprop sys.boot_completed 2>$null) -join "").Trim()
        if ($boot -eq "1") { break }
        Start-Sleep -Seconds 2
    }
    if ($boot -ne "1") { throw "ADB appeared but sys.boot_completed=$boot" }
    $abi = ((& $adb -s $serial shell getprop ro.product.cpu.abi 2>$null) -join "").Trim()
    $release = ((& $adb -s $serial shell getprop ro.build.version.release 2>$null) -join "").Trim()
    "boot_completed=1 abi=$abi release=$release" | Set-Content -LiteralPath $marker -Encoding UTF8
    & daomai run --path . tests\android_generic_boot_integration.tg
    if ($LASTEXITCODE -ne 0) { throw "Tigr Android generic boot assertion failed: $LASTEXITCODE" }
    $passed = $true
    Write-Output "android_generic_boot_smoke: PASS serial=$serial abi=$abi release=$release"
}
finally {
    # The emulator wrapper may leave qemu-system-x86_64-headless alive. Match
    # only this AVD and port, then reap the child before the wrapper.
    $children = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
        $_.CommandLine -and
        $_.CommandLine -match [regex]::Escape($avdName) -and
        $_.CommandLine -match ('-port\s+' + [regex]::Escape($port))
    })
    foreach ($child in $children) {
        Stop-Process -Id ([int]$child.ProcessId) -Force -ErrorAction SilentlyContinue
    }
    if ($process -and -not $process.HasExited) {
        Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
    }
    if ($null -eq $oldAvdHome) { Remove-Item Env:ANDROID_AVD_HOME -ErrorAction SilentlyContinue }
    else { $env:ANDROID_AVD_HOME = $oldAvdHome }
    if ($passed) {
        Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue
    } else {
        Write-Output "android_generic_boot_smoke: retained logs stdout=$stdout stderr=$stderr"
    }
}
