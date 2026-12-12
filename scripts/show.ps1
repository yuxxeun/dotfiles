# Show fastfetch with the same logo logic as the shells (photo logo if present, else synthwave).
$dot = Split-Path $PSScriptRoot
$cfg = "$dot\fastfetch\config.jsonc"
$local = "$dot\fastfetch\logo.local.txt"
[Console]::OutputEncoding = [Text.Encoding]::UTF8
# winget puts fastfetch in WinGet\Links; a shell opened before install (or a broken PATH) may lack it
if (-not (Get-Command fastfetch -ErrorAction SilentlyContinue)) {
  $env:Path += ";$env:LOCALAPPDATA\Microsoft\WinGet\Links"
}
if (Test-Path $local) {
  $w, $h = 28, 13
  $size = "$dot\fastfetch\logo.local.size"
  if (Test-Path $size) { $w, $h = (Get-Content $size -TotalCount 1).Trim() -split '\s+' }
  fastfetch -c $cfg --logo $local --logo-width $w --logo-height $h
} else {
  fastfetch -c $cfg --logo "$dot\fastfetch\logo.txt"
}
