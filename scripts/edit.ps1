# Open one of the dotfiles configs in your editor ($env:EDITOR, else VS Code, else Notepad).
param([string]$What = 'prompt')
$dot = Split-Path $PSScriptRoot
$files = [ordered]@{
  prompt    = 'config\starship.toml'
  theme     = 'config\themes.json'
  terminal  = 'config\terminal.json'
  info      = 'fastfetch\config.jsonc'
  bash      = 'shell\bashrc'
  pwsh      = 'shell\profile.ps1'
  cmd       = 'shell\cmd.lua'
  'alias-cmd' = 'shell\aliases.doskey'
  mintty    = 'config\minttyrc'
  vim       = 'config\vimrc'
  nvim      = 'config\nvim\init.lua'
  wezterm   = 'config\wezterm\dotfiles\init.lua'
  vscode    = 'config\vscode.json'
  hyper     = 'config\hyper.json'
  packages  = 'packages\core.txt'
  stacks    = 'packages\stacks.txt'
  git       = 'config\gitconfig'
  justfile  = 'justfile'
}
if (-not $files.Contains($What)) {
  Write-Host "Pilih salah satu: $($files.Keys -join ', ')" -ForegroundColor Yellow
  exit 1
}
$path = Join-Path $dot $files[$What]
$editor = if ($env:EDITOR) { $env:EDITOR } elseif (Get-Command code -ErrorAction SilentlyContinue) { 'code' } else { 'notepad' }
& $editor $path
if ($What -in 'theme', 'terminal', 'mintty', 'vscode', 'hyper') { Write-Host "Setelah disimpan, jalankan: just apply" -ForegroundColor DarkGray }
