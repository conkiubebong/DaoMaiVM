param(
    [string]$Daomai = "daomai",
    [string]$MemoryCompiler = "",
    [string]$CompilerTests = "",
    [switch]$SkipLive,
    [switch]$IncludeAndroidGeneric,
    [switch]$IncludeAndroidArm64Tcg
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$failed = @()

if ($MemoryCompiler -eq "" -and -not [string]::IsNullOrWhiteSpace($env:DAOMAIVM_MEMORY_COMPILER)) {
    $MemoryCompiler = $env:DAOMAIVM_MEMORY_COMPILER
}
if ($CompilerTests -eq "" -and -not [string]::IsNullOrWhiteSpace($env:DAOMAIVM_COMPILER_TESTS)) {
    $CompilerTests = $env:DAOMAIVM_COMPILER_TESTS
}

function Invoke-Gate([string]$name, [scriptblock]$action) {
    Write-Host ("RUN " + $name)
    try {
        & $action
        # The action is usually another PowerShell script. LASTEXITCODE is
        # process-global and can be stale after such a call; `$?` reflects the
        # result of the action itself and also becomes false for a failed native
        # command invoked by that action.
        if (-not $?) {
            $script:failed += $name
            Write-Host ("FAIL " + $name)
        } else {
            Write-Host ("PASS " + $name)
        }
    } catch {
        $script:failed += $name
        Write-Host ("FAIL " + $name + ": " + $_.Exception.Message)
    }
}

Push-Location $root
try {
    Invoke-Gate "all Tigr tests" {
        & (Join-Path $root "run_tests.ps1") -Daomai $Daomai
    }

    if ($MemoryCompiler -ne "") {
        Invoke-Gate "DaoMaiVM memory audit" {
            & (Join-Path $root "tests\run_memory_audit.ps1") -Daomai $MemoryCompiler
        }
    } else {
        Write-Host "SKIP DaoMaiVM memory audit (source-built compiler not found; pass -MemoryCompiler)"
    }

    $windows = @(
        "run_fs_windows_smoke.ps1",
        "verify_daomaivm_ui_mcp_source.ps1",
        "verify_daomaiui_mcp_source.ps1",
        "run_ui_profiles_smoke.ps1",
        "run_compiler_memory_gate.ps1",
        "run_mcp_windows_smoke.ps1",
        "run_daomaiui_mcp_smoke.ps1",
        "run_daomaiui_workspace_env_smoke.ps1",
        "run_android_sparse_native_smoke.ps1",
        "run_android_sparse_worker_smoke.ps1",
        "run_android_sparse_worker_large_guard.ps1",
        "run_android_adb_worker_smoke.ps1",
        "run_android_ap_worker_smoke.ps1",
        "run_external_android_system_smoke.ps1",
        "run_real_android_import_windows.ps1",
        "run_launcher_smoke.ps1",
        "benchmark_startup.ps1",
        "run_macos_helper_check.ps1",
        "run_macos_helper_protocol_smoke.ps1",
        "verify_macos_native_source.ps1",
        "run_portable_targets.ps1",
        "run_qemu_arch_smoke.ps1",
        "run_qemu_iso_smoke.ps1",
        "run_qemu_kernel_boot_smoke.ps1",
        "run_qemu_mcp_smoke.ps1",
        "run_qemu_network_smoke.ps1",
        "run_qemu_whpx_probe.ps1",
        "run_qemu_whpx_smoke.ps1",
        "run_native_vmm_probe.ps1",
        "run_cloud_hypervisor_source_probe.ps1",
        "run_crosvm_windows_source_probe.ps1",
        "run_crosvm_windows_live_smoke.ps1",
        "run_crosvm_windows_control_smoke.ps1",
        "run_qemu_profile_smoke.ps1",
        "run_qemu_smoke.ps1",
        "run_real_system_storage_windows.ps1",
        "run_workspace_windows_smoke.ps1"
    )
    if ($IncludeAndroidGeneric) {
        $windows += "run_android_generic_boot_smoke.ps1"
    }
    if ($IncludeAndroidArm64Tcg) {
        $windows += "run_android_arm64_tcg_smoke.ps1"
    }
    foreach ($scriptName in $windows) {
        Invoke-Gate $scriptName {
            $scriptPath = Join-Path $root ("tests\" + $scriptName)
            if ($scriptName -eq "run_compiler_memory_gate.ps1" -and $MemoryCompiler -ne "") {
                if ($CompilerTests -ne "") {
                    & $scriptPath -Compiler $MemoryCompiler -CompilerTests $CompilerTests
                } else {
                    & $scriptPath -Compiler $MemoryCompiler
                }
            } else {
                & $scriptPath
            }
        }
    }

    $portable = @(
        "run_linux_guest_exec_smoke.ps1",
        "run_linux_mcp_compile.ps1",
        "run_linux_process_smoke.ps1",
        "run_macos_control_compile.ps1",
        "run_macos_mcp_compile.ps1",
        "run_macos_process_compile.ps1",
        "run_storage_linux_smoke.ps1",
        "run_workspace_linux_smoke.ps1"
    )
    if (-not $SkipLive) {
        $portable += @("run_linux_qemu_live_smoke.ps1", "run_linux_qemu_nat_live_smoke.ps1", "run_linux_kvm_smoke.ps1", "run_linux_mcp_live_smoke.ps1")
    }
    foreach ($scriptName in $portable) {
        Invoke-Gate $scriptName {
            & (Join-Path $root ("tests\" + $scriptName))
        }
    }
} finally {
    Pop-Location
}

if ($failed.Count -gt 0) {
    Write-Host ("FULL_VERIFICATION: FAIL (" + ($failed -join ", ") + ")")
    exit 1
}
Write-Host "FULL_VERIFICATION: PASS"
exit 0
