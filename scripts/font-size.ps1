<#
  Terminal font size, per machine (kept in config/font-size.local, not in git).
    font-size.ps1 15      fixed size in points
    font-size.ps1 auto    pick from the screen size (the default)
    font-size.ps1 -Print  print the size in effect (used by install.ps1, console.ps1, editors.ps1)
    font-size.ps1 -Fit    font size + starting window size for this screen
  Points are what Windows Terminal and mintty use; Hyper and the console get the same size in pixels.
#>
param([string]$Size, [switch]$Print, [switch]$Fit)
$dot = Split-Path $PSScriptRoot
$local = "$dot\config\font-size.local"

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

if ($Fit) {
  # Starting window: about 62% x 70% of the screen, centred, never tiny, never huge.
  # Cell size of JetBrains Mono: 0.6 em wide, 1.35 em tall (Windows Terminal's cellHeight).
  $pt = Get-Pt
  $px = $pt * 4 / 3
  try {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea   # minus the taskbar
    $sw, $sh = $b.Width, $b.Height
  } catch { $sw, $sh = 1600, 860 }
  $w = [math]::Round($sw * 0.62); $h = [math]::Round($sh * 0.70)
  $cols = [math]::Floor($w / ($px * 0.6))
  $rows = [math]::Floor(($h - 50) / ($px * 1.35))   # 50 px: tab bar + padding
  [pscustomobject]@{
    Pt = $pt; Px = [int][math]::Round($px)
    Cols = [int][math]::Min(160, [math]::Max(80, $cols))
    Rows = [int][math]::Min(50, [math]::Max(20, $rows))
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
