<#
.SYNOPSIS
  Builds a zip of one add-on in this repo, e.g. to attach to a GitHub release.

.DESCRIPTION
  The zip is made with `git archive` from the last commit, so it holds exactly the committed add-on folder
  (no .bak files, nothing from outside the folder) with the folder at the top: <AddOn>/<AddOn>.toc, ...
  Refuses when the add-on folder has uncommitted changes, when the zip for this version already exists,
  or when tools/lua_strcheck.py finds a problem in the add-on's Lua files.

.EXAMPLE
  .\tools\package_addon.ps1 -AddOn jnxldrQuietFishing    # -> dist\jnxldrQuietFishing-<version>.zip
#>
param(
    [Parameter(Mandatory)][string]$AddOn,
    [switch]$Force   # overwrite an existing zip of the same version
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$dir = Join-Path $root $AddOn
$toc = Join-Path $dir "$AddOn.toc"
if (-not (Test-Path $toc)) { throw "no $AddOn\$AddOn.toc in $root" }

$version = (Select-String -Path $toc -Pattern '^## Version:\s*(\S+)').Matches.Groups[1].Value
if (-not $version) { throw "no '## Version:' line in $toc" }

$dirty = git -C $root status --porcelain -- $AddOn
if ($dirty) { throw "uncommitted changes in $AddOn (the zip is built from the last commit; commit first):`n$($dirty -join "`n")" }

$lua = @(Get-ChildItem $dir -Filter *.lua -File | ForEach-Object FullName)
python (Join-Path $root "tools\lua_strcheck.py") $lua
if ($LASTEXITCODE -ne 0) { throw "lua_strcheck found problems" }

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist "$AddOn-$version.zip"
if ((Test-Path $zip) -and -not $Force) { throw "$zip exists (raise ## Version, or -Force)" }

git -C $root archive --format=zip --prefix="$AddOn/" -o $zip "HEAD:$AddOn"
if ($LASTEXITCODE -ne 0) { throw "git archive failed" }

Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [System.IO.Compression.ZipFile]::OpenRead($zip)
try { $files = $z.Entries | Where-Object { $_.Name } | ForEach-Object FullName } finally { $z.Dispose() }
$commit = git -C $root rev-parse --short HEAD
"$AddOn $version from commit $commit"
"zip    $zip ($([math]::Round((Get-Item $zip).Length / 1KB)) KB, $($files.Count) files)"
"sha256 $((Get-FileHash $zip).Hash.ToLower())"
$files | ForEach-Object { "  $_" }
