# Check that the dotfiles setup is installed and points at this folder.
$dot = Split-Path $PSScriptRoot
. "$PSScriptRoot\lib.ps1"
$script:bad = 0
function Check($ok, $label, $fix) {
  if ($ok) { Write-Host "  [ok] $label" -ForegroundColor Green }
  else { Write-Host "  [!!] $label" -ForegroundColor Red; if ($fix) { Write-Host "       -> $fix" -ForegroundColor DarkGray }; $script:bad++ }
}

Write-Host "`ndotfiles: $dot" -ForegroundColor Magenta

Write-Host "`nApps"
Get-Content "$dot\packages\core.txt" | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') } | ForEach-Object {
  $id, $cmd = $_.Trim() -split '\s+', 2
  if ($cmd -eq 'clink') {
    $ok = Find-Clink
    Check $ok $id 'just install'
  } else { Check (Get-Command $cmd -ErrorAction SilentlyContinue) "$id ($cmd)" 'just install' }
}

Write-Host "`nFont"
Check (Test-Path "$env:LOCALAPPDATA\Microsoft\Windows\Fonts\JetBrainsMonoNerdFont-Regular.ttf") 'JetBrainsMono Nerd Font' 'just install'
Check (Test-Path "$env:WINDIR\Fonts\JetBrainsMonoNerdFontMono-Regular.ttf") 'font for all users (icons as Administrator)' 'dot font-admin'
Check ((Get-ItemProperty 'HKCU:\Console').FaceName -eq 'JetBrainsMono NFM') 'classic console (conhost) theme' 'dot console'

Write-Host "`nLinks to this folder"
Check ([Environment]::GetEnvironmentVariable('DOTFILES', 'User') -eq $dot) 'env DOTFILES' 'just apply'
$fwd = $dot -replace '\\', '/'
Check ((Test-Path ~/.bashrc) -and (Select-String -Path ~/.bashrc -SimpleMatch $fwd -Quiet)) '~/.bashrc' 'just apply'
$docs = [Environment]::GetFolderPath('MyDocuments')
foreach ($p in "$docs\PowerShell\Microsoft.PowerShell_profile.ps1", "$docs\WindowsPowerShell\Microsoft.PowerShell_profile.ps1") {
  Check ((Test-Path $p) -and (Select-String -Path $p -SimpleMatch $dot -Quiet)) ($p -replace [regex]::Escape($HOME), '~') 'just apply'
}
Check (Test-Path ~/.minttyrc) '~/.minttyrc (Git Bash window)' 'just apply'
Check ((Test-Path ~/.vimrc) -and (Select-String -Path ~/.vimrc -SimpleMatch 'config/vimrc' -Quiet)) '~/.vimrc (vim, no flashing bell)' 'just apply'

Write-Host "`nWindows Terminal"
$wt = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
$th = & "$dot\scripts\theme.ps1" -Get
# read the JSON: PowerShell 5.1 writes ' as \u0027, so a text search misses names like Retro '82
$wtScheme = if (Test-Path $wt) { try { (Read-Jsonc $wt).profiles.defaults.colorScheme } catch { $null } }
Check ($wtScheme -eq $th.Scheme) "$($th.Scheme) theme" 'dot apply'
Check ($env:STARSHIP_CONFIG -like '*dotfiles*starship.toml' -or [Environment]::GetEnvironmentVariable('STARSHIP_CONFIG', 'User') -like '*starship.toml') 'prompt config (STARSHIP_CONFIG)' 'dot apply'
$d = Get-ItemProperty 'HKCU:\Console\%%Startup' -ErrorAction SilentlyContinue
Check ($d.DelegationTerminal -eq '{E12CFF52-A866-4C77-9A90-F570A7AA2C6B}') 'default terminal app' 'just apply'

Write-Host "`nEditors"
$vs = "$env:APPDATA\Code\User\settings.json"
if (Test-Path $vs) {
  $vsTheme = try { (Read-Jsonc $vs).'workbench.colorTheme' } catch { $null }
  Check ($vsTheme -eq $th.VsTheme) "VS Code: $($th.VsTheme)" 'dot editors'
  Check (Select-String -Path $vs -SimpleMatch 'JetBrainsMono Nerd Font' -Quiet) 'VS Code: Nerd Font (icons in terminal)' 'dot editors'
}
$hy = "$env:APPDATA\Hyper\.hyper.js"
if (Test-Path $hy) { Check (Select-String -Path $hy -SimpleMatch 'JetBrainsMono Nerd Font' -Quiet) 'Hyper: Nerd Font' 'dot editors' }

Write-Host "`nGit"
$gc = Join-Path $HOME '.gitconfig'
Check ((Test-Path $gc) -and (Select-String -Path $gc -SimpleMatch (($dot -replace '\\', '/') + '/config/gitconfig') -Quiet)) 'shared settings + aliases (config/gitconfig)' 'dot apply'
$who = git config --global user.email
Check $who "default identity$(if ($who) { ": $(git config --global user.name) <$who>" })" 'dot identity add personal "Your Name" you@mail.com'

$chosen = "$dot\packages\stacks.local"
$names = if (Test-Path $chosen) { @(Get-Content $chosen | Where-Object { $_ -and -not $_.StartsWith('#') }) } else { @() }
if ($names) {
  Write-Host "`nStacks"
  $cur = $null; $cmds = @{}
  foreach ($l in Get-Content "$dot\packages\stacks.txt") {
    if ($l -match '^\[(\w+)\]') { $cur = $Matches[1]; $cmds[$cur] = @() }
    elseif ($cur -and $l.Trim() -and -not $l.Trim().StartsWith('#')) { $cmds[$cur] += ($l.Trim() -split '\s+')[1] }
  }
  foreach ($n in $names) {
    $miss = @($cmds[$n] | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) })
    Check (-not $miss) "$n$(if ($miss) { " (missing: $($miss -join ', '))" })" "dot stack $n"
  }
}

Write-Host "`nLogo"
if (Test-Path "$dot\fastfetch\logo.local.txt") { Write-Host "  [ok] photo logo (logo.local.txt)" -ForegroundColor Green }
else { Write-Host "  [ok] default logo (photo: dot logo <photo>, style: dot logo-style)" -ForegroundColor Green }
python -c "import PIL" 2>$null
Check ($LASTEXITCODE -eq 0) 'Python + Pillow (for just logo)' 'just deps'

if ($script:bad) { Write-Host "`n$script:bad problem(s) found." -ForegroundColor Yellow } else { Write-Host "`nAll good!" -ForegroundColor Green }
