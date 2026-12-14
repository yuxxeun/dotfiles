# Install JetBrainsMono Nerd Font for all users (needs admin).
# Per-user fonts are invisible to programs running as Administrator, so an elevated
# terminal would fall back to another font and show boxes instead of icons.
param([string]$Source = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts")   # where install.ps1 put the per-user copy
$src = $Source
$dst = "$env:WINDIR\Fonts"
$reg = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
foreach ($variant in 'NerdFont', 'NerdFontMono') { foreach ($style in 'Regular', 'Bold', 'Italic', 'BoldItalic') {
  $file = "JetBrainsMono$variant-$style.ttf"
  if (-not (Test-Path "$src\$file")) { continue }
  if (-not (Test-Path "$dst\$file")) { Copy-Item "$src\$file" "$dst\$file" -Force }
  $family = if ($variant -eq 'NerdFontMono') { 'JetBrainsMono NFM' } else { 'JetBrainsMono NF' }
  $name = "$family " + ($style -replace 'BoldItalic', 'Bold Italic') + ' (TrueType)'
  New-ItemProperty -Path $reg -Name $name -Value $file -PropertyType String -Force | Out-Null
} }
Write-Host 'Font installed for all users (also visible as Administrator).' -ForegroundColor Green
