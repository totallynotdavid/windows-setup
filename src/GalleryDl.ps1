# gallery-dl reads any of these. A config in one of them belongs to the user and
# is never replaced.
function Install-GalleryDlConfig {
    param([string]$Content, [string]$UserProfile, [string]$AppData)

    $target = Join-Path $UserProfile 'gallery-dl/config.json'
    $existing = @(
        $target
        Join-Path $AppData 'gallery-dl/config.json'
        Join-Path $UserProfile 'gallery-dl.conf'
    ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($existing) {
        Write-Host "Keeping the gallery-dl config at $existing"
        return
    }
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    # Windows PowerShell's utf8 encoding writes a byte order mark, which
    # gallery-dl rejects.
    [System.IO.File]::WriteAllText($target, $Content, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "Wrote $target. For Instagram, sign in with Firefox."
}
