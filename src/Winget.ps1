$WingetReleases = 'https://github.com/microsoft/winget-cli/releases'

function Invoke-Winget {
    param([string[]]$Arguments)

    Invoke-Native winget.exe $Arguments | Out-Host
    $LASTEXITCODE
}

function Get-WingetVersion {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { return $null }
    [version]((Invoke-Native winget.exe '--version') -replace '^v|-.*$')
}

# The redirect of releases/latest names the tag. The GitHub API would also name
# it, but it rate limits anonymous callers.
function Get-LatestWingetVersion {
    $request = [System.Net.WebRequest]::Create("$WingetReleases/latest")
    $request.Method = 'HEAD'
    $response = $request.GetResponse()
    try { [version]($response.ResponseUri.Segments[-1] -replace '^v|-.*$') }
    finally { $response.Close() }
}

function Install-LatestWinget {
    $folder = Join-Path ([System.IO.Path]::GetTempPath()) "winget-$([guid]::NewGuid())"
    New-Item -ItemType Directory -Path $folder | Out-Null
    try {
        $bundle = 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle'
        foreach ($asset in $bundle, 'DesktopAppInstaller_Dependencies.zip') {
            Invoke-WebRequest -UseBasicParsing -Uri "$WingetReleases/latest/download/$asset" -OutFile (Join-Path $folder $asset)
        }
        Expand-Archive -Path (Join-Path $folder 'DesktopAppInstaller_Dependencies.zip') -DestinationPath $folder
        $architecture = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
        $dependencies = @(Get-ChildItem -Path (Join-Path $folder $architecture) -Filter *.appx | ForEach-Object FullName)
        Add-AppxPackage -Path (Join-Path $folder $bundle) -DependencyPath $dependencies -ForceApplicationShutdown
    }
    finally {
        Remove-Item -Path $folder -Recurse -Force
    }
}

function Update-Winget {
    $installed = Get-WingetVersion
    $latest = Get-LatestWingetVersion
    if ($installed -and $installed -ge $latest) {
        Write-Host "winget $installed is current"
        return
    }
    Write-Host "Installing winget $latest"
    Install-LatestWinget
}
