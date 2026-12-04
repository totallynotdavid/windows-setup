function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# A parameter answers its question, so -Wsl:$false declines without asking.
function Resolve-Choice {
    param([System.Collections.IDictionary]$Parameters, [string]$Name, [string]$Question)

    if ($Parameters.ContainsKey($Name)) { return [bool]$Parameters[$Name] }
    (Read-Host "$Question [y/N]") -match '^\s*y'
}

function Invoke-Setup {
    param(
        [System.Collections.IDictionary]$Parameters,
        [string[]]$Apps,
        [string[]]$Bloat,
        [string]$GalleryDlConfig,
        [string]$Wallpaper
    )

    if (-not (Test-Administrator)) { throw 'Run this script in an elevated PowerShell.' }
    # PowerShell 7 loads Appx only through Windows PowerShell.
    if ($PSVersionTable.PSEdition -eq 'Core') { Import-Module Appx -UseWindowsPowerShell -WarningAction SilentlyContinue }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    # Ask everything first: the installs take long enough to walk away.
    $galleryDl = Resolve-Choice -Parameters $Parameters -Name 'GalleryDl' -Question 'Set up gallery-dl?'
    $wsl = Resolve-Choice -Parameters $Parameters -Name 'Wsl' -Question 'Set up WSL?'

    Update-Winget
    $failed = @(Install-App -Id $Apps)
    $failed += @(Remove-Bloat -Name $Bloat)
    Set-Appearance -Wallpaper $Wallpaper
    if ($galleryDl) {
        Install-GalleryDlConfig -Content $GalleryDlConfig -UserProfile $env:USERPROFILE -AppData $env:APPDATA
    }
    if ($wsl) { Install-Wsl }

    if ($failed) { throw "Setup finished, but these failed: $($failed -join ', ')" }
    Write-Host 'Setup finished.'
}
