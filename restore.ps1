<#
.SYNOPSIS
    Restores the original Steam Portal 2 DLLs backed up by install.ps1.
.PARAMETER Portal2Path
    Path to your Portal 2 install directory (defaults to C:\Program Files (x86)\Steam\steamapps\common\Portal 2).
#>
[CmdletBinding()]
param(
    [string]$Portal2Path = 'C:\Program Files (x86)\Steam\steamapps\common\Portal 2'
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path (Join-Path $Portal2Path 'portal2.exe'))) {
    throw "Could not find portal2.exe in '$Portal2Path'. Pass -Portal2Path with your Portal 2 install folder."
}

$pairs = @(
    @{ Backup = Join-Path $Portal2Path 'bin\_backup_orig';         Target = Join-Path $Portal2Path 'bin' },
    @{ Backup = Join-Path $Portal2Path 'portal2\bin\_backup_orig'; Target = Join-Path $Portal2Path 'portal2\bin' }
)

$restored = 0
foreach ($p in $pairs) {
    if (-not (Test-Path $p.Backup)) {
        Write-Warning "Backup directory not found: $($p.Backup)"
        continue
    }
    foreach ($f in (Get-ChildItem $p.Backup -Filter '*.dll' -File)) {
        $dst = Join-Path $p.Target $f.Name
        Copy-Item -Path $f.FullName -Destination $dst -Force
        Write-Host "  RESTORED $($dst.Substring($Portal2Path.Length + 1))"
        $restored++
    }
}

if ($restored -eq 0) {
    Write-Warning "No backed-up DLLs were found to restore. You can also use Steam 'Verify integrity of game files'."
} else {
    Write-Host "`nRestored $restored original Steam DLL(s)." -ForegroundColor Green
}
