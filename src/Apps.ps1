function Test-AppInstalled {
    param([string]$Id)

    (Invoke-Winget @('list', '-e', '--id', $Id, '--source', 'winget', '--accept-source-agreements')) -eq 0
}

# Returns the ids that failed, so one broken package does not stop the run.
function Install-App {
    param([string[]]$Id)

    foreach ($app in $Id) {
        if (Test-AppInstalled $app) {
            Write-Host "$app is installed"
            continue
        }
        Write-Host "Installing $app"
        $code = Invoke-Winget @('install', '-e', '--id', $app, '--source', 'winget', '--silent',
            '--accept-package-agreements', '--accept-source-agreements')
        if ($code -ne 0) {
            Write-Warning "$app failed with exit code $code"
            $app
        }
    }
}
