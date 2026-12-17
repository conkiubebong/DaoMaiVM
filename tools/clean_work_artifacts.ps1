param(
    [switch]$WhatIf
)

$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\work'))
$keep = @(
    'data',
    'research',
    'workspace.json',
    'data-root.txt',
    'alpine-virt-3.25.1-x86_64.iso',
    'alpine-virt-3.25.1-x86_64.iso.sha256'
)

$targets = @(Get-ChildItem -LiteralPath $root -Force | Where-Object { $keep -notcontains $_.Name })
foreach ($item in $targets) {
    $resolved = [IO.Path]::GetFullPath($item.FullName)
    if ([IO.Path]::GetDirectoryName($resolved) -ne $root) {
        throw "Refusing unexpected target: $resolved"
    }
    if ($WhatIf) {
        Write-Host "WOULD_REMOVE $resolved"
    } else {
        Remove-Item -LiteralPath $resolved -Recurse -Force -ErrorAction Stop
    }
}

if ($WhatIf) {
    Write-Host ("CANDIDATES={0}" -f $targets.Count)
} else {
    Write-Host ("REMOVED={0}" -f $targets.Count)
    Write-Host 'PRESERVED:'
    Get-ChildItem -LiteralPath $root -Force | Select-Object -ExpandProperty Name
}
