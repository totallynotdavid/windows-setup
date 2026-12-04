function Save-Wallpaper {
    param([string]$Source, [string]$Destination)

    New-Item -ItemType Directory -Path (Split-Path $Destination) -Force | Out-Null
    if (Test-Path -LiteralPath $Source) {
        Copy-Item -LiteralPath $Source -Destination $Destination -Force
    }
    else {
        Invoke-WebRequest -UseBasicParsing -Uri $Source -OutFile $Destination
    }
}

function Set-DarkTheme {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    if (-not (Test-Path $key)) { New-Item -Path $key -Force | Out-Null }
    foreach ($name in 'AppsUseLightTheme', 'SystemUsesLightTheme') {
        Set-ItemProperty -Path $key -Name $name -Value 0 -Type DWord
    }
}

function Set-Wallpaper {
    param([string]$Path)

    $key = 'HKCU:\Control Panel\Desktop'
    # 10 is "Fill". AutoColorization takes the accent color from the picture.
    Set-ItemProperty -Path $key -Name WallpaperStyle -Value '10'
    Set-ItemProperty -Path $key -Name TileWallpaper -Value '0'
    Set-ItemProperty -Path $key -Name AutoColorization -Value 1 -Type DWord

    if (-not ('WindowsSetup.Desktop' -as [type])) {
        Add-Type -Namespace WindowsSetup -Name Desktop -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode, SetLastError = true)]
public static extern bool SystemParametersInfo(int action, int parameter, string value, int flags);
'@
    }
    # SPI_SETDESKWALLPAPER, saved to the profile and broadcast to open windows.
    if (-not [WindowsSetup.Desktop]::SystemParametersInfo(20, 0, $Path, 3)) {
        throw "Windows refused the wallpaper $Path"
    }
}

function Set-Appearance {
    param([string]$Wallpaper)

    $picture = Join-Path $env:PUBLIC 'Pictures\Wallpaper\wallpaper.jpg'
    Save-Wallpaper -Source $Wallpaper -Destination $picture
    Set-DarkTheme
    Set-Wallpaper -Path $picture
}
