<#
.SYNOPSIS
Sets the version of the checkout in every manifest that scripts\build-release.ps1 checks,
and opens a matching CHANGELOG.md section.
.DESCRIPTION
Accepts X.Y.Z, X.Y.Z-beta.N or X.Y.Z-rc.N (the forms build-release.ps1 allows). For a
prerelease, the CHANGELOG.md section of the base X.Y.Z is kept and no new section is
added; build-release.ps1 already accepts that. For a stable version, a section must exist
at the top of CHANGELOG.md; with -Title it is added when missing.
.PARAMETER Version
New version, without the leading v.
.PARAMETER Title
Heading text for a new CHANGELOG.md section (stable versions only).
.PARAMETER Check
Only report whether all manifests agree on the current version; exit 1 when they do not.
.EXAMPLE
.\scripts\bump-version.ps1 -Version 0.7.7 -Title "Fork: ported larp-more-better optimizations"
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Version,
    [string]$Title,
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
$repo = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName

function Read-LauncherVersion([string]$Path) {
    $text = Get-Content -Raw -LiteralPath $Path
    $packages = @($text -csplit '(?m)^(?=\[)' | Where-Object {
        $_ -cmatch '^(?:\[package\]|\[\[package\]\])\s' -and $_ -cmatch '(?m)^name\s*=\s*"larp-launcher"\s*$'
    })
    if ($packages.Count -ne 1 -or $packages[0] -cnotmatch '(?m)^version\s*=\s*"([^"]+)"\s*$') {
        throw "Expected one larp-launcher package with a version in '$Path'."
    }
    $Matches[1]
}

function Read-LockVersion([string]$Path, [string]$Name) {
    $text = Get-Content -Raw -LiteralPath $Path
    $pattern = '(?ms)^name = "' + [regex]::Escape($Name) + '"\r?\nversion = "([^"]+)"'
    $m = [regex]::Match($text, $pattern)
    if (-not $m.Success) { throw "Package '$Name' not found in '$Path'." }
    $m.Groups[1].Value
}

function Read-AppVersion([string]$Path) {
    $text = Get-Content -Raw -LiteralPath $Path
    $m = [regex]::Match($text, '(?ms)^\[package\]\r?\n(?:[^\[]*?)version = "([^"]+)"')
    if (-not $m.Success) { throw "No [package] version in '$Path'." }
    $m.Groups[1].Value
}

function Get-Current {
    [ordered]@{
        'apps/larp/Cargo.toml' = Read-AppVersion (Join-Path $repo 'apps\larp\Cargo.toml')
        'Cargo.lock (larp)' = Read-LockVersion (Join-Path $repo 'Cargo.lock') 'larp'
        'launcher/src-tauri/Cargo.toml' = Read-LauncherVersion (Join-Path $repo 'launcher\src-tauri\Cargo.toml')
        'launcher/src-tauri/Cargo.lock' = Read-LauncherVersion (Join-Path $repo 'launcher\src-tauri\Cargo.lock')
        'launcher/src-tauri/tauri.conf.json' = (Get-Content -Raw -LiteralPath (Join-Path $repo 'launcher\src-tauri\tauri.conf.json') | ConvertFrom-Json).version
        'launcher/package.json' = (Get-Content -Raw -LiteralPath (Join-Path $repo 'launcher\package.json') | ConvertFrom-Json).version
        'CHANGELOG.md' = ([regex]::Match((Get-Content -Raw -LiteralPath (Join-Path $repo 'CHANGELOG.md')), '(?m)^## (\d\S*)')).Groups[1].Value
    }
}

function Write-Utf8NoBom([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($false)))
}

$current = Get-Current
if ($Check) {
    $bad = $false
    foreach ($key in $current.Keys) {
        $value = $current[$key]
        $mark = if ($key -eq 'CHANGELOG.md') { ' ' } else { '' }
        Write-Host ("{0,-38} {1}" -f $key, $value)
    }
    $base = ($current['launcher/src-tauri/Cargo.toml'] -split '-', 2)[0]
    foreach ($key in $current.Keys) {
        if ($key -eq 'CHANGELOG.md') {
            $ok = $current[$key] -eq $current['launcher/src-tauri/Cargo.toml'] -or
                  ($current['launcher/src-tauri/Cargo.toml'] -match '-(?:beta|rc)\.\d+$' -and $current[$key] -eq $base)
        } else {
            $ok = $current[$key] -eq $current['launcher/src-tauri/Cargo.toml']
        }
        if (-not $ok) { Write-Host "MISMATCH: $key = $($current[$key])"; $bad = $true }
    }
    if ($bad) { exit 1 }
    Write-Host 'All manifests agree.'
    exit 0
}

if (-not $Version) { throw 'Pass -Version X.Y.Z (or X.Y.Z-beta.N / X.Y.Z-rc.N).' }
if ($Version -cnotmatch '^\d+\.\d+\.\d+(?:-(?:beta|rc)\.\d+)?$') { throw "Version must be X.Y.Z, X.Y.Z-beta.N or X.Y.Z-rc.N, got '$Version'." }
$old = $current['launcher/src-tauri/Cargo.toml']
$base = ($Version -split '-', 2)[0]

# launcher/src-tauri/Cargo.toml and Cargo.lock: only the larp-launcher package.
$path = Join-Path $repo 'launcher\src-tauri\Cargo.toml'
$text = Get-Content -Raw -LiteralPath $path
$new = [regex]::Replace($text, '(?m)(^name\s*=\s*"larp-launcher"\s*\r?\nversion\s*=\s*")[^"]+(")', { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }, 1)
if ($new -eq $text) { throw "Could not update larp-launcher version in launcher/src-tauri/Cargo.toml." }
Write-Utf8NoBom $path $new

$path = Join-Path $repo 'launcher\src-tauri\Cargo.lock'
$text = Get-Content -Raw -LiteralPath $path
$new = [regex]::Replace($text, '(?ms)(^name = "larp-launcher"\r?\nversion = ")[^"]+(")', { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }, 1)
if ($new -eq $text) { throw "Could not update larp-launcher version in launcher/src-tauri/Cargo.lock." }
Write-Utf8NoBom $path $new

# launcher/src-tauri/tauri.conf.json: top-level "version".
$path = Join-Path $repo 'launcher\src-tauri\tauri.conf.json'
$text = Get-Content -Raw -LiteralPath $path
$new = [regex]::Replace($text, '(?m)^(\s*"version"\s*:\s*")[^"]+(")', { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }, 1)
if ($new -eq $text) { throw 'Could not update version in launcher/src-tauri/tauri.conf.json.' }
Write-Utf8NoBom $path $new

# launcher/package.json: top-level "version".
$path = Join-Path $repo 'launcher\package.json'
$text = Get-Content -Raw -LiteralPath $path
$new = [regex]::Replace($text, '(?m)^(\s*"version"\s*:\s*")[^"]+(")', { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }, 1)
if ($new -eq $text) { throw 'Could not update version in launcher/package.json.' }
Write-Utf8NoBom $path $new

# apps/larp/Cargo.toml and Cargo.lock: the larp package, for a consistent version string.
$path = Join-Path $repo 'apps\larp\Cargo.toml'
$text = Get-Content -Raw -LiteralPath $path
$new = [regex]::Replace($text, '(?ms)(^\[package\]\r?\n(?:[^\[]*?)version = ")[^"]+(")', { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }, 1)
if ($new -eq $text) { throw 'Could not update version in apps/larp/Cargo.toml.' }
Write-Utf8NoBom $path $new

$path = Join-Path $repo 'Cargo.lock'
$text = Get-Content -Raw -LiteralPath $path
$new = [regex]::Replace($text, '(?ms)(^name = "larp"\r?\nversion = ")[^"]+(")', { param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value }, 1)
if ($new -eq $text) { throw 'Could not update version in Cargo.lock.' }
Write-Utf8NoBom $path $new

# CHANGELOG.md: a new version (or prerelease base) needs its own top section.
$path = Join-Path $repo 'CHANGELOG.md'
$text = Get-Content -Raw -LiteralPath $path
$top = ([regex]::Match($text, '(?m)^## (\d\S*)')).Groups[1].Value
if ($top -ne $base) {
    if (-not $Title) { throw "CHANGELOG.md's top section is $top; pass -Title to open a new $base section or write it yourself." }
    $head = "# Changelog`r`n`r`n## $base - $Title`r`n`r`n"
    $text = [regex]::Replace($text, '^# Changelog\r?\n\r?\n', $head, 1)
    Write-Utf8NoBom $path $text
}

Write-Host "Version $old -> $Version"
& (Join-Path $PSScriptRoot 'bump-version.ps1') -Check
if ($LASTEXITCODE -ne 0) { throw 'Manifests still disagree after the bump.' }
