# windows-setup

One PowerShell script that sets up a new Windows machine the way I like it. It
is opinionated. Fork it if your opinions differ.

## Run

Open PowerShell as administrator, signed in as the user you want to set up, and
run:

```powershell
irm https://github.com/totallynotdavid/windows-setup/releases/latest/download/setup.ps1 | iex
```

The command works once a release is published. Until then, build the script from
a clone and run it:

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
powershell -ExecutionPolicy Bypass -File .\dist\setup.ps1 -Wallpaper .\dist\wallpaper.jpg
```

The theme and wallpaper belong to the account that runs the script. Elevating
with a different administrator account sets up that account instead.

The script asks whether to set up gallery-dl and WSL, then runs without further
questions. Running it again skips the apps already installed.

## What it does

1. Installs or updates winget.
2. Installs the apps in [config/apps.txt](config/apps.txt) with winget.
3. Removes the preinstalled apps in [config/debloat.txt](config/debloat.txt),
   for the current user and for new users.
4. Switches to the dark theme and sets the wallpaper.
5. Optionally writes [config/gallery-dl.json](config/gallery-dl.json).
6. Optionally sets up WSL with Ubuntu.

Development runtimes such as Python and Node are left to WSL.

## Options

Pass options to the downloaded script as a script block:

```powershell
$setup = irm https://github.com/totallynotdavid/windows-setup/releases/latest/download/setup.ps1
& ([scriptblock]::Create($setup)) -GalleryDl -Wsl:$false
```

| Option       | Effect                                                    |
| ------------ | --------------------------------------------------------- |
| `-GalleryDl` | Sets up gallery-dl without asking. `:$false` skips it.    |
| `-Wsl`       | Sets up WSL without asking. `:$false` skips it.           |
| `-Wallpaper` | A path or URL to a JPEG to use instead of the default one. |

## gallery-dl

The config holds no password. For Instagram, gallery-dl reads the cookies of a
Firefox profile, so sign in to Instagram in Firefox first. An existing
gallery-dl config is never replaced.

## WSL

On a machine without WSL, the first run enables it and asks you to restart. Run
the script again to install Ubuntu, then run `wsl -d Ubuntu` to create your
Linux user.

## Develop

`.\build.ps1` joins `src/` and `config/` into `dist/setup.ps1`. The script
targets Windows PowerShell 5.1.

```powershell
.\build.ps1
Invoke-Pester -Path .\tests
Invoke-ScriptAnalyzer -Path .\dist\setup.ps1 -Settings .\PSScriptAnalyzerSettings.psd1
```

Pushing a `v*` tag publishes `setup.ps1` and `wallpaper.jpg` as a release.
