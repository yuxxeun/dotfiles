<#
  Apps via winget.
    packages.ps1 -Core               the base apps (packages/core.txt)
    packages.ps1 node bun go         install stacks from packages/stacks.txt and remember them
    packages.ps1 all                 every stack
    packages.ps1                     list stacks (installed ones ticked)
    packages.ps1 -Remembered         reinstall the stacks picked before (used by `dot update`)
    packages.ps1 -Ask                ask which stacks to install (first install)
#>
param([switch]$Core, [switch]$Remembered, [switch]$Ask, [Parameter(ValueFromRemainingArguments)][string[]]$Names)
$ErrorActionPreference = 'Stop'
$dot = Split-Path $PSScriptRoot
$chosenFile = "$dot\packages\stacks.local"
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }
function Update-Path {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}
function Test-App($cmd) {
  if ($cmd -eq 'clink') { return [bool](@("${env:ProgramFiles(x86)}\clink\clink.bat", "$env:ProgramFiles\clink\clink.bat") | Where-Object { Test-Path $_ }) }
  [bool](Get-Command $cmd -ErrorAction SilentlyContinue)
}
function Install-App($id, $cmd) {
  if ($cmd -and (Test-App $cmd)) { Say "$id (already)"; return }
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget not found. Install/update "App Installer" from the Microsoft Store, then run this again.'
  }
  Write-Host "  $id ..." -ForegroundColor DarkGray -NoNewline
  winget install --id $id -e --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
  # -1978335189 = already installed / no newer version
  if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) { Write-Host " failed (winget $LASTEXITCODE)" -ForegroundColor Yellow }
  else { Write-Host ' installed' -ForegroundColor DarkGray }
  Update-Path
}
function Read-Apps($lines) {
  foreach ($l in $lines) { $l = $l.Trim(); if ($l -and -not $l.StartsWith('#')) { $id, $cmd = $l -split '\s+', 2; [pscustomobject]@{ id = $id; cmd = $cmd } } }
}
# stacks.txt -> ordered name -> @{ desc; apps }
function Read-Stacks {
  $stacks = [ordered]@{}; $cur = $null
  foreach ($l in Get-Content "$dot\packages\stacks.txt") {
    if ($l -match '^\[(\w+)\]\s*(.*)$') { $cur = $Matches[1]; $stacks[$cur] = @{ desc = $Matches[2]; apps = @() } }
    elseif ($cur -and ($a = Read-Apps @($l))) { $stacks[$cur].apps += $a }
  }
  $stacks
}
function Get-Chosen { if (Test-Path $chosenFile) { @(Get-Content $chosenFile | Where-Object { $_ -and -not $_.StartsWith('#') }) } else { @() } }

Update-Path

if ($Core) {
  foreach ($a in Read-Apps (Get-Content "$dot\packages\core.txt")) { Install-App $a.id $a.cmd }
  return
}

$stacks = Read-Stacks
$chosen = Get-Chosen

if ($Ask) {
  if (Test-Path $chosenFile) { $Remembered = $true }   # asked before: keep that answer
  else {
    Write-Host "`n  Optional stacks (install later any time with: dot stack <name>)" -ForegroundColor Blue
    foreach ($n in $stacks.Keys) { Write-Host ('    {0,-8} {1}' -f $n, $stacks[$n].desc) -ForegroundColor DarkGray }
    $answer = Read-Host "`n  Which ones? e.g. 'node bun python', 'all', or Enter for none"
    $Names = @($answer -split '[\s,]+' | Where-Object { $_ })
    if (-not $Names) { Set-Content $chosenFile '# none picked (dot stack <name> to add)'; Say 'no stacks'; return }
  }
}
if ($Remembered) { $Names = $chosen; if (-not $Names) { return } }

if (-not $Names) {
  Write-Host "`nStacks  (dot stack <name...> to install, 'all' for every one)" -ForegroundColor Magenta
  foreach ($n in $stacks.Keys) {
    $ok = @($stacks[$n].apps | Where-Object { Test-App $_.cmd }).Count -eq $stacks[$n].apps.Count
    $mark = if ($ok) { '[x]' } else { '[ ]' }
    $color = if ($ok) { 'Green' } else { 'Gray' }
    Write-Host ('  {0} {1,-8} {2}' -f $mark, $n, $stacks[$n].desc) -ForegroundColor $color
  }
  return
}

if ($Names -contains 'all') { $Names = @($stacks.Keys) }
$bad = @($Names | Where-Object { -not $stacks.Contains($_) })
if ($bad) { Write-Host "  Unknown stack: $($bad -join ', '). Pick from: $($stacks.Keys -join ', ')" -ForegroundColor Red; exit 1 }
foreach ($n in $Names) {
  Write-Host "  [$n] $($stacks[$n].desc)" -ForegroundColor Blue
  foreach ($a in $stacks[$n].apps) { Install-App $a.id $a.cmd }
}
if (-not $Remembered) {
  $all = @($chosen + $Names | Select-Object -Unique)
  Set-Content $chosenFile (@('# stacks kept installed by `dot update` (remove a line to stop)') + $all)
}
if ($Names -contains 'rust' -and -not (Test-App 'cl')) {
  Write-Host '  ! Rust needs a C linker. Either install the Visual Studio C++ build tools, or use GCC:' -ForegroundColor Yellow
  Write-Host '      dot stack cpp; rustup default stable-x86_64-pc-windows-gnu' -ForegroundColor Yellow
}
Write-Host '  Open a new terminal to use the new commands.' -ForegroundColor DarkGray
