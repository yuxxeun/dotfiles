<#
  Undo install.ps1: shells, Git Bash window, Windows Terminal, editors and git go back to how
  they were before dotfiles (from the oldest *.bak-* backup). Asks first.
  Kept: installed apps and fonts, your git identities, and this folder (delete it yourself).
    uninstall.ps1        list what will change, then ask
    uninstall.ps1 -Yes   no question
#>
param([switch]$Yes)
$ErrorActionPreference = 'Continue'
$dot = Split-Path $PSScriptRoot
. "$PSScriptRoot\lib.ps1"
$docs = [Environment]::GetFolderPath('MyDocuments')
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }

# files install.ps1 wrote: put the pre-dotfiles copy back, or remove ours
$written = @("$HOME\.bashrc", "$HOME\.bash_profile", "$HOME\.minttyrc",
             "$docs\PowerShell\Microsoft.PowerShell_profile.ps1", "$docs\WindowsPowerShell\Microsoft.PowerShell_profile.ps1")
# files install.ps1 merged settings into: back to the pre-dotfiles copy (the current one is kept as *.before-uninstall)
$wtDir = @('Microsoft.WindowsTerminal_8wekyb3d8bbwe', 'Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe') | ForEach-Object { "$env:LOCALAPPDATA\Packages\$_\LocalState\settings.json" }
$merged = @($wtDir) + @('Code', 'Code - Insiders', 'Cursor', 'Windsurf', 'VSCodium' | ForEach-Object { "$env:APPDATA\$_\User\settings.json" }) +
          @("$env:APPDATA\Hyper\.hyper.js", "$HOME\.hyper.js")

$plan = @()
foreach ($f in $written) {
  if (-not (Test-Path $f) -or -not (Select-String -Path $f -Pattern 'dotfiles-stub' -Quiet)) { continue }
  $b = Get-FirstBackup $f
  $plan += @{ what = $(if ($b) { "restore $f" } else { "remove $f" }); do = { param($f, $b) if ($b) { Copy-Item $b.FullName $f -Force } else { Remove-Item $f -Force } }; f = $f; b = $b }
}
foreach ($f in $merged) {
  $b = Get-FirstBackup $f
  if ((Test-Path $f) -and $b) {
    $plan += @{ what = "restore $f (from $($b.Name))"; do = { param($f, $b) Copy-Item $f "$f.before-uninstall" -Force; Copy-Item $b.FullName $f -Force }; f = $f; b = $b }
  }
}
$gc = "$HOME\.gitconfig"
if ((Test-Path $gc) -and (Select-String -Path $gc -SimpleMatch '/config/gitconfig' -Quiet)) {
  $plan += @{ what = "~/.gitconfig: drop the dotfiles include (your name, email and identities stay)"; do = {
    $t = [IO.File]::ReadAllText($gc)
    $t = [regex]::Replace($t, '(?m)^\[include\]\s*\r?\n\s*path\s*=\s*.*/config/gitconfig\s*\r?\n', '')
    [IO.File]::WriteAllText($gc, $t, (New-Object System.Text.UTF8Encoding($false))) } }
}
$clink = @("${env:ProgramFiles(x86)}\clink\clink.bat", "$env:ProgramFiles\clink\clink.bat") | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($clink) { $plan += @{ what = 'cmd: stop loading Clink and these scripts'; do = { & $clink uninstallscripts "$dot\shell" 2>&1 | Out-Null; & $clink autorun uninstall 2>&1 | Out-Null } } }
$plan += @{ what = 'environment: remove DOTFILES and STARSHIP_CONFIG'; do = {
  [Environment]::SetEnvironmentVariable('DOTFILES', $null, 'User'); [Environment]::SetEnvironmentVariable('STARSHIP_CONFIG', $null, 'User') } }
$plan += @{ what = "remove $env:LOCALAPPDATA\dotfiles (cached start-up scripts, themed prompt)"; do = { Remove-Item "$env:LOCALAPPDATA\dotfiles" -Recurse -Force -ErrorAction SilentlyContinue } }

Write-Host "`nUninstall dotfiles will:" -ForegroundColor Magenta
foreach ($p in $plan) { Write-Host "  - $($p.what -replace [regex]::Escape($HOME), '~')" }
Write-Host "  Kept: apps, fonts, console colours, git identities, and $dot" -ForegroundColor DarkGray
if (-not $Yes -and (Read-Host "`n  Go ahead? [y/N]") -notmatch '^(y|ya|yes)$') { Write-Host '  Nothing changed.' -ForegroundColor DarkGray; return }

foreach ($p in $plan) { & $p.do $p.f $p.b; Say "done: $($p.what -replace [regex]::Escape($HOME), '~')" }
Write-Host "`nUninstalled. Open a new terminal. Reinstall any time: $dot\install.ps1" -ForegroundColor Green
