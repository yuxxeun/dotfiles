# Background check for dotfiles updates (and stack updates, see `dot stack auto`), started at most once a day
# by the shell greeting.
# Writes "<unix time> <commits behind>" to %LOCALAPPDATA%\dotfiles\update.txt; the greeting only reads that
# file, so opening a terminal never waits for the network.
$ErrorActionPreference = 'SilentlyContinue'
$dot = Split-Path $PSScriptRoot
$file = "$env:LOCALAPPDATA\dotfiles\update.txt"
$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$old = if (Test-Path $file) { ((Get-Content $file -TotalCount 1) -split ' ')[1] } else { '0' }
New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
Set-Content $file "$now $old"   # claim today's check first, so other windows don't start one too

git -C $dot fetch --quiet 2>$null
if ($LASTEXITCODE -ne 0) { return }   # offline: keep the last answer
$behind = git -C $dot rev-list --count 'HEAD..@{u}' 2>$null
if ($LASTEXITCODE -eq 0 -and "$behind".Trim() -match '^\d+$') { Set-Content $file "$now $("$behind".Trim())" }

# Stack updates (dot stack auto): install them, or only note them for the greeting (stack-updates.txt)
. "$PSScriptRoot\lib.ps1"
$auto = Get-StackAuto $dot
if ($auto -ne 'off' -and (Test-Path "$dot\packages\stacks.local")) {
  if ($auto -eq 'install') { & "$PSScriptRoot\upgrade.ps1" -StacksOnly -Log *> $null }
  & "$PSScriptRoot\upgrade.ps1" -Check *> $null
}
