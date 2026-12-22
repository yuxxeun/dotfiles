<#
  dotfiles installer for Windows - runs on Windows PowerShell 5.1 and PowerShell 7.
  Works on a fresh machine and is safe to run again (anything it replaces is backed up).

    powershell -ExecutionPolicy Bypass -File .\install.ps1 [-SkipPackages] [-SkipFont] [-SkipTerminal] [-Stacks node,bun]
#>
param(
  [switch]$SkipPackages,
  [switch]$SkipFont,
  [switch]$SkipTerminal,
  [string[]]$Stacks,           # optional stacks to install, e.g. -Stacks node,bun (see packages/stacks.txt)
  [string]$TerminalSettings   # override settings.json path (for testing)
)
$ErrorActionPreference = 'Stop'
$Dot  = $PSScriptRoot
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Stamp = Get-Date -Format yyyyMMdd-HHmmss

function Say($m)  { Write-Host "  $m" -ForegroundColor DarkGray }
function Step($m) { Write-Host "`n> $m" -ForegroundColor Magenta }
function Warn($m) { Write-Host "  ! $m" -ForegroundColor Yellow }
function Write-Text($path, $text) {
  New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
  [IO.File]::WriteAllText($path, $text, $Utf8)
}
function Set-Prop($obj, $name, $value) { $obj | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force }
. "$PSScriptRoot\scripts\lib.ps1"
function Backup($path) {   # files we only point at this repo are not worth a backup
  if ((Test-Path $path) -and -not (Select-String -Path $path -Pattern 'dotfiles-stub' -Quiet)) {
    $b = Backup-File $path; if ($b) { Say "backup: $b" }
  }
}
function ConvertTo-Rgb($hex) { '{0},{1},{2}' -f [Convert]::ToInt32($hex.Substring(1, 2), 16), [Convert]::ToInt32($hex.Substring(3, 2), 16), [Convert]::ToInt32($hex.Substring(5, 2), 16) }
function Get-MinttyColours($th) {
  $a = $th.Ansi; $p = $th.P
  $names = 'Black', 'Red', 'Green', 'Yellow', 'Blue', 'Magenta', 'Cyan', 'White'
  $lines = @("`n# $($th.Scheme) (from config/themes.json)",
    "ForegroundColour=$(ConvertTo-Rgb $p.text)", "BackgroundColour=$(ConvertTo-Rgb $p.base)", "CursorColour=$(ConvertTo-Rgb $p.rosewater)",
    "HighlightBackgroundColour=$(ConvertTo-Rgb $p.surface2)", "HighlightForegroundColour=$(ConvertTo-Rgb $p.text)")
  for ($i = 0; $i -lt 8; $i++) { $lines += "$($names[$i])=$(ConvertTo-Rgb $a[$i])"; }
  for ($i = 0; $i -lt 8; $i++) { $lines += "Bold$($names[$i])=$(ConvertTo-Rgb $a[$i + 8])" }
  ($lines -join "`n") + "`n"
}
function Get-WtScheme($th) {
  $a = $th.Ansi; $p = $th.P
  $o = [ordered]@{ name = $th.Scheme; background = $p.base; foreground = $p.text; cursorColor = $p.rosewater; selectionBackground = $p.surface2 }
  $n = 'black', 'red', 'green', 'yellow', 'blue', 'purple', 'cyan', 'white'
  for ($i = 0; $i -lt 8; $i++) { $o[$n[$i]] = $a[$i]; $o['bright' + $n[$i].Substring(0, 1).ToUpper() + $n[$i].Substring(1)] = $a[$i + 8] }
  [pscustomobject]$o
}
function Get-WtTheme($th) {
  $p = $th.P
  [pscustomobject]@{
    name = $th.Scheme
    window = [pscustomobject]@{ applicationTheme = $(if ($th.Dark) { 'dark' } else { 'light' }); useMica = $false }
    tabRow = [pscustomobject]@{ background = "$($p.crust)FF"; unfocusedBackground = "$($p.crust)FF" }
    tab = [pscustomobject]@{ background = "$($p.base)FF"; unfocusedBackground = "$($p.crust)FF"; showCloseButton = 'hover' }
  }
}
function Update-Path {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
              [Environment]::GetEnvironmentVariable('Path', 'User')
}

Write-Host "`ndotfiles -> $Dot" -ForegroundColor Blue

# ── 1. Packages ──────────────────────────────────────────────
if (-not $SkipPackages) {
  Step 'Apps (winget)'
  & "$Dot\scripts\packages.ps1" -Core
  # optional language stacks: the ones given, else the ones picked before, else ask once
  if ($Stacks) { & "$Dot\scripts\packages.ps1" @Stacks }
  elseif ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) { & "$Dot\scripts\packages.ps1" -Ask }
  else { & "$Dot\scripts\packages.ps1" -Remembered }
}
Update-Path
# ── 2. Font ──────────────────────────────────────────────────
if (-not $SkipFont) {
  Step 'JetBrainsMono Nerd Font'
  $fontDir = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
  # NerdFont: Windows Terminal, mintty, editors. NerdFontMono: the classic console, which only takes
  # fonts flagged fixed-pitch (the plain Nerd Font isn't, its icons are wider than letters).
  if ((Test-Path "$fontDir\JetBrainsMonoNerdFont-Regular.ttf") -and (Test-Path "$fontDir\JetBrainsMonoNerdFontMono-Regular.ttf")) { Say 'already installed' }
  else {
    # download to whichever drive has room (the zip is ~120 MB)
    $drive = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -gt 300MB } |
             Sort-Object Free -Descending | Select-Object -First 1
    if (-not $drive) { throw 'Not enough free disk space to download the font (needs ~300 MB).' }
    $tmp = if ($drive.Name -eq $env:SystemDrive.TrimEnd(':')) { Join-Path $env:TEMP 'nerdfont' } else { "$($drive.Root)nerdfont-tmp" }
    New-Item -ItemType Directory -Force $tmp, $fontDir | Out-Null
    curl.exe -fsSL -o "$tmp\font.zip" 'https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip'
    if ($LASTEXITCODE -ne 0) { throw 'Font download failed.' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead("$tmp\font.zip")
    $want = foreach ($v in 'NerdFont', 'NerdFontMono') { 'Regular', 'Bold', 'Italic', 'BoldItalic' | ForEach-Object { "JetBrainsMono$v-$_.ttf" } }
    foreach ($e in ($zip.Entries | Where-Object { $want -contains $_.Name })) {
      $dest = Join-Path $fontDir $e.Name
      if (Test-Path $dest) { continue }   # already there (and locked while Windows uses it)
      [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
      New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' `
        -Name "$([IO.Path]::GetFileNameWithoutExtension($e.Name)) (TrueType)" -Value $dest -PropertyType String -Force | Out-Null
    }
    $zip.Dispose(); Remove-Item $tmp -Recurse -Force
    Say 'installed'
  }
  # Also for all users: programs run as Administrator cannot see per-user fonts,
  # so an elevated terminal would show boxes instead of icons. Asks for admin once (UAC).
  if (-not (Test-Path "$env:WINDIR\Fonts\JetBrainsMonoNerdFont-Regular.ttf") -or -not (Test-Path "$env:WINDIR\Fonts\JetBrainsMonoNerdFontMono-Regular.ttf")) {
    try {
      Start-Process powershell.exe -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList `
        "-NoProfile -ExecutionPolicy Bypass -File `"$Dot\scripts\font-system.ps1`" -Source `"$fontDir`""
    } catch {}
    if (Test-Path "$env:WINDIR\Fonts\JetBrainsMonoNerdFontMono-Regular.ttf") { Say 'installed for all users (works as Administrator too)' }
    else { Warn 'not installed for all users (admin prompt declined): icons may be boxes in admin terminals. Run: dot font-admin' }
  }
}

# ── 3. Shells ────────────────────────────────────────────────
Step 'Shell profiles'
# Shells cache `starship/zoxide/fzf init` output for a fast start; start fresh after (re)installing
Remove-Item "$env:LOCALAPPDATA\dotfiles\cache" -Recurse -Force -ErrorAction SilentlyContinue
# just updated: clear the "dotfiles has updates" note (the daily check fills it in again)
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\dotfiles" | Out-Null
Set-Content "$env:LOCALAPPDATA\dotfiles\update.txt" "$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) 0"
# Stubs only point at this repo, so `git pull` (dotup) updates everything.
# If the repo folder is moved, the stubs print a hint instead of failing: run install.ps1 again from the new place.
$dotFwd = $Dot -replace '\\', '/'
$bashStub = @'
# dotfiles-stub (written by install.ps1)
export DOTFILES="__DOT__"
if [ -f "$DOTFILES/shell/bashrc" ]; then
  . "$DOTFILES/shell/bashrc"
else
  echo "dotfiles tidak ditemukan di $DOTFILES - folder dipindah? jalankan install.ps1 dari lokasi barunya"
fi
'@
$psStub = @'
# dotfiles-stub (written by install.ps1)
$env:DOTFILES = '__DOT__'
if (Test-Path "$env:DOTFILES\shell\profile.ps1") {
  . "$env:DOTFILES\shell\profile.ps1"
} else {
  Write-Host "dotfiles tidak ditemukan di $env:DOTFILES - folder dipindah? jalankan install.ps1 dari lokasi barunya" -ForegroundColor Yellow
}
'@
Backup "$HOME\.bashrc"
Write-Text "$HOME\.bashrc" ($bashStub.Replace("`r`n", "`n").Replace('__DOT__', $dotFwd))
Backup "$HOME\.bash_profile"
Write-Text "$HOME\.bash_profile" "# dotfiles-stub`ntest -f ~/.bashrc && . ~/.bashrc`n"
# vim (comes with Git Bash): no screen-flashing bell, see config/vimrc
Backup "$HOME\.vimrc"
Write-Text "$HOME\.vimrc" "`" dotfiles-stub (written by install.ps1)`nsource $dotFwd/config/vimrc`n"
# Neovim and WezTerm: their configs are Lua files in this repo (config/nvim, config/wezterm)
$nvimInit = "$env:LOCALAPPDATA\nvim\init.lua"
if ((Test-Path "$env:LOCALAPPDATA\nvim") -and -not (Test-Path $nvimInit) -and (Test-Path "$env:LOCALAPPDATA\nvim\init.vim")) {
  Backup "$env:LOCALAPPDATA\nvim\init.vim"
  Rename-Item "$env:LOCALAPPDATA\nvim\init.vim" 'init.vim.before-dotfiles'   # Neovim refuses init.vim next to init.lua
}
Backup $nvimInit
Write-Text $nvimInit "-- dotfiles-stub (written by install.ps1)`ndofile(`"$dotFwd/config/nvim/init.lua`")`n"
$wezStub = @'
-- dotfiles-stub (written by install.ps1)
local dot = "__DOT__"
package.path = dot .. "/config/wezterm/?.lua;" .. dot .. "/config/wezterm/?/init.lua;" .. package.path
return require("dotfiles")
'@
Backup "$HOME\.wezterm.lua"
Write-Text "$HOME\.wezterm.lua" ($wezStub.Replace("`r`n", "`n").Replace('__DOT__', $dotFwd))
$docs = [Environment]::GetFolderPath('MyDocuments')
foreach ($p in "$docs\PowerShell\Microsoft.PowerShell_profile.ps1", "$docs\WindowsPowerShell\Microsoft.PowerShell_profile.ps1") {
  Backup $p
  Write-Text $p ($psStub.Replace("`r`n", "`n").Replace('__DOT__', $Dot))
}
Say 'bash + PowerShell 5/7 + Neovim + WezTerm linked'

# Windows PowerShell 5.1 refuses to load profiles under the default "Restricted" policy
# (read/written in the registry directly: a powershell.exe started from pwsh 7 inherits its module path and fails)
$polKey = 'HKCU:\Software\Microsoft\PowerShell\1\ShellIds\Microsoft.PowerShell'
$pol = (Get-ItemProperty $polKey -ErrorAction SilentlyContinue).ExecutionPolicy
if (-not $pol -or $pol -in 'Undefined', 'Restricted') {
  New-Item $polKey -Force -ErrorAction SilentlyContinue | Out-Null
  Set-ItemProperty $polKey ExecutionPolicy 'RemoteSigned'
  Say 'execution policy (current user): RemoteSigned'
}

# Environment for every shell and app
[Environment]::SetEnvironmentVariable('DOTFILES', $Dot, 'User')
# colours: config/themes.json, flavour per machine (dot theme <name>)
$Theme = & "$Dot\scripts\theme.ps1" -Get
& "$Dot\scripts\theme.ps1" -Starship   # prompt config with this palette
[Environment]::SetEnvironmentVariable('STARSHIP_CONFIG', "$env:LOCALAPPDATA\dotfiles\starship.toml", 'User')
$env:DOTFILES = $Dot

# cmd.exe via Clink: same prompt, aliases, greeting
$clink = Find-Clink
if ($clink) {
  & $clink autorun install -- --quiet | Out-Null
  try { & $clink uninstallscripts "$Dot\cmd" 2>&1 | Out-Null } catch {}   # old location (before shell\)
  & $clink installscripts "$Dot\shell" | Out-Null
  Say 'cmd.exe linked (Clink)'
} else { Warn 'Clink not found - cmd.exe keeps its default prompt' }

# Git Bash's own window (mintty): same Catppuccin theme + Nerd Font
Backup "$HOME\.minttyrc"
# font + starting window size fitted to this screen (dot font-size N to pick the font yourself)
$Fit = & "$Dot\scripts\font-size.ps1" -Fit
$FontPt = $Fit.Pt
Set-Content "$env:LOCALAPPDATA\dotfiles\font-size.txt" $FontPt   # for WezTerm, which can't measure the screen while it starts
# ... nor find PowerShell from the Microsoft Store: tell it where the shells are
$gitExe = (Get-Command git.exe -ErrorAction SilentlyContinue).Source
$gitBash = if ($gitExe) { @('..\bin\bash.exe', '..\..\bin\bash.exe', '..\..\..\bin\bash.exe') | ForEach-Object { [IO.Path]::GetFullPath((Join-Path (Split-Path $gitExe) $_)) } | Where-Object { Test-Path $_ } | Select-Object -First 1 }
$shellsTxt = @(
  "pwsh=$((Get-Command pwsh.exe -ErrorAction SilentlyContinue).Source)"
  "bash=$gitBash"
  "nvim=$((Get-Command nvim.exe -ErrorAction SilentlyContinue).Source)"
)
Set-Content "$env:LOCALAPPDATA\dotfiles\shells.txt" $shellsTxt
Write-Text "$HOME\.minttyrc" (([IO.File]::ReadAllText("$Dot\config\minttyrc") -replace '(?m)^FontHeight=\d+', "FontHeight=$FontPt" -replace '(?m)^Columns=\d+', "Columns=$($Fit.Cols)" -replace '(?m)^Rows=\d+', "Rows=$($Fit.Rows)") + (Get-MinttyColours $Theme))
Say 'Git Bash window (mintty) themed'

# Classic console window (conhost): used by admin shortcuts and apps that open their own console
& "$Dot\scripts\console.ps1"

# VS Code (+ forks) and Hyper: Catppuccin theme/icons, Nerd Font, indentation
& "$Dot\scripts\editors.ps1"

# Git: shared settings + aliases, included at the top of ~/.gitconfig so your own lines win
if (Get-Command git -ErrorAction SilentlyContinue) {
  $gc = Join-Path $HOME '.gitconfig'
  $inc = ($Dot -replace '\\', '/') + '/config/gitconfig'
  $text = if (Test-Path $gc) { [IO.File]::ReadAllText($gc) } else { '' }
  # drop an include from an older location of this folder, then add ours first
  $text = [regex]::Replace($text, '(?m)^\[include\]\s*\r?\n\s*path\s*=\s*(.*/config/gitconfig)\s*\r?\n', { param($m) if ($m.Groups[1].Value -eq $inc) { $m.Value } else { '' } })
  if (-not $text.Contains($inc)) {
    Backup $gc
    Write-Text $gc ("[include]`n`tpath = $inc`n" + $text)
  }
  Say 'git settings + aliases (git aliases to list them)'
  if (-not (git config --global user.email)) {
    if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
      $n = Read-Host '  Git name for your commits (Enter to skip)'
      if ($n) {
        $e = Read-Host '  Git email'
        if ($e) { & "$Dot\scripts\identity.ps1" add personal $n $e }
      }
    }
    if (-not (git config --global user.email)) { Warn 'no git identity yet: dot identity add personal "Your Name" you@mail.com' }
  }
}
# ── 4. Windows Terminal ──────────────────────────────────────
if (-not $SkipTerminal) {
  Step "Windows Terminal ($($Theme.Scheme))"
  $wt = $TerminalSettings
  if (-not $wt) {
    $pkg = 'Microsoft.WindowsTerminal_8wekyb3d8bbwe', 'Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe' |
      ForEach-Object { "$env:LOCALAPPDATA\Packages\$_" } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($pkg) { $wt = "$pkg\LocalState\settings.json" }
  }
  if (-not $wt) { Warn 'Windows Terminal is not installed - skipped' }
  else {
    if (Test-Path $wt) {
      Backup-File $wt | Out-Null
      $s = Read-Jsonc $wt   # UTF-8, comments and trailing commas (Get-Content in PowerShell 5.1 garbles non-ASCII names)
    } else {
      # Terminal never opened yet: start a fresh settings file, Terminal fills in the rest
      $s = [pscustomobject]@{ '$schema' = 'https://aka.ms/terminal-profiles-schema' }
    }
    if (-not $s.profiles) { Set-Prop $s 'profiles' ([pscustomobject]@{}) }
    if ($s.profiles -is [array]) { Set-Prop $s 'profiles' ([pscustomobject]@{ list = $s.profiles }) }
    if (-not $s.profiles.defaults) { Set-Prop $s.profiles 'defaults' ([pscustomobject]@{}) }
    if (-not $s.profiles.list) { Set-Prop $s.profiles 'list' @() }

    $cfg = Get-Content "$Dot\config\terminal.json" -Raw | ConvertFrom-Json
    $cfg.PSObject.Properties.Remove('_comment')
    Set-Prop $s 'schemes' (@($s.schemes | Where-Object { $_ -and $Theme.AllSchemes -notcontains $_.name }) + (Get-WtScheme $Theme))
    Set-Prop $s 'themes'  (@($s.themes  | Where-Object { $_ -and $Theme.AllSchemes -notcontains $_.name -and $_.name -ne 'Mocha' }) + (Get-WtTheme $Theme))
    Set-Prop $cfg.global 'theme' $Theme.Scheme
    Set-Prop $cfg.profileDefaults 'colorScheme' $Theme.Scheme
    $cfg.profileDefaults.font.size = $FontPt
    $cfg.global.initialCols = $Fit.Cols
    $cfg.global.initialRows = $Fit.Rows
    foreach ($p in $cfg.global.PSObject.Properties) { Set-Prop $s $p.Name $p.Value }
    foreach ($p in $cfg.profileDefaults.PSObject.Properties) { Set-Prop $s.profiles.defaults $p.Name $p.Value }

    # per-profile overrides would beat the defaults above
    foreach ($p in $s.profiles.list) {
      foreach ($k in 'colorScheme', 'font', 'opacity', 'useAcrylic', 'padding') { $p.PSObject.Properties.Remove($k) }
    }
    function Set-Profile($guid, $props) {
      $p = $s.profiles.list | Where-Object { $_.guid -eq $guid } | Select-Object -First 1
      if (-not $p) { $p = [pscustomobject]@{ guid = $guid }; Set-Prop $s.profiles 'list' (@($s.profiles.list) + $p) }
      foreach ($k in $props.Keys) { Set-Prop $p $k $props[$k] }
    }

    # no startup banners
    Set-Profile '{0caa0dad-35be-5f56-a8ff-afceeeaa6101}' @{ name = 'Command Prompt'; commandline = '%SystemRoot%\System32\cmd.exe /k rem' }   # "/k <cmd>" skips the banner
    Set-Profile '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}' @{ name = 'Windows PowerShell'; commandline = '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoLogo' }
    Set-Profile '{574e775e-4f2a-5b96-ac1e-a2962a402336}' @{ source = 'Windows.Terminal.PowershellCore'; commandline = 'pwsh.exe -NoLogo' }

    # our own Git Bash profile (doesn't depend on Git installer options) -> default
    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git) {
      $gitRoot = Split-Path (Split-Path $git.Source)
      $bash = Join-Path $gitRoot 'bin\bash.exe'
      $icon = 'ucrt64', 'mingw64' | ForEach-Object { Join-Path $gitRoot "$_\share\git\git-for-windows.ico" } |
              Where-Object { Test-Path $_ } | Select-Object -First 1
      $bashGuid = '{6f1d3c5e-0b7a-4c39-9d8e-7a2b1f4c9e01}'
      $props = @{ name = 'bash'; commandline = "`"$($bash -replace '\\','/')`" -i -l"; startingDirectory = '%USERPROFILE%'; hidden = $false }
      if ($icon) { $props.icon = $icon -replace '\\', '/' }
      Set-Profile $bashGuid $props
      Set-Profile '{2ece5bfe-50ed-5f3a-ab87-5cd4baafed2b}' @{ source = 'Git'; hidden = $true }   # Git's own duplicate
      Set-Prop $s 'defaultProfile' $bashGuid
      Say 'default profile: bash'
    }

    New-Item -ItemType Directory -Force (Split-Path $wt) | Out-Null
    [IO.File]::WriteAllText($wt, ($s | ConvertTo-Json -Depth 32), $Utf8)
    Say "theme, font ($FontPt pt), window $($Fit.Cols)x$($Fit.Rows) and profiles applied"

    # Make Windows Terminal the default terminal app, so cmd/PowerShell opened from
    # Start, Win+R or Explorer also get the theme (Windows 11 / Terminal 1.15+).
    $startup = 'HKCU:\Console\%%Startup'
    New-Item -Path $startup -Force | Out-Null
    Set-ItemProperty $startup DelegationConsole  '{2EACA947-7F5F-4CFA-BA87-8F7FBEEFBE69}'
    Set-ItemProperty $startup DelegationTerminal '{E12CFF52-A866-4C77-9A90-F570A7AA2C6B}'
    Say 'Windows Terminal set as default terminal'
  }
}

Write-Host "`nDone! Close and reopen Windows Terminal." -ForegroundColor Green
