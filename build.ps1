# Joins src/ and config/ into dist/setup.ps1, the one file a user runs.
$ErrorActionPreference = 'Stop'

function Read-Source {
    param([string]$Path)

    (Get-Content -LiteralPath (Join-Path $PSScriptRoot $Path) -Raw) -replace "`r`n", "`n"
}

function ConvertTo-ArrayLiteral {
    param([string]$Path)

    $entries = (Read-Source $Path) -split "`n" | Where-Object { $_.Trim() } | ForEach-Object { "'$($_.Trim())'" }
    "@(`n    $($entries -join "`n    ")`n)"
}

$parts = @(
    Read-Source 'src/header.ps1'
    # The block keeps preferences and functions out of the caller's session,
    # which `irm | iex` would otherwise change.
    '& {'
    'param($Parameters, $Wallpaper)'
    '$ErrorActionPreference = ''Stop'''
    '$ProgressPreference = ''SilentlyContinue'''
    foreach ($name in 'Native', 'Winget','Apps', 'Debloat', 'Appearance', 'GalleryDl', 'Wsl', 'Main') {
        Read-Source "src/$name.ps1"
    }
    "`$apps = $(ConvertTo-ArrayLiteral 'config/apps.txt')"
    "`$bloat = $(ConvertTo-ArrayLiteral 'config/debloat.txt')"
    "`$galleryDlConfig = @'`n$((Read-Source 'config/gallery-dl.json').TrimEnd())`n'@"
    'Invoke-Setup -Parameters $Parameters -Apps $apps -Bloat $bloat -GalleryDlConfig $galleryDlConfig -Wallpaper $Wallpaper'
    '} $PSBoundParameters $Wallpaper'
)

$dist = Join-Path $PSScriptRoot 'dist'
New-Item -ItemType Directory -Path $dist -Force | Out-Null
[System.IO.File]::WriteAllText((Join-Path $dist 'setup.ps1'), (($parts -join "`n") + "`n"))
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'assets/wallpaper.jpg') -Destination $dist -Force
