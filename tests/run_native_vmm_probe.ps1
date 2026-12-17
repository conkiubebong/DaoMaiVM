$ErrorActionPreference = "Stop"

function Resolve-NativeVmm([string] $name) {
    $command = Get-Command $name -ErrorAction SilentlyContinue
    if ($null -ne $command) { return $command.Source }
    $candidates = @(
        (Join-Path $PWD ("work\runtime\" + $name + ".exe")),
        (Join-Path $PWD ("work\research\crosvm-target-win-gpu\release\" + $name + ".exe")),
        (Join-Path $PWD ("work\research\cloud-hypervisor\target\release\" + $name + ".exe"))
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Test-NativeVmm([string] $name, [string[]] $arguments) {
    $path = Resolve-NativeVmm $name
    if ($null -eq $path) {
        Write-Output "native_vmm_probe: SKIP $name unavailable"
        return
    }
    $safe = ($name -replace '[^A-Za-z0-9_-]', '_')
    $stdout = Join-Path $PWD ("work\" + $safe + "-probe.stdout.log")
    $stderr = Join-Path $PWD ("work\" + $safe + "-probe.stderr.log")
    Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue
    $child = Start-Process -FilePath $path -ArgumentList $arguments -PassThru -WindowStyle Hidden `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $child.WaitForExit()
    $exit = [int]$child.ExitCode
    $output = ((Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue) +
        (Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue))
    if ($exit -ne 0) {
        throw "$name was found but rejected its capability probe: $output"
    }
    Write-Output "native_vmm_probe: PASS $name executable=$path"
}

# This is deliberately only an executable/API probe. A real VM launch needs a
# compatible kernel/initramfs and host accelerator, so it belongs to the
# host-specific runtime gates and must not be faked with --help.
Test-NativeVmm "crosvm" @("--help")
Test-NativeVmm "cloud-hypervisor" @("--version")
