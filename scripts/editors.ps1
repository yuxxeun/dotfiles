# Catppuccin (current dot theme) + Nerd Font for editors/terminals outside Windows Terminal:
# VS Code (and forks), Hyper. Merges into existing settings; your other settings stay.
$dot = Split-Path $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }
. "$PSScriptRoot\lib.ps1"
function Backup($p) { Backup-File $p | Out-Null }   # skips unchanged files, keeps the first + newest 3

$want = Get-Content "$dot\config\vscode.json" -Raw | ConvertFrom-Json
# colours from the current dot theme: its VS Code theme, Catppuccin icons, terminal colours to match
$th = & "$PSScriptRoot\theme.ps1" -Get
$want | Add-Member 'workbench.colorTheme' $th.VsTheme -Force
$icons = if ($th.Catppuccin) { "catppuccin-$($th.Key)" } elseif ($th.Dark) { 'catppuccin-mocha' } else { 'catppuccin-latte' }
$want | Add-Member 'workbench.iconTheme' $icons -Force
$term = [ordered]@{ 'terminal.background' = $th.P.base; 'terminal.foreground' = $th.P.text; 'terminalCursor.foreground' = $th.P.rosewater; 'terminal.selectionBackground' = "$($th.P.surface2)99" }
$an = 'Black', 'Red', 'Green', 'Yellow', 'Blue', 'Magenta', 'Cyan', 'White'
for ($i = 0; $i -lt 8; $i++) { $term["terminal.ansi$($an[$i])"] = $th.Ansi[$i]; $term["terminal.ansiBright$($an[$i])"] = $th.Ansi[$i + 8] }
$want | Add-Member 'workbench.colorCustomizations' ([pscustomobject]$term) -Force
$editors = @(
  @{ name = 'VS Code';          dir = "$env:APPDATA\Code\User";           cli = 'code' },
  @{ name = 'VS Code Insiders'; dir = "$env:APPDATA\Code - Insiders\User"; cli = 'code-insiders' },
  @{ name = 'Cursor';           dir = "$env:APPDATA\Cursor\User";         cli = 'cursor' },
  @{ name = 'Windsurf';         dir = "$env:APPDATA\Windsurf\User";       cli = 'windsurf' },
  @{ name = 'VSCodium';         dir = "$env:APPDATA\VSCodium\User";       cli = 'codium' }
)
foreach ($e in $editors) {
  if (-not (Test-Path (Split-Path $e.dir))) { continue }
  $file = "$($e.dir)\settings.json"
  try {
    $s = if (Test-Path $file) { Read-Jsonc $file } else { New-Object psobject }
  } catch { Write-Host "  ! $($e.name): settings.json tidak bisa dibaca, dilewati" -ForegroundColor Yellow; continue }
  foreach ($p in $want.PSObject.Properties) {
    if ($p.Name -eq 'workbench.colorCustomizations' -and $s.($p.Name)) {
      foreach ($c in $p.Value.PSObject.Properties) { $s.($p.Name) | Add-Member $c.Name $c.Value -Force }
    } else { $s | Add-Member $p.Name $p.Value -Force }
  }
  Backup $file
  New-Item -ItemType Directory -Force $e.dir | Out-Null
  [IO.File]::WriteAllText($file, ($s | ConvertTo-Json -Depth 32), $utf8)
  if (Get-Command $e.cli -ErrorAction SilentlyContinue) {
    # `code` prints Node warnings on stderr; under 'Stop' PowerShell 5.1 would treat them as fatal
    $eap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    foreach ($x in @($th.VsExt, 'Catppuccin.catppuccin-vsc-icons') | Select-Object -Unique) {
      & $e.cli --install-extension $x 2>&1 | Out-Null
      if ($LASTEXITCODE) { Write-Host "  ! $($e.name): extension $x tidak bisa dipasang" -ForegroundColor Yellow }
    }
    $ErrorActionPreference = $eap
    Say "$($e.name): $($th.VsTheme) theme + icons, fonts, indentation"
  } else { Say "$($e.name): settings applied (install the $($th.VsExt) extension yourself)" }
}

# Hyper: theme colours (Catppuccin via its plugin, others directly), Nerd Font, spacing, window size.
$hyper = @("$env:APPDATA\Hyper\.hyper.js", "$HOME\.hyper.js") | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($hyper) {
  $t = [IO.File]::ReadAllText($hyper)
  $h = Get-Content "$dot\config\hyper.json" -Raw | ConvertFrom-Json
  # Hyper sizes fonts in CSS pixels, the other terminals in points: 14 pt = 19 px
  $fit = & "$PSScriptRoot\font-size.ps1" -Fit; $pt = $fit.Pt
  $h | Add-Member fontSize ([string][math]::Round($pt * 4 / 3)) -Force
  foreach ($p in $h.PSObject.Properties) {
    $t = [regex]::Replace($t, "(?m)^(\s*$($p.Name):\s*)[^\r\n]*?(,?\s*(//[^\r\n]*)?)$", { param($m) $m.Groups[1].Value + $p.Value + ',' }, 'None')
  }
  # The size a window opens at, in pixels, centred on the screen. Set by our own local plugin
  # (config/hyper-window.js), once per window: a window you resize by hand keeps its size.
  # It replaces hyper-window-size, which set the size again on every config reload and new tab.
  $plug = "$(Split-Path $hyper)\.hyper_plugins\local\dotfiles-window"
  New-Item -ItemType Directory -Force $plug | Out-Null
  Copy-Item "$dot\config\hyper-window.js" "$plug\index.js" -Force
  $win = "dotfilesWindow: {`n            width: $($fit.Width),`n            height: $($fit.Height),`n            x: $($fit.X),`n            y: $($fit.Y)`n        },"
  $t = [regex]::Replace($t, '[ \t]*hyperWindowSize\s*:\s*\{[^}]*\},?[ \t]*\r?\n?', '')
  $t = [regex]::Replace($t, '"hyper-window-size"\s*,?\s*', '')
  if ($t -match 'dotfilesWindow\s*:\s*\{') { $t = [regex]::Replace($t, 'dotfilesWindow\s*:\s*\{[^}]*\},?', { param($m) $win }) }
  else { $t = [regex]::Replace($t, '(config:\s*\{)', { param($m) $m.Value + "`n        $win" }, 'None') }
  if ($t -notmatch '"dotfiles-window"') {
    if ($t -match '(?m)^\s*localPlugins:\s*\[') { $t = [regex]::Replace($t, '(?m)^(\s*localPlugins:\s*\[)', '$1"dotfiles-window", ') }
    else { $t = [regex]::Replace($t, '(?m)^(\s*plugins:\s*\[[^\]]*\],?)', "`$1`n    localPlugins: [`"dotfiles-window`"],") }
  }
  function Set-HyperKey($name, $value) {   # replace `name: ...,` in the config, or add it at the top
    if ($t -match "(?m)^\s*$($name)\s*:") { $script:t = [regex]::Replace($t, "(?m)^(\s*$($name)\s*:\s*)[^\r\n]*", { param($m) $m.Groups[1].Value + "$value," }) }
    else { $script:t = [regex]::Replace($t, '(config:\s*\{)', { param($m) $m.Value + "`n        ${name}: $value," }, 'None') }
  }
  $t = [regex]::Replace($t, '(localPlugins:\s*\[[^\]]*?)"@catppuccin/hyper[^"]*"\s*,?\s*', '$1')   # put there by mistake before
  if ($th.Catppuccin) {
    # the @catppuccin/hyper plugin paints the window in the chosen flavour
    Set-HyperKey 'theme' "'catppuccin-$($th.Key)'"
    if ($t -notmatch '@catppuccin/hyper') { $t = $t -replace '(?m)^(\s*plugins:\s*\[)', '$1"@catppuccin/hyper", ' }
  } else {
    # other themes: no plugin (it would paint Catppuccin over them), colours straight from the palette
    $t = [regex]::Replace($t, '"@catppuccin/hyper[^"]*"\s*,?\s*', '')
    $c = $th.P; $a = $th.Ansi
    Set-HyperKey 'backgroundColor' "'$($c.base)'"; Set-HyperKey 'foregroundColor' "'$($c.text)'"
    Set-HyperKey 'cursorColor' "'$($c.rosewater)'"; Set-HyperKey 'selectionColor' "'$($c.surface2)99'"; Set-HyperKey 'borderColor' "'$($c.crust)'"
    $n = 'black', 'red', 'green', 'yellow', 'blue', 'magenta', 'cyan', 'white'
    $cols = (0..7 | ForEach-Object { "            $($n[$_]): '$($a[$_])'," }) + (0..7 | ForEach-Object { "            light$($n[$_].Substring(0, 1).ToUpper())$($n[$_].Substring(1)): '$($a[$_ + 8])'," })
    $block = "colors: {`n" + ($cols -join "`n") + "`n        },"
    if ($t -match 'colors\s*:\s*\{') { $t = [regex]::Replace($t, 'colors\s*:\s*\{[^}]*\},?', { param($m) $block }) }
    else { $t = [regex]::Replace($t, '(config:\s*\{)', { param($m) $m.Value + "`n        $block" }, 'None') }
  }
  Backup $hyper
  [IO.File]::WriteAllText($hyper, $t, $utf8)
  Say "Hyper: $($th.Label) + Nerd Font ($([math]::Round($pt * 4 / 3)) px = $pt pt), window $($fit.Width)x$($fit.Height)"
}
