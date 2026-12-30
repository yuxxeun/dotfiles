# ── dotfiles · PowerShell ───────────────────────────────────
# Dot-sourced from $PROFILE (a small stub written by install.ps1).
if (-not $env:DOTFILES) { $env:DOTFILES = "$HOME\dotfiles" }
# Version managers first: mise's shims (node, python, ... per project) and Corepack's pnpm (dotfiles\bin)
foreach ($d in "$env:LOCALAPPDATA\dotfiles\bin", "$env:LOCALAPPDATA\mise\shims") {
  if ([IO.Directory]::Exists($d)) { $env:Path = (@($d) + @($env:Path -split ';' | Where-Object { $_ -and $_ -ne $d })) -join ';' }
}
# Prompt config with the `dot theme` palette (a generated copy), rebuilt after you edit the prompt or palettes
$sc = "$env:LOCALAPPDATA\dotfiles\starship.toml"
$scDate = [IO.File]::GetLastWriteTimeUtc($sc)   # year 1601 when missing
if ([IO.File]::GetLastWriteTimeUtc("$env:DOTFILES\config\starship.toml") -gt $scDate -or
    [IO.File]::GetLastWriteTimeUtc("$env:DOTFILES\config\themes.json") -gt $scDate) {
  & "$env:DOTFILES\scripts\theme.ps1" -Starship
}
$env:STARSHIP_CONFIG = if ([IO.File]::Exists($sc)) { $sc } else { "$env:DOTFILES\config\starship.toml" }
Remove-Variable sc, scDate
if (-not $env:STARSHIP_LOG) { $env:STARSHIP_LOG = 'error' }   # no [WARN] lines above the prompt
[Console]::OutputEncoding = [Text.Encoding]::UTF8
# Find the tools used below with plain file checks on PATH (Get-Command costs ~200 ms on first use)
$script:apps = @{}
foreach ($dir in $env:Path -split ';') {
  if (-not $dir) { continue }
  foreach ($n in 'starship', 'zoxide', 'eza', 'fastfetch', 'lazygit') {
    if (-not $apps[$n] -and [IO.File]::Exists("$dir\$n.exe")) { $apps[$n] = "$dir\$n.exe" }
  }
}
function Test-Cmd($n) { [bool]$apps[$n] }

# `starship init` / `zoxide init` are slow (starship ~1 s), so their scripts are cached
# and only regenerated when the tool's exe is newer than the cache.
$cacheDir = "$env:LOCALAPPDATA\dotfiles\cache"
function Get-InitScript($name, [scriptblock]$generate) {
  $file = "$cacheDir\$name.ps1"
  if (-not (Test-Path $file) -or (Get-Item $apps[$name]).LastWriteTime -gt (Get-Item $file).LastWriteTime) {
    New-Item -ItemType Directory -Force $cacheDir | Out-Null
    [IO.File]::WriteAllText($file, (& $generate | Out-String), [Text.UTF8Encoding]::new($true))
  }
  $file
}
if (Test-Cmd starship) {
  . (Get-InitScript starship {
    # the init runs starship once more at every start for the continuation prompt: store its output instead
    $env:STARSHIP_SHELL = 'pwsh'
    $cont = (& $apps.starship prompt --continuation | Out-String).TrimEnd("`r", "`n") -replace "'", "''"
    (& $apps.starship init powershell --print-full-init | Out-String) -replace
      '(?s)Set-PSReadLineOption -ContinuationPrompt \(\s*Invoke-Native.*?\)\s*\)', "Set-PSReadLineOption -ContinuationPrompt '$cont'"
  })
}
if (Test-Cmd zoxide)   { . (Get-InitScript zoxide   { & $apps.zoxide init powershell }) }

if (Get-Module PSReadLine) {
  # no bell (Windows Terminal flashes the screen on it) when a key does nothing
  Set-PSReadLineOption -BellStyle None
  # Inline prediction: ListView searches and redraws a whole list on every key, which makes typing lag.
  # Needs PSReadLine 2.1+ (Windows PowerShell 5.1 ships an older one): stay silent if missing.
  try { Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView -ErrorAction Stop } catch {}
  try { Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ErrorAction Stop } catch {}
}

if (Test-Cmd eza) {
  Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue
  # Listing indented 3 columns, in line with the prompt text after "╭─ ".
  # Only on screen: redirected output stays plain eza.
  function Invoke-Eza {
    if ([Console]::IsOutputRedirected) { eza @args; return }
    $w = $Host.UI.RawUI.WindowSize.Width - 3
    eza --color=always --icons=always --width $w @args | ForEach-Object { "   $_" }
  }
  function ls   { Invoke-Eza --grid --icons --group-directories-first @args }
  function ll   { Invoke-Eza -lh --icons --git --group-directories-first @args }
  function la   { Invoke-Eza -lah --icons --git --group-directories-first @args }
  function tree { Invoke-Eza --tree --icons @args }
}
if (Test-Cmd fastfetch) {
  function ff {
    $cfg = "$env:DOTFILES\fastfetch\config.jsonc"
    # your own photo (not in git), in the version made for this terminal's cell shape
    $term = if ("$env:TERM_PROGRAM" -match '^(hyper|vscode|wezterm|mintty)$') { $env:TERM_PROGRAM.ToLower() } else { 'wt' }
    $local = "$env:DOTFILES\fastfetch\logo.local.$term.txt"
    if (-not (Test-Path $local)) { $local = "$env:DOTFILES\fastfetch\logo.local.txt" }
    if (Test-Path $local) {
      $w, $h = 28, 13   # size written by photo2logo.py
      $sizeFile = [IO.Path]::ChangeExtension($local, 'size')
      if (Test-Path $sizeFile) { $w, $h = (Get-Content $sizeFile -TotalCount 1).Trim() -split '\s+' }
      fastfetch.exe -c $cfg --logo $local --logo-width $w --logo-height $h @args
    }
    else {   # the default logo, drawn for this terminal's cell shape
      $def = "$env:DOTFILES\fastfetch\logo.$term.txt"
      if (-not (Test-Path $def)) { $def = "$env:DOTFILES\fastfetch\logo.txt" }
      fastfetch.exe -c $cfg --logo $def @args
    }
  }
}
Remove-Item Alias:curl -Force -ErrorAction SilentlyContinue   # real curl, not Invoke-WebRequest
Remove-Item Alias:wget -Force -ErrorAction SilentlyContinue
Set-Alias curl curl.exe
Set-Alias g git
if (Test-Cmd lazygit) { Set-Alias lg lazygit }
function myip    { curl.exe -s https://ifconfig.me; "" }
function weather { curl.exe -s "wttr.in/?0" }
function ~       { Set-Location $HOME }   # type ~ to jump home (same in bash and cmd)
function dotup   { git -C $env:DOTFILES pull --ff-only; . $PROFILE }
function dot     { just --justfile "$env:DOTFILES\justfile" --working-directory $env:DOTFILES @args }   # dotfiles tasks from anywhere

$local = "$HOME\.profile.local.ps1"
if (Test-Path $local) { . $local }

# Greeting once per window (same as bash / cmd), but not for `pwsh -Command ...`, scripts or captured output
# (-NoExit stays interactive: VS Code starts its terminal as `pwsh -NoExit -Command <shell integration>`)
$psArgs = [Environment]::GetCommandLineArgs()
$scripted = [Console]::IsOutputRedirected -or (
  ($psArgs | Where-Object { $_ -match '^[-/](c|command|f|file|e|ec|encodedcommand|noni|noninteractive)$' }) -and
  -not ($psArgs | Where-Object { $_ -match '^[-/](noe|noexit)$' }))
if (-not $env:DOTFILES_GREETED -and -not $scripted) {
  $env:DOTFILES_GREETED = '1'
  if (Test-Cmd fastfetch) { ff }
  # "dotfiles has updates" note, from a check that runs in the background at most once a day
  $uf = "$env:LOCALAPPDATA\dotfiles\update.txt"
  $uv = if ([IO.File]::Exists($uf)) { @([IO.File]::ReadAllText($uf).Trim() -split ' ') + @(0, 0) } else { @(0, 0) }
  $ut, $un = $uv[0], $uv[1]
  if ("$un" -match '^\d+$' -and [int]$un -gt 0) {
    Write-Host "  $([char]::ConvertFromUtf32(0xF06B0))  dotfiles: $un update baru di GitHub. Jalankan: dot update`n" -ForegroundColor Yellow
  }
  # stack updates waiting (dot stack auto), written by the same daily check
  $sf = "$env:LOCALAPPDATA\dotfiles\stack-updates.txt"
  if ([IO.File]::Exists($sf)) {
    $sn, $sl = [IO.File]::ReadAllText($sf).Trim() -split ' ', 2
    if ("$sn" -match '^[1-9]') { Write-Host "  $([char]::ConvertFromUtf32(0xF06B0))  stack: update $sl. Jalankan: dot stack upgrade`n" -ForegroundColor Yellow }
  }
  Remove-Variable sf, sn, sl -ErrorAction SilentlyContinue
  if (-not ("$ut" -match '^\d+$') -or [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - [long]$ut -gt 86400) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$env:DOTFILES\scripts\update-check.ps1`""
  }
  Remove-Variable uf, uv, ut, un
}
