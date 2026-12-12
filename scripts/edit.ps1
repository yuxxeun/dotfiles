# Open one of the dotfiles configs in your editor ($env:EDITOR, else VS Code, else Notepad).
param([string]$What = 'prompt')
$dot = Split-Path $PSScriptRoot
$files = [ordered]@{
  prompt    = 'starship\starship.toml'
  theme     = 'terminal\settings.json'
  info      = 'fastfetch\config.jsonc'
  bash      = 'bash\bashrc'
  pwsh      = 'powershell\profile.ps1'
  cmd       = 'cmd\dotfiles.lua'
  'alias-cmd' = 'cmd\aliases.doskey'
  mintty    = 'mintty\minttyrc'
  vscode    = 'editors\vscode.json'
  hyper     = 'editors\hyper.json'
  packages  = 'packages.txt'
  justfile  = 'justfile'
}
if (-not $files.Contains($What)) {
  Write-Host "Pilih salah satu: $($files.Keys -join ', ')" -ForegroundColor Yellow
  exit 1
}
$path = Join-Path $dot $files[$What]
$editor = if ($env:EDITOR) { $env:EDITOR } elseif (Get-Command code -ErrorAction SilentlyContinue) { 'code' } else { 'notepad' }
& $editor $path
if ($What -in 'theme', 'mintty', 'vscode', 'hyper') { Write-Host "Setelah disimpan, jalankan: just apply" -ForegroundColor DarkGray }
