# One-line setup for a fresh Windows machine:
#   irm https://raw.githubusercontent.com/yuxxeun/dotfiles/main/bootstrap.ps1 | iex
# Installs Git if needed, clones this repo to ~\dotfiles (or pulls if it exists), then runs install.ps1.
# Override with env vars before running: $env:DOTFILES_REPO = 'user/repo'; $env:DOTFILES_DIR = 'D:\dotfiles'

$ErrorActionPreference = 'Stop'
$repo = if ($env:DOTFILES_REPO) { $env:DOTFILES_REPO } else { 'yuxxeun/dotfiles' }
$dir  = if ($env:DOTFILES_DIR)  { $env:DOTFILES_DIR }  else { Join-Path $HOME 'dotfiles' }

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host '> Installing Git...' -ForegroundColor Magenta
  winget install --id Git.Git -e --silent --accept-source-agreements --accept-package-agreements --disable-interactivity
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

if (Test-Path (Join-Path $dir '.git')) {
  Write-Host "> Updating $dir" -ForegroundColor Magenta
  git -C $dir pull --ff-only
} else {
  Write-Host "> Cloning $repo -> $dir" -ForegroundColor Magenta
  git clone "https://github.com/$repo.git" $dir
}

powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir 'install.ps1')
