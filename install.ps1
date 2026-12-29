<#
.SYNOPSIS
    Installs Better Portal 2 (20 cohesive Windows x86 DLLs) into a Steam Portal 2 directory.
.DESCRIPTION
    Safely backs up all 20 original Steam DLLs into bin\_backup_orig and portal2\bin\_backup_orig
    (never overwriting existing backups), copies the optimized DLLs, and verifies SHA-256 checksums.
.PARAMETER Portal2Path
    Path to your Portal 2 install directory (defaults to C:\Program Files (x86)\Steam\steamapps\common\Portal 2).
#>
[CmdletBinding()]
param(
    [string]$Portal2Path = 'C:\Program Files (x86)\Steam\steamapps\common\Portal 2'
)

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not (Test-Path (Join-Path $Portal2Path 'portal2.exe'))) {
    throw "Could not find portal2.exe in '$Portal2Path'. Pass -Portal2Path with your Portal 2 install folder."
}

$sumsFile = Join-Path $scriptDir 'SHA256SUMS.txt'
if (-not (Test-Path $sumsFile)) {
    throw "Missing SHA256SUMS.txt in '$scriptDir'."
}

function Get-FileSha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = [System.IO.File]::OpenRead($Path)
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLower()
    } finally {
        $fs.Dispose()
        $sha.Dispose()
    }
}

$entries = @()
foreach ($line in (Get-Content $sumsFile)) {
    $trimmed = $line.Trim()
    if (-not $trimmed) { continue }
    if ($trimmed -match '^([0-9a-fA-F]{64})\s+(.+)$') {
        $entries += @{ Hash = $matches[1].ToLower(); Rel = $matches[2].Trim() }
    }
}

if ($entries.Count -ne 20) {
    throw "Expected 20 entries in SHA256SUMS.txt, found $($entries.Count)."
}

Write-Host "Installing Better Portal 2 into: $Portal2Path" -ForegroundColor Cyan

# Ensure backup directories exist
$binBackup  = Join-Path $Portal2Path 'bin\_backup_orig'
$gameBackup = Join-Path $Portal2Path 'portal2\bin\_backup_orig'
New-Item -ItemType Directory -Force -Path $binBackup, $gameBackup | Out-Null

# 1. Verify source DLLs before touching the install
foreach ($e in $entries) {
    $src = Join-Path $scriptDir ($e.Rel -replace '/', '\')
    if (-not (Test-Path $src)) {
        throw "Missing package file: $src"
    }
    $actual = Get-FileSha256 $src
    if ($actual -ne $e.Hash) {
        throw "Checksum mismatch on package file $($e.Rel)! Expected $($e.Hash), got $actual."
    }
}
Write-Host "Verified all 20 package DLL checksums." -ForegroundColor Green

# 2. Back up originals (never overwriting existing backups) and install
$backedUp = 0
foreach ($e in $entries) {
    $relWin = $e.Rel -replace '/', '\'
    $src    = Join-Path $scriptDir $relWin
    $dst    = Join-Path $Portal2Path $relWin
    $parent = Split-Path $dst -Parent
    $leaf   = Split-Path $dst -Leaf
    $bak    = Join-Path (Join-Path $parent '_backup_orig') $leaf

    if ((Test-Path $dst) -and -not (Test-Path $bak)) {
        Copy-Item -Path $dst -Destination $bak
        $backedUp++
    }

    Copy-Item -Path $src -Destination $dst -Force
    $installedHash = Get-FileSha256 $dst
    if ($installedHash -ne $e.Hash) {
        throw "Post-copy checksum verification failed for $relWin!"
    }
    Write-Host ("  INSTALLED {0,-28} sha256={1}" -f $e.Rel, $installedHash.Substring(0, 12))
}

Write-Host "`nDone! Installed all 20 Better Portal 2 DLLs ($backedUp new original backup(s) created)." -ForegroundColor Green
Write-Host "To revert to stock Steam files at any time, run: .\restore.ps1 -Portal2Path `"$Portal2Path`""
