# Windows setup. Source: https://github.com/totallynotdavid/windows-setup
# Run it in an elevated PowerShell, signed in as the user to set up.
param(
    [switch]$GalleryDl,
    [switch]$Wsl,
    [string]$Wallpaper = 'https://github.com/totallynotdavid/windows-setup/releases/latest/download/wallpaper.jpg'
)
