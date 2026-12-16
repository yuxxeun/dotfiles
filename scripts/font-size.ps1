<#
  Terminal font size, per machine (kept in config/font-size.local, not in git).
    font-size.ps1 15      fixed size in points
    font-size.ps1 auto    pick from the screen size (the default)
    font-size.ps1 -Print  print the size in effect (used by install.ps1, console.ps1, editors.ps1)
    font-size.ps1 -Fit    font size + starting window size (cells, and pixels for Hyper)
    font-size.ps1 -Window 125x20   starting window size in characters (auto = 125x20, the default;
                                   kept in config/window-size.local)
  Points are what Windows Terminal and mintty use; Hyper and the console get the same size in pixels.
#>
param([string]$Size, [switch]$Print, [switch]$Fit, [string]$Window)
$dot = Split-Path $PSScriptRoot
$local = "$dot\config\font-size.local"
$winLocal = "$dot\config\window-size.local"
$DefaultCols, $DefaultRows = 125, 20

function Get-AutoSize {
  # Height of the main screen in scaled pixels (what you see after Windows' 125%/150% scaling).
  # Small laptop screens get a smaller font so ~30 lines still fit; big screens a larger one.
  try {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $h = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Height
  } catch { return 14 }
  if ($h -le 720) { 12 } elseif ($h -le 800) { 13 } elseif ($h -le 960) { 14 } elseif ($h -le 1200) { 15 } else { 16 }
}

function Get-Pt {
  $v = if (Test-Path $local) { (Get-Content $local -TotalCount 1).Trim() } else { '' }
  if ($v -match '^\d+$') { [int]$v } else { Get-AutoSize }
}

if ($Print) { Get-Pt; return }

if ($Window) {
  if ($Window -eq 'auto') { Remove-Item $winLocal -ErrorAction SilentlyContinue; Write-Host "Window: ${DefaultCols}x$DefaultRows characters (the default)" -ForegroundColor Magenta }
  elseif ($Window -match '^(\d+)\s*[x, ]\s*(\d+)$' -and [int]$Matches[1] -ge 40 -and [int]$Matches[1] -le 400 -and [int]$Matches[2] -ge 10 -and [int]$Matches[2] -le 150) {
    Set-Content $winLocal "$($Matches[1])x$($Matches[2])"
    Write-Host "Window: $($Matches[1])x$($Matches[2]) characters (this machine)" -ForegroundColor Magenta
  }
  else { Write-Host 'Use columns x rows, e.g. 125x20, or auto.' -ForegroundColor Red; exit 1 }
  return
}

if ($Fit) {
  # A new window opens at the same number of characters on every screen (125 x 20 unless
  # `dot window-size` says otherwise), centred. Windows Terminal, mintty and the console take
  # characters; Hyper takes pixels, worked out from its font size, line height and padding.
  # Only a screen too small for it gets fewer characters.
  $pt = Get-Pt
  $px = [math]::Round($pt * 4 / 3)              # Hyper's font size in CSS pixels
  $cols, $rows = $DefaultCols, $DefaultRows
  if ((Test-Path $winLocal) -and ((Get-Content $winLocal -TotalCount 1) -match '^(\d+)x(\d+)$')) { $cols, $rows = [int]$Matches[1], [int]$Matches[2] }
  try {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea   # minus the taskbar
    $sw, $sh = $b.Width, $b.Height
  } catch { $sw, $sh = 1600, 860 }
  # Hyper (xterm.js): a cell is 0.6 em wide; a row is the font's own height (1.32 em, whole
  # pixels) times lineHeight. Plus padding, the scrollbar and the title bar.
  $hy = Get-Content "$dot\config\hyper.json" -Raw | ConvertFrom-Json
  $lh = [double]("$($hy.lineHeight)" -replace "[^\d.]", ''); if (-not $lh) { $lh = 1.2 }
  $pad = @([regex]::Matches("$($hy.padding)", '\d+') | ForEach-Object { [int]$_.Value })
  $padV, $padH = if ($pad.Count -ge 2) { (2 * $pad[0]), (2 * $pad[1]) } elseif ($pad.Count) { (2 * $pad[0]), (2 * $pad[0]) } else { 0, 0 }
  $cellW = $px * 0.6
  $cellH = [math]::Floor($px * 1.32) * $lh
  $chromeW = $padH + 16          # scrollbar + border
  $chromeH = $padV + 36          # title bar
  # too big for this screen: fewer characters, keeping a margin of 5% around
  $cols = [int][math]::Min($cols, [math]::Floor(($sw * 0.95 - $chromeW) / $cellW))
  $rows = [int][math]::Min($rows, [math]::Floor(($sh * 0.95 - $chromeH) / $cellH))
  $w = [math]::Ceiling($cols * $cellW + $chromeW)
  $h = [math]::Ceiling($rows * $cellH + $chromeH)
  [pscustomobject]@{
    Pt = $pt; Px = [int]$px
    Cols = $cols; Rows = $rows
    Width = [int]$w; Height = [int]$h
    X = [int][math]::Round(($sw - $w) / 2); Y = [int][math]::Round(($sh - $h) / 2)
  }
  return
}

if ($Size -eq 'auto' -or -not $Size) {
  Remove-Item $local -ErrorAction SilentlyContinue
  Write-Host "Font size: auto ($(Get-AutoSize) pt on this screen)" -ForegroundColor Magenta
} elseif ($Size -match '^\d+$' -and [int]$Size -ge 8 -and [int]$Size -le 40) {
  Set-Content $local $Size
  Write-Host "Font size: $Size pt (this machine)" -ForegroundColor Magenta
} else {
  Write-Host "Use a number from 8 to 40, or auto." -ForegroundColor Red; exit 1
}
