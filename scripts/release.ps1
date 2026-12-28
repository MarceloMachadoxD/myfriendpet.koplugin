<#
.SYNOPSIS
  Builds the release zip of the MyFriend.PET plugin.

.DESCRIPTION
  Reads the version from _meta.lua, runs the busted tests (unless
  -SkipTests is used) and writes dist/myfriendpet.koplugin-v<version>.zip
  and a .sha256 file. The zip has a single root folder, myfriendpet.koplugin,
  so it can be extracted straight into KOReader's plugins/ folder.

  Only the files used at run time go in. Tests, scripts, steering and git
  files are left out. The user's saved game (myfriendpet.lua) never goes in.

  Works on Windows PowerShell 5.1 and PowerShell 7. Entry names use forward
  slashes, because Compress-Archive on 5.1 writes backslashes, which break
  on Kindle and Kobo.

  This file keeps its UTF-8 BOM so Windows PowerShell 5.1 reads it as UTF-8.

.EXAMPLE
  .\scripts\release.ps1
  .\scripts\release.ps1 -SkipTests
#>
[CmdletBinding()]
param(
    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$pluginDir = 'myfriendpet.koplugin'

# Files and folders that go in the zip (whitelist).
$files = @('_meta.lua', 'main.lua', 'COPYING', 'README.md', 'README.pt-BR.md')
$files += (Get-ChildItem -LiteralPath $root -File -Filter 'mfp_*.lua' | Sort-Object Name |
    ForEach-Object { $_.Name })
$folders = @('monsters', 'l10n')

# Version from _meta.lua: version = "x.y.z"
$meta = Get-Content -Raw -LiteralPath (Join-Path $root '_meta.lua')
if ($meta -notmatch 'version\s*=\s*"([^"]+)"') {
    throw 'Could not find the version in _meta.lua.'
}
$version = $Matches[1]
Write-Host "Version: $version"

foreach ($f in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $f) -PathType Leaf)) {
        throw "Missing file: $f"
    }
}
foreach ($d in $folders) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $d) -PathType Container)) {
        throw "Missing folder: $d"
    }
}

# Warn about uncommitted changes (the zip would not match the tag).
$git = Get-Command git -ErrorAction SilentlyContinue
if ($git) {
    $dirty = & git -C $root status --porcelain
    if ($dirty) {
        Write-Warning 'There are uncommitted changes. Commit them before publishing.'
    }
}

if (-not $SkipTests) {
    $busted = Get-Command busted -ErrorAction SilentlyContinue
    if (-not $busted) {
        throw 'busted not found. Install it or use -SkipTests.'
    }
    Write-Host 'Running tests...'
    Push-Location $root
    try {
        & busted
        if ($LASTEXITCODE -ne 0) { throw 'Tests failed. Release not built.' }
    } finally {
        Pop-Location
    }
}

# Build the (source path, entry name) pairs.
$entries = New-Object System.Collections.Generic.List[object]
foreach ($f in $files) {
    $entries.Add(@{ Path = (Join-Path $root $f); Name = "$pluginDir/$f" })
}
foreach ($d in $folders) {
    $base = (Join-Path $root $d)
    Get-ChildItem -LiteralPath $base -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($root.Length).TrimStart('\', '/') -replace '\\', '/'
        $entries.Add(@{ Path = $_.FullName; Name = "$pluginDir/$rel" })
    }
}

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$zipPath = Join-Path $dist "myfriendpet.koplugin-v$version.zip"
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($e in ($entries | Sort-Object { $_.Name })) {
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zip, $e.Path, $e.Name, [System.IO.Compression.CompressionLevel]::Optimal)
    }
} finally {
    $zip.Dispose()
}

$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLower()
$hashPath = "$zipPath.sha256"
# One line "<hash>  <file>", readable by sha256sum -c.
[System.IO.File]::WriteAllText($hashPath, "$hash  $(Split-Path -Leaf $zipPath)`n")

Write-Host ''
Write-Host "Built: $zipPath"
Write-Host "SHA256: $hash"
Write-Host "Files: $($entries.Count)"
Write-Host ''
Write-Host 'To publish (GitHub CLI):'
Write-Host "  git tag v$version; git push origin v$version"
Write-Host "  gh release create v$version `"$zipPath`" `"$hashPath`" --title `"v$version`" --generate-notes"
