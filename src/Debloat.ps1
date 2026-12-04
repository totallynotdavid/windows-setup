# Removes each app for the current user and from the image, so new users do not
# get it either. Returns the names that failed.
function Remove-Bloat {
    param([string[]]$Name)

    $provisioned = @(Get-AppxProvisionedPackage -Online)
    foreach ($app in $Name) {
        try {
            foreach ($package in @(Get-AppxPackage -Name $app)) {
                Write-Host "Removing $app"
                Remove-AppxPackage -Package $package.PackageFullName
            }
            foreach ($package in @($provisioned | Where-Object DisplayName -EQ $app)) {
                Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName | Out-Null
            }
        }
        catch {
            Write-Warning "$app could not be removed: $($_.Exception.Message)"
            $app
        }
    }
}
