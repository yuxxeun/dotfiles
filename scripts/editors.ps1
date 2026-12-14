# Catppuccin Mocha + Nerd Font for editors/terminals outside Windows Terminal:
# VS Code (and forks), Hyper. Merges into existing settings; your other settings stay.
$dot = Split-Path $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }
function Backup($p) { if (Test-Path $p) { Copy-Item $p "$p.bak-$(Get-Date -Format yyyyMMdd-HHmmss)" } }

# VS Code settings.json is JSONC: drop // comments (outside strings) and trailing commas before parsing.
function Read-Jsonc($path) {
  $t = [IO.File]::ReadAllText($path)
  $t = [regex]::Replace($t, '("(?:\\.|[^"\\])*")|//[^\n]*|/\*[\s\S]*?\*/', { param($m) if ($m.Groups[1].Success) { $m.Value } else { '' } })
  $t = [regex]::Replace($t, '("(?:\\.|[^"\\])*")|,(\s*[}\]])', { param($m) if ($m.Groups[1].Success) { $m.Value } else { $m.Groups[2].Value } })
  if ($t.Trim()) { $t | ConvertFrom-Json } else { New-Object psobject }
}

$want = Get-Content "$dot\config\vscode.json" -Raw | ConvertFrom-Json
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
    foreach ($x in 'Catppuccin.catppuccin-vsc', 'Catppuccin.catppuccin-vsc-icons') { & $e.cli --install-extension $x 2>&1 | Out-Null }
    Say "$($e.name): Catppuccin theme + icons, fonts, indentation"
  } else { Say "$($e.name): settings applied (install the Catppuccin extension yourself)" }
}

# Hyper: the @catppuccin/hyper plugin gives the colours; set the Nerd Font and spacing.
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
  # starting window (hyper-window-size plugin), in pixels, centred on the screen
  $win = "hyperWindowSize: {`n            width: $($fit.Width),`n            height: $($fit.Height),`n            startX: $($fit.X),`n            startY: $($fit.Y)`n        },"
  if ($t -match 'hyperWindowSize\s*:\s*\{') { $t = [regex]::Replace($t, 'hyperWindowSize\s*:\s*\{[^}]*\},?', { param($m) $win }) }
  else { $t = [regex]::Replace($t, '(config:\s*\{)', { param($m) $m.Value + "`n        $win" }, 'None') }
  if ($t -notmatch 'hyper-window-size') { $t = $t -replace '(plugins:\s*\[)', '$1"hyper-window-size", ' }
  if ($t -notmatch '@catppuccin/hyper') { $t = $t -replace '(plugins:\s*\[)', '$1"@catppuccin/hyper", ' }
  Backup $hyper
  [IO.File]::WriteAllText($hyper, $t, $utf8)
  Say "Hyper: Catppuccin + Nerd Font ($([math]::Round($pt * 4 / 3)) px = $pt pt), window $($fit.Width)x$($fit.Height)"
}
