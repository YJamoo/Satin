<#
    Copies the addon into the game so it can be tested, leaving the
    repository where it is.

    The repository used to live in the AddOns folder itself, which worked
    until the CurseForge app installed the published build over the top of
    it and took the working copy with it. The game only ever reads a copy
    made by this script now, so the app is free to do as it likes.

    Usage, from anywhere:

        pwsh path\to\tools\deploy.ps1

    Add -AddOnsPath to deploy somewhere other than the Forever install.
#>

[CmdletBinding()]
param(
    [string] $AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
)

$ErrorActionPreference = "Stop"

# The folder WoW loads has to match the .toc inside it, so it is named here
# rather than taken from the repository folder, which may be called anything.
$AddOnName = "SatinTracker"

$repo = Split-Path -Parent $PSScriptRoot
$dest = Join-Path $AddOnsPath $AddOnName

# Only what the addon loads. Artwork, packaging rules and this script itself
# are repository furniture and have no business in the game folder.
$files = @(
    "SatinTracker.toc",
    "Data.lua",
    "Core.lua",
    "UI.lua",
    "Bar.lua",
    "Minimap.lua"
)

foreach ($f in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $repo $f))) {
        throw "Missing from the repository: $f"
    }
}

if (-not (Test-Path -LiteralPath $AddOnsPath)) {
    throw "No AddOns folder at $AddOnsPath"
}

if (-not (Test-Path -LiteralPath $dest)) {
    New-Item -ItemType Directory -Path $dest | Out-Null
}

# The CurseForge packager fills this token in when it builds a release. A
# local copy gets the commit it was built from instead, so the addon list
# says which build is actually loaded rather than showing the raw token.
$version = & git -C $repo describe --tags --always 2>$null
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($version)) {
    $version = "dev"
}
$version = "$version".Trim()

foreach ($f in $files) {
    $src = Join-Path $repo $f
    $out = Join-Path $dest $f
    if ($f -eq "SatinTracker.toc") {
        $toc = Get-Content -LiteralPath $src -Raw
        $toc = $toc -replace '@project-version@', $version
        # No BOM: the client reads the .toc byte by byte and a mark at the
        # front of it is read as part of the first directive's name.
        [System.IO.File]::WriteAllText($out, $toc, (New-Object System.Text.UTF8Encoding $false))
    } else {
        Copy-Item -LiteralPath $src -Destination $out -Force
    }
}

Write-Host "Deployed $AddOnName $version to $dest"
Write-Host "Reload in game with /reload, or restart if the .toc changed."
