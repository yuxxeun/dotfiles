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
$nvimInit = "$env:LOCALAPPDATA\nvim\init.lua"
Check ((Test-Path $nvimInit) -and (Select-String -Path $nvimInit -SimpleMatch (($dot -replace '\\', '/') + '/config/nvim') -Quiet)) 'Neovim config (config/nvim)' 'just apply'
Check ((Test-Path ~/.wezterm.lua) -and (Select-String -Path ~/.wezterm.lua -SimpleMatch ($dot -replace '\\', '/') -Quiet)) '~/.wezterm.lua (WezTerm, config/wezterm)' 'just apply'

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
if (Test-Path $hy) {
  $plug = "$env:APPDATA\Hyper\.hyper_plugins\local\dotfiles-window\index.js"
  $ok = (Test-Path $plug) -and (Select-String -Path $hy -SimpleMatch '"dotfiles-window"' -Quiet) -and -not (Select-String -Path $hy -SimpleMatch 'hyper-window-size' -Quiet)
  Check $ok 'Hyper: window size set once per window (a resized window stays)' 'dot editors'
}

Write-Host "`nGit"
$gc = Join-Path $HOME '.gitconfig'
Check ((Test-Path $gc) -and (Select-String -Path $gc -SimpleMatch (($dot -replace '\\', '/') + '/config/gitconfig') -Quiet)) 'shared settings + aliases (config/gitconfig)' 'dot apply'
$who = git config --global user.email
Check $who "default identity$(if ($who) { ": $(git config --global user.name) <$who>" })" 'dot identity add personal "Your Name" you@mail.com'

$chosen = "$dot\packages\stacks.local"
$names = if (Test-Path $chosen) { @(Get-Content $chosen | Where-Object { $_ -and -not $_.StartsWith('#') }) } else { @() }
if ($names) {
  $manager = Get-StackManager $dot
  Write-Host "`nStacks ($manager)"
  $stacks = Read-AllStacks $dot
  $pins = Read-Pins "$dot\packages\versions.local"
  $apps = @(foreach ($n in $names) { if ($stacks.Contains($n)) { $stacks[$n].apps } })
  $have = Get-WingetInstalled @($apps | Where-Object { $_.kind -eq 'winget' } | ForEach-Object { $_.alts.id })
  $mise = if (@($apps | Where-Object { Test-MiseApp $_ $manager })) { Get-MiseTool } else { $null }
  $shims = "$env:LOCALAPPDATA\mise\shims"; $bin = "$env:LOCALAPPDATA\dotfiles\bin"
  foreach ($n in $names) {
    if (-not $stacks.Contains($n)) { Check $false "$n (no longer in stacks.txt)" "dot stack rm $n"; continue }
    foreach ($a in $stacks[$n].apps) {
      $r = Resolve-App $a $pins
      $want = if ($r.version) { $r.version } elseif ($a.alts.Count -gt 1) { "$($r.label)" } else { 'newest' }
      if ($a.noCmd) {   # no command to look for: winget says what is there
        $id = if ($r.chosen) { $r.id } else { @($a.alts.id | Where-Object { $have.ContainsKey($_) })[0] }
        $now = if ($id) { $have[$id] }
        Check ($now -and (-not $r.version -or $now -eq $r.version)) "$($a.cmd) $(if ($now) { $now } else { 'missing' }) (picked $want)" "dot stack $n"
        continue
      }
      $c = Get-Command $a.cmd -ErrorAction SilentlyContinue | Select-Object -First 1
      if (-not $c) { Check $false "$($a.cmd) missing ($n)" "dot stack $n"; continue }
      if ($a.kind -eq 'corepack') {
        $ok = $c.Source.StartsWith($bin, 'OrdinalIgnoreCase')
        Check $ok "$($a.cmd) $want via Corepack$(if (-not $ok) { ", but $($a.cmd) on PATH is $($c.Source)" })" "dot stack $n, then remove the other $($a.cmd)"
      }
      elseif (Test-MiseApp $a $manager) {
        $spec = (Get-MiseSpec $a $r) -replace '^[^@]+@'
        $entries = if ($mise) { @($mise.($a.mise)) } else { @() }
        $e = $entries | Where-Object { $_ -and $_.requested_version -eq $spec } | Select-Object -First 1
        $left = @($a.alts | Where-Object { $have.ContainsKey($_.id) } | ForEach-Object { "$($_.id) $($have[$_.id])" })
        if (-not $e) { Check $false "$($a.cmd): picked $spec, not in mise's global config" "dot stack $n" }
        elseif (-not $e.installed) { Check $false "$($a.cmd): picked $spec, not installed" 'mise install' }
        elseif (-not $c.Source.StartsWith($shims, 'OrdinalIgnoreCase')) {
          Check $false "$($a.cmd): picked $spec (mise has $($e.version)), but $($a.cmd) on PATH is $($c.Source)" "open a new terminal$(if ($left) { "; remove the winget copy: winget uninstall --id $(($left[0] -split ' ')[0])" })"
        }
        else { Check $true "$($a.cmd) $spec -> $($e.version) (mise)$(if ($left) { "; winget copy left: $($left -join ', ')" })" }
      }
      else {
        $other = @($a.alts | Where-Object { $_.id -ne $r.id -and $have.ContainsKey($_.id) } | Select-Object -First 1)
        $now = if ($have.ContainsKey($r.id)) { $have[$r.id] }
        if (-not ($r.chosen -or $r.version)) { Check $true "$($a.cmd)$(if ($now) { " $now" } elseif ($other) { " $($other[0].label) $($have[$other[0].id])" })" }
        elseif (-not $now) {
          $is = if ($other) { "installed $($other[0].label) $($have[$other[0].id])" } else { "not installed with winget ($($c.Source))" }
          Check $false "$($a.cmd): picked $want, $is" "dot stack $n"
        }
        elseif ($r.version -and $now -ne $r.version) { Check $false "$($a.cmd): picked $($r.version), installed $now" "dot stack $n" }
        else { Check $true "$($a.cmd) $now (picked $want)" }
      }
    }
  }
}

Write-Host "`nLogo"
if (Test-Path "$dot\fastfetch\logo.local.txt") { Write-Host "  [ok] photo logo (logo.local.txt)" -ForegroundColor Green }
else { Write-Host "  [ok] default logo (photo: dot logo <photo>, style: dot logo-style)" -ForegroundColor Green }
python -c "import PIL" 2>$null
Check ($LASTEXITCODE -eq 0) 'Python + Pillow (for just logo)' 'just deps'

if ($script:bad) { Write-Host "`n$script:bad problem(s) found." -ForegroundColor Yellow } else { Write-Host "`nAll good!" -ForegroundColor Green }
