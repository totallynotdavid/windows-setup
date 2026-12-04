function Invoke-Wsl {
    param([string[]]$Arguments)

    Invoke-Native wsl.exe $Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "wsl $($Arguments -join ' ') failed with exit code $LASTEXITCODE" }
}

function Test-WslPlatform {
    (Get-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform).State -eq 'Enabled'
}

function Test-Ubuntu {
    # wsl.exe writes UTF-16 unless told otherwise.
    $env:WSL_UTF8 = '1'
    @(Invoke-Native wsl.exe @('--list', '--quiet')) -contains 'Ubuntu'
}

# Two runs: the first enables the platform, which needs a reboot, and the second
# installs Ubuntu.
function Install-Wsl {
    if (-not (Test-WslPlatform)) {
        Invoke-Wsl @('--install', '--no-distribution')
        Write-Host 'Restart Windows, then run this script again to install Ubuntu.'
        return
    }
    if (Test-Ubuntu) {
        Write-Host 'Ubuntu is installed'
        return
    }
    Invoke-Wsl @('--install', '-d', 'Ubuntu', '--no-launch')
    Write-Host 'Run "wsl -d Ubuntu" to create your Linux user.'
}
