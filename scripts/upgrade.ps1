# Update the apps dotfiles manages (packages/core.txt + the stacks you picked) with winget,
# then rebuild the cached shell start-up scripts, which depend on the tool versions.
$ErrorActionPreference = 'Continue'
$dot = Split-Path $PSScriptRoot
function Read-Ids($lines) { foreach ($l in $lines) { $l = $l.Trim(); if ($l -and -not $l.StartsWith('#') -and -not $l.StartsWith('[')) { ($l -split '\s+')[0] } } }

. "$PSScriptRoot\lib.ps1"
$ids = @(Read-Ids (Get-Content "$dot\packages\core.txt"))
$held = @()   # exact versions picked with `dot stack name@version`: left alone
$chosen = "$dot\packages\stacks.local"
if (Test-Path $chosen) {
  $want = @(Get-Content $chosen | Where-Object { $_ -and -not $_.StartsWith('#') })
  $stacks = Read-Stacks "$dot\packages\stacks.txt"
  $pins = Read-Pins "$dot\packages\versions.local"
  foreach ($n in $want) {
    if (-not $stacks.Contains($n)) { continue }
    foreach ($a in $stacks[$n].apps) {
      $r = Resolve-App $a $pins
      if ($r.version) { $held += [pscustomobject]@{ id = $r.id; version = $r.version; stack = $n } } else { $ids += $r.id }
    }
  }
}
$ids = @($ids | Select-Object -Unique)

Write-Host "`nUpgrading $($ids.Count) apps" -ForegroundColor Magenta
$n = 0
foreach ($id in $ids) {
  Write-Host ('  {0,-36}' -f $id) -NoNewline -ForegroundColor DarkGray
  winget upgrade --id $id -e --silent --accept-source-agreements --accept-package-agreements --disable-interactivity 2>&1 | Out-Null
  switch ($LASTEXITCODE) {
    0            { Write-Host 'upgraded' -ForegroundColor Green; $n++ }
    -1978335189  { Write-Host 'up to date' -ForegroundColor DarkGray }        # no newer version
    -1978335212  { Write-Host 'not installed' -ForegroundColor DarkGray }     # dot install / dot stack adds it
    default      { Write-Host "failed (winget $LASTEXITCODE)" -ForegroundColor Yellow }
  }
}
foreach ($h in $held) { Write-Host ('  {0,-36}' -f $h.id) -NoNewline -ForegroundColor DarkGray; Write-Host "kept at $($h.version) (dot stack $($h.stack) to change)" -ForegroundColor DarkGray }
# starship / zoxide / fzf init scripts are cached per tool version
Remove-Item "$env:LOCALAPPDATA\dotfiles\cache" -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "`n  $n upgraded. Open a new terminal to use the new versions." -ForegroundColor Green
