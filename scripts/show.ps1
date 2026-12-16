# Show fastfetch with the same logo logic as the shells (photo logo if present, else the default logo).
$dot = Split-Path $PSScriptRoot
$cfg = "$dot\fastfetch\config.jsonc"
$local = "$dot\fastfetch\logo.local.txt"
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# Find fastfetch even when this shell's PATH is stale or broken: the saved PATH first,
# then the places winget (user or machine scope) and scoop put it.
$ff = Get-Command fastfetch -ErrorAction SilentlyContinue
if (-not $ff) {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
              [Environment]::GetEnvironmentVariable('Path', 'User')
  $ff = Get-Command fastfetch -ErrorAction SilentlyContinue
}
if (-not $ff) {
  $ff = @(
    "$env:LOCALAPPDATA\Microsoft\WinGet\Links\fastfetch.exe"
    "$env:ProgramFiles\WinGet\Links\fastfetch.exe"
    "$env:ProgramFiles\fastfetch\fastfetch.exe"
    "$env:USERPROFILE\scoop\shims\fastfetch.exe"
  ) + @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Fastfetch-cli.Fastfetch*",
                      "$env:ProgramFiles\WinGet\Packages\Fastfetch-cli.Fastfetch*" `
          -Recurse -Filter fastfetch.exe -ErrorAction SilentlyContinue | ForEach-Object FullName) |
    Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $ff) {
  Write-Host 'fastfetch belum terinstall. Install dengan:' -ForegroundColor Red
  Write-Host '  winget install --id Fastfetch-cli.Fastfetch -e' -ForegroundColor Yellow
  Write-Host 'lalu tutup dan buka lagi terminalnya.' -ForegroundColor Red
  exit 1
}
if ($ff -isnot [string]) { $ff = $ff.Source }

$term = if ("$env:TERM_PROGRAM" -match '^(hyper|vscode|wezterm|mintty)$') { $env:TERM_PROGRAM.ToLower() } else { 'wt' }
if (Test-Path "$dot\fastfetch\logo.local.$term.txt") { $local = "$dot\fastfetch\logo.local.$term.txt" }   # made for this terminal
if (Test-Path $local) {
  $w, $h = 28, 13
  $size = [IO.Path]::ChangeExtension($local, 'size')
  if (Test-Path $size) { $w, $h = (Get-Content $size -TotalCount 1).Trim() -split '\s+' }
  & $ff -c $cfg --logo $local --logo-width $w --logo-height $h
} else {
  $def = "$dot\fastfetch\logo.$term.txt"   # the default logo, drawn for this terminal
  if (-not (Test-Path $def)) { $def = "$dot\fastfetch\logo.txt" }
  & $ff -c $cfg --logo $def
}
