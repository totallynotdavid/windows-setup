BeforeAll {
    $root = Split-Path $PSScriptRoot
    foreach ($name in 'Native', 'Winget','Apps', 'Debloat', 'Appearance', 'GalleryDl', 'Wsl', 'Main') {
        . (Join-Path $root "src/$name.ps1")
    }

    # Mock needs a command to replace, and a host without the Appx module has none.
    if (-not (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)) {
        function Get-AppxPackage { param($Name) }
        function Remove-AppxPackage { param($Package) }
        function Get-AppxProvisionedPackage { param([switch]$Online) }
        function Remove-AppxProvisionedPackage { param([switch]$Online, $PackageName) }
    }
}

Describe 'the built script' {
    BeforeAll {
        & (Join-Path $root 'build.ps1')
        $built = Get-Content -LiteralPath (Join-Path $root 'dist/setup.ps1') -Raw
    }

    It 'parses' {
        $errors = $null
        [System.Management.Automation.Language.Parser]::ParseInput($built, [ref]$null, [ref]$errors) | Out-Null
        $errors | Should -BeNullOrEmpty
    }

    # Windows PowerShell guesses the encoding of a release asset, so anything
    # outside ASCII can arrive garbled through irm.
    It 'is ASCII' {
        $built | Should -Not -Match '[^\x00-\x7F]'
    }

    It 'carries every configured app' {
        foreach ($app in Get-Content (Join-Path $root 'config/apps.txt')) {
            $built | Should -Match ([regex]::Escape("'$app'"))
        }
    }

    It 'takes its parameters when run as a script block' {
        $block = [scriptblock]::Create($built)
        $block.Ast.ParamBlock.Parameters.Name.VariablePath.UserPath | Should -Be 'GalleryDl', 'Wsl', 'Wallpaper'
    }

    It 'ships the wallpaper beside the script' {
        Join-Path $root 'dist/wallpaper.jpg' | Should -Exist
    }
}

Describe 'the gallery-dl config' {
    It 'holds no credentials' {
        function Get-Key($node) {
            if ($node -isnot [System.Management.Automation.PSCustomObject]) { return }
            foreach ($property in $node.PSObject.Properties) {
                $property.Name
                Get-Key $property.Value
            }
        }
        $config = Get-Content (Join-Path $root 'config/gallery-dl.json') -Raw | ConvertFrom-Json
        Get-Key $config | Where-Object { $_ -match 'password|username|token|secret' } | Should -BeNullOrEmpty
    }
}

Describe 'Resolve-Choice' {
    BeforeEach { Mock Read-Host { 'y' } }

    It 'lets a parameter answer without asking' {
        Resolve-Choice @{ Wsl = [switch]$false } 'Wsl' 'Set up WSL?' | Should -BeFalse
        Should -Invoke Read-Host -Times 0 -Exactly
    }

    It 'asks when the parameter is absent' {
        Resolve-Choice @{} 'Wsl' 'Set up WSL?' | Should -BeTrue
    }

    It 'takes an empty answer as no' {
        Mock Read-Host { '' }
        Resolve-Choice @{} 'Wsl' 'Set up WSL?' | Should -BeFalse
    }
}

Describe 'Invoke-Native' {
    It 'survives a warning on stderr when the caller redirects every stream' {
        $ErrorActionPreference = 'Stop'
        $shell = (Get-Process -Id $PID).Path
        { Invoke-Native $shell @('-NoProfile', '-Command', "[Console]::Error.WriteLine('warning'); exit 3") *>&1 } |
            Should -Not -Throw
        $LASTEXITCODE | Should -Be 3
    }
}

Describe 'Install-App' {
    It 'skips installed apps and returns the ones that fail' {
        Mock Invoke-Winget {
            $id = $Arguments[3]
            if ($Arguments[0] -eq 'list') { if ($id -eq 'Here') { 0 } else { 1 } }
            elseif ($id -eq 'Broken') { 5 }
            else { 0 }
        }
        Install-App -Id 'Here', 'New', 'Broken' | Should -Be 'Broken'
        Should -Invoke Invoke-Winget -Times 2 -Exactly -ParameterFilter { $Arguments[0] -eq 'install' }
    }
}

Describe 'Update-Winget' {
    BeforeEach {
        Mock Get-LatestWingetVersion { [version]'1.11.0' }
        Mock Install-LatestWinget {}
    }

    It 'keeps a current winget' {
        Mock Get-WingetVersion { [version]'1.11.0' }
        Update-Winget
        Should -Invoke Install-LatestWinget -Times 0 -Exactly
    }

    It 'installs over <name>' -ForEach @(
        @{ name = 'an old winget'; installed = [version]'1.9.0' }
        @{ name = 'a missing winget'; installed = $null }
    ) {
        Mock Get-WingetVersion { $installed }
        Update-Winget
        Should -Invoke Install-LatestWinget -Times 1 -Exactly
    }
}

Describe 'Remove-Bloat' {
    It 'removes the user and image copies and returns what it could not remove' {
        Mock Get-AppxProvisionedPackage { [pscustomobject]@{ DisplayName = 'Gone'; PackageName = 'Gone_1' } }
        Mock Get-AppxPackage { [pscustomobject]@{ PackageFullName = "$($Name)_1" } }
        Mock Remove-AppxPackage { if ($Package -eq 'Stuck_1') { throw 'in use' } }
        Mock Remove-AppxProvisionedPackage {}

        Remove-Bloat -Name 'Gone', 'Stuck' 3>$null | Should -Be 'Stuck'
        Should -Invoke Remove-AppxProvisionedPackage -Times 1 -Exactly
    }
}

Describe 'Install-GalleryDlConfig' {
    BeforeEach {
        $home_ = Join-Path $TestDrive ([guid]::NewGuid())
        $roaming = Join-Path $home_ 'roaming'
        $target = Join-Path $home_ 'gallery-dl/config.json'
    }

    It 'writes the config without a byte order mark' {
        Install-GalleryDlConfig -Content '{}' -UserProfile $home_ -AppData $roaming
        [System.IO.File]::ReadAllBytes($target) | Should -Be ([byte[]][char[]]'{}')
    }

    It 'keeps a config at <path>' -ForEach @(
        @{ path = 'gallery-dl/config.json' }
        @{ path = 'roaming/gallery-dl/config.json' }
        @{ path = 'gallery-dl.conf' }
    ) {
        $mine = Join-Path $home_ $path
        New-Item -ItemType File -Path $mine -Value 'mine' -Force | Out-Null
        Install-GalleryDlConfig -Content '{}' -UserProfile $home_ -AppData $roaming
        Get-Content -LiteralPath $mine -Raw | Should -Be 'mine'
        if ($mine -ne $target) { $target | Should -Not -Exist }
    }
}

Describe 'Install-Wsl' {
    BeforeEach { Mock Invoke-Wsl {} }

    It 'enables the platform first and stops for the reboot' {
        Mock Test-WslPlatform { $false }
        Install-Wsl
        Should -Invoke Invoke-Wsl -Times 1 -Exactly -ParameterFilter { $Arguments -contains '--no-distribution' }
    }

    It 'installs Ubuntu on an enabled platform' {
        Mock Test-WslPlatform { $true }
        Mock Test-Ubuntu { $false }
        Install-Wsl
        Should -Invoke Invoke-Wsl -Times 1 -Exactly -ParameterFilter { $Arguments -contains 'Ubuntu' }
    }

    It 'changes nothing when Ubuntu is there' {
        Mock Test-WslPlatform { $true }
        Mock Test-Ubuntu { $true }
        Install-Wsl
        Should -Invoke Invoke-Wsl -Times 0 -Exactly
    }
}

Describe 'Invoke-Setup' {
    BeforeEach {
        Mock Test-Administrator { $true }
        Mock Import-Module {}
        Mock Update-Winget {}
        Mock Install-App {}
        Mock Remove-Bloat {}
        Mock Set-Appearance {}
        Mock Install-GalleryDlConfig {}
        Mock Install-Wsl {}
        $run = @{ Parameters = @{ GalleryDl = $false; Wsl = $false }; Apps = 'A'; Bloat = 'B' }
    }

    It 'refuses to run without elevation' {
        Mock Test-Administrator { $false }
        { Invoke-Setup @run } | Should -Throw '*elevated*'
        Should -Invoke Update-Winget -Times 0 -Exactly
    }

    It 'skips what was declined' {
        Invoke-Setup @run
        Should -Invoke Install-GalleryDlConfig -Times 0 -Exactly
        Should -Invoke Install-Wsl -Times 0 -Exactly
    }

    It 'finishes every step and then names the failures' {
        Mock Install-App { 'A' }
        Mock Remove-Bloat { 'B' }
        $run.Parameters.Wsl = $true
        { Invoke-Setup @run } | Should -Throw '*A, B*'
        Should -Invoke Install-Wsl -Times 1 -Exactly
    }
}
