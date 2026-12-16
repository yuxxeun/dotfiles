<#
  Check packages/stacks.txt against winget:
    - every winget id still exists          (with -Strict a missing one fails: CI)
    - newer release lines than those listed  (a warning: add them to stacks.txt by hand)
  dot stack-check
#>
param([switch]$Strict)
$ErrorActionPreference = 'Continue'
$dot = Split-Path $PSScriptRoot
. "$PSScriptRoot\lib.ps1"
$ci = [bool]$env:GITHUB_ACTIONS
function Write-Warn($m) { if ($ci) { Write-Host "::warning::$m" } else { Write-Host "  ! $m" -ForegroundColor Yellow } }

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Write-Warn 'winget not found: stacks.txt not checked'; exit 0 }
$stacks = Read-Stacks "$dot\packages\stacks.txt"
$apps = @(foreach ($n in $stacks.Keys) { foreach ($a in $stacks[$n].apps) { if ($a.kind -eq 'winget') { [pscustomobject]@{ stack = $n; app = $a } } } })

# an id exists when winget lists versions for it (fetched in parallel, cached for a day)
Start-VersionPrefetch @($apps | ForEach-Object { $_.app.alts.id }) -Wait
$missing = @()
Write-Host "`nwinget ids" -ForegroundColor Magenta
foreach ($x in $apps) {
  foreach ($l in $x.app.alts) {
    $v = @(Get-AppVersions $l.id)
    if ($v) { Write-Host ('  [ok] {0,-40} {1}' -f $l.id, $v[0]) -ForegroundColor Green }
    else { Write-Host "  [!!] $($l.id) ($($x.stack)): winget has no such id" -ForegroundColor Red; $missing += $l.id }
  }
}
Stop-VersionPrefetch

# newer lines: the ids around a numbered line (Python.Python.3.15 -> Python.Python.<n.n>)
Write-Host "`nRelease lines" -ForegroundColor Magenta
$newer = 0
foreach ($x in $apps) {
  $a = $x.app
  $num = @($a.alts | Where-Object { "$($_.label)" -match '^\d+(\.\d+)?$' })
  if (-not $num) { continue }
  $first = $num[0]
  $at = $first.id.IndexOf($first.label)
  $prefix = $first.id.Substring(0, $at)
  $re = '^' + [regex]::Escape($prefix) + '(\d+(?:\.\d+)?)' + [regex]::Escape($first.id.Substring($at + $first.label.Length)) + '$'
  $top = ($num | ForEach-Object label | Sort-Object { [regex]::Replace($_, '\d+', { param($m) $m.Value.PadLeft(6, '0') }) } -Descending)[0]
  $found = @(foreach ($l in winget search --id $prefix --source winget --accept-source-agreements --disable-interactivity 2>$null) {
    foreach ($w in "$l" -split '\s+') { if ($w -match $re) { $Matches[1] } }
  }) | Select-Object -Unique
  $more = @($found | Where-Object { (Compare-Version $_ $top) -gt 0 })
  if ($more) { Write-Warn "$($x.stack) ($($a.cmd)): newer line(s) in winget: $($more -join ', ') (stacks.txt goes up to $top)"; $newer++ }
  else { Write-Host ('  [ok] {0,-8} up to {1}' -f $a.cmd, $top) -ForegroundColor Green }
}

if ($missing) {
  Write-Host "`n$($missing.Count) id(s) missing from winget: $($missing -join ', '). Fix packages/stacks.txt (dot edit stacks)." -ForegroundColor Red
  if ($Strict) { exit 1 }
}
elseif (-not $newer) { Write-Host "`nstacks.txt is up to date." -ForegroundColor Green }
