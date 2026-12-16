<#
  Update what dotfiles manages to the newest versions, then rebuild the shells' cached start-up scripts.
    upgrade.ps1                                base apps (core.txt) + your stacks     (dot upgrade)
    upgrade.ps1 -StacksOnly [-Only node,pnpm]  only stacks, or only these stacks / apps   (dot stack upgrade [node pnpm])
    -Latest   also let go of exact versions picked (bun@1.2.23 -> the newest); release lines stay (node 22 -> newest 22.x).
              `latest` among the names does the same: dot stack upgrade pnpm latest
    -Check    install nothing: write the stack updates waiting to %LOCALAPPDATA%\dotfiles\stack-updates.txt,
              which the greeting shows (the daily background check runs this)
    -Log      append everything to %LOCALAPPDATA%\dotfiles\stack-upgrade.log (background runs)
#>
param([switch]$StacksOnly, [string[]]$Only, [switch]$Latest, [switch]$Check, [switch]$Log)
$ErrorActionPreference = 'Continue'
$dot = Split-Path $PSScriptRoot
. "$PSScriptRoot\lib.ps1"
$updatesFile = "$env:LOCALAPPDATA\dotfiles\stack-updates.txt"
$binDir = "$env:LOCALAPPDATA\dotfiles\bin"
$pinFile = "$dot\packages\versions.local"
if ($Log) {
  New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\dotfiles" | Out-Null
  Start-Transcript -Path "$env:LOCALAPPDATA\dotfiles\stack-upgrade.log" -Append | Out-Null
}
function Read-Ids($lines) { foreach ($l in $lines) { $l = $l.Trim(); if ($l -and -not $l.StartsWith('#') -and -not $l.StartsWith('[')) { ($l -split '\s+')[0] } } }
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }
# A tool's command: Corepack's shim when it is set up, else whatever is on PATH
function Get-ToolExe([string]$Tool) {
  if (Test-Path "$binDir\$Tool.cmd") { "$binDir\$Tool.cmd" } else { Find-Cli $Tool }
}
function Write-Row($what) { Write-Host ('  {0,-36}' -f $what) -NoNewline -ForegroundColor DarkGray }

$manager = Get-StackManager $dot
$stacks = Read-Stacks "$dot\packages\stacks.txt"
$pins = Read-Pins $pinFile
$chosenFile = "$dot\packages\stacks.local"
$kept = if (Test-Path $chosenFile) { @(Get-Content $chosenFile | Where-Object { $_ -and -not $_.StartsWith('#') }) } else { @() }
# what to update: (stack, app) pairs. Names are stacks (node: node + pnpm) or apps (pnpm); 'latest' = -Latest
$targets = @(); $bad = @()
$asked = @($Only | Where-Object { $_ })
if ($asked -contains 'latest') { $Latest = $true; $asked = @($asked | Where-Object { $_ -ne 'latest' }) }
foreach ($x in @(if ($asked) { $asked } else { $kept })) {
  if ($stacks.Contains($x)) { foreach ($a in $stacks[$x].apps) { $targets += [pscustomobject]@{ stack = $x; app = $a } }; continue }
  $hit = @(foreach ($n in $stacks.Keys) { foreach ($a in $stacks[$n].apps) { if ($a.cmd -eq $x) { [pscustomobject]@{ stack = $n; app = $a } } } })
  if ($hit) { $targets += $hit; continue }
  if ($x -eq 'npm') { Write-Host '  npm comes with Node.js and updates with it: dot stack upgrade node' -ForegroundColor Yellow; continue }
  $bad += $x
}
if ($bad) {
  $apps = @(foreach ($n in $stacks.Keys) { $stacks[$n].apps.cmd }) | Select-Object -Unique
  Write-Host "  Unknown stack or app: $($bad -join ', '). Stacks: $($stacks.Keys -join ', '). Apps: $($apps -join ', ')" -ForegroundColor Red
  exit 1
}
if ($asked -and -not $targets) { exit 1 }
if ($StacksOnly -and -not $targets -and -not $Check) {
  Write-Host '  No stacks kept yet: dot stack picks them (installed ones count once picked), or name them: dot stack upgrade node pnpm' -ForegroundColor Yellow
  if ($Log) { Stop-Transcript | Out-Null }
  return
}
$names = @($targets | ForEach-Object stack | Select-Object -Unique)

# -Latest: forget the exact versions (an app keeps its release line)
if ($Latest -and -not $Check) {
  $freed = @()
  foreach ($t in $targets) {
    $a = $t.app; $r = Resolve-App $a $pins
    if (-not $r.version) { continue }
    if ($r.id -eq $a.alts[0].id) { $pins.Remove($r.id) } else { $pins[$r.id] = 'latest' }
    $freed += "$($a.cmd) $($r.version)"
  }
  if ($freed) { Save-Pins $pinFile $pins; Write-Host "  no longer kept at: $($freed -join ', ')" -ForegroundColor DarkGray }
}

# who updates what
$ids = @(if (-not $StacksOnly) { Read-Ids (Get-Content "$dot\packages\core.txt") })
$cmdOf = @{}      # winget id -> command, for the update note
$held = @()       # exact versions picked with `dot stack name@version`: left alone
$miseApps = @(); $corepack = @()
foreach ($t in $targets) {
  $a = $t.app; $n = $t.stack
  $r = Resolve-App $a $pins
  if ($a.kind -eq 'corepack') { $corepack += [pscustomobject]@{ tool = ($r.id -split '/', 2)[1]; version = $r.version; stack = $n } }
  elseif (Test-MiseApp $a $manager) { $miseApps += [pscustomobject]@{ app = $a; spec = (Get-MiseSpec $a $r); exact = [bool]$r.version } }
  elseif ($r.version) { $held += [pscustomobject]@{ id = $r.id; version = $r.version; stack = $n } }
  else { $ids += $r.id; $cmdOf[$r.id] = $a.cmd }
}
$ids = @($ids | Select-Object -Unique)
$hasMise = [bool](Get-Command mise -ErrorAction SilentlyContinue)

# --- -Check: what is waiting, for the greeting -------------------------------
if ($Check) {
  $found = @()
  $stackIds = @($ids | Where-Object { $cmdOf.ContainsKey($_) })
  if ($stackIds -and (Get-Command winget -ErrorAction SilentlyContinue)) {
    $out = @(winget upgrade --accept-source-agreements --disable-interactivity 2>$null)
    foreach ($id in $stackIds) {
      foreach ($l in $out) { if ("$l" -match "(?:^|\s)$([regex]::Escape($id))\s+(\S+)\s+(\d\S*)") { $found += "$($cmdOf[$id]) $($Matches[2])"; break } }
    }
  }
  $ranged = @($miseApps | Where-Object { -not $_.exact })
  if ($ranged -and $hasMise) {
    $j = @(mise outdated --json 2>$null) -join "`n"
    $o = if ($j.Trim()) { try { $j | ConvertFrom-Json } catch { $null } }
    foreach ($m in $ranged) {
      $e = if ($o) { $o.($m.app.mise) }
      if ($e -and $e.latest -and "$($e.latest)" -ne "$($e.current)") { $found += "$($m.app.mise) $($e.latest)" }
    }
  }
  foreach ($c in @($corepack | Where-Object { -not $_.version })) {
    $exe = Get-ToolExe $c.tool
    if (-not $exe) { continue }
    $env:COREPACK_ENABLE_DOWNLOAD_PROMPT = '0'
    Push-Location $env:TEMP   # no package.json here: the global default version
    $cur = "$(& $exe --version 2>$null)".Trim()
    Pop-Location
    $new = @(Get-AppVersions "npm:$($c.tool)")[0]
    if ($cur -match '^\d' -and $new -and (Compare-Version $new $cur) -gt 0) { $found += "$($c.tool) $new" }
  }
  New-Item -ItemType Directory -Force (Split-Path $updatesFile) | Out-Null
  if ($found) { Set-Content $updatesFile "$($found.Count) $($found -join ', ')"; Write-Host "  stack updates: $($found -join ', ')  (dot stack upgrade)" -ForegroundColor Yellow }
  else { Remove-Item $updatesFile -ErrorAction SilentlyContinue; Write-Host '  stacks are up to date' -ForegroundColor Green }
  if ($Log) { Stop-Transcript | Out-Null }
  return
}

# --- upgrade ------------------------------------------------------------------
$what = if (-not $StacksOnly) { 'apps' } elseif ($asked) { ($targets | ForEach-Object { $_.app.cmd }) -join ', ' } else { "stacks: $($names -join ', ')" }
Write-Host "`nUpgrading $what" -ForegroundColor Magenta
$n = 0
foreach ($id in $ids) {
  Write-Row $id
  winget upgrade --id $id -e --silent --accept-source-agreements --accept-package-agreements --disable-interactivity 2>&1 | Out-Null
  switch ($LASTEXITCODE) {
    0            { Write-Host 'upgraded' -ForegroundColor Green; $n++ }
    -1978335189  { Write-Host 'up to date' -ForegroundColor DarkGray }        # no newer version
    -1978335212  { Write-Host 'not installed' -ForegroundColor DarkGray }     # dot install / dot stack adds it
    default      { Write-Host "failed (winget $LASTEXITCODE)" -ForegroundColor Yellow }
  }
}
if ($miseApps -and $hasMise) {
  # the config first (an exact version let go by -Latest becomes its line again), then the newest in each range
  foreach ($m in $miseApps) { mise use -g $m.spec 2>&1 | Out-Null }
  $tools = @($miseApps | ForEach-Object { $_.app.mise })
  Write-Row "mise: $($tools -join ', ')"
  mise upgrade @tools 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { Write-Host 'newest in range' -ForegroundColor Green } else { Write-Host "failed (mise $LASTEXITCODE)" -ForegroundColor Yellow }
}
elseif ($miseApps) { Write-Row 'mise'; Write-Host 'not found (dot stack manager mise, then dot stack)' -ForegroundColor Yellow }
$cp = Find-Cli corepack
foreach ($c in $corepack) {
  if ($c.version) { $held += [pscustomobject]@{ id = "$($c.tool) (Corepack)"; version = $c.version; stack = $c.stack }; continue }
  if (-not (Test-Path "$binDir\$($c.tool).cmd")) {
    # not set up through Corepack: update the copy that is there (pnpm's own installer, npm -g, ...)
    $exe = Get-ToolExe $c.tool
    Write-Row $c.tool
    if (-not $exe) { Write-Host 'not installed (dot stack node)' -ForegroundColor DarkGray; continue }
    $before = "$(& $exe --version 2>$null)".Trim()
    & $exe self-update 2>&1 | Out-Null
    $after = "$(& $exe --version 2>$null)".Trim()
    if ($LASTEXITCODE -ne 0) { Write-Host "failed ($($c.tool) self-update; $exe)" -ForegroundColor Yellow }
    elseif ($after -ne $before) { Write-Host "$before -> $after" -ForegroundColor Green }
    else { Write-Host "up to date ($after)" -ForegroundColor DarkGray }
    Say "  $($c.tool) is not from Corepack ($exe); dot stack node sets that up (a version per project)"
    continue
  }
  Write-Row "$($c.tool) (Corepack)"
  if (-not $cp) { Write-Host 'corepack not found (dot stack node)' -ForegroundColor Yellow; continue }
  $env:COREPACK_ENABLE_DOWNLOAD_PROMPT = '0'
  & $cp install -g "$($c.tool)@latest" 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { Write-Host 'latest' -ForegroundColor Green } else { Write-Host "failed (corepack $LASTEXITCODE)" -ForegroundColor Yellow }
}
foreach ($h in $held) { Write-Row $h.id; Write-Host "kept at $($h.version) (dot stack upgrade -Latest lets go)" -ForegroundColor DarkGray }
# starship / zoxide / fzf init scripts are cached per tool version
Remove-Item "$env:LOCALAPPDATA\dotfiles\cache" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $updatesFile -ErrorAction SilentlyContinue   # done; the next daily check looks again
$done = if ($ids) { "$n upgraded with winget. " } else { '' }
Write-Host "`n  ${done}Open a new terminal to use the new versions." -ForegroundColor Green
if ($Log) { Stop-Transcript | Out-Null }
