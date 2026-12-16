<#
  Apps via winget.
    packages.ps1 -Core               the base apps (packages/core.txt)
    packages.ps1                     menu: tick stacks, then pick release lines / versions
                                     (without a console: the list, like `list`)
    packages.ps1 node bun go         install stacks from packages/stacks.txt and remember them
    packages.ps1 node@22 python@3.12 ... on a release line (see stacks.txt)
    packages.ps1 bun@1.2 pnpm@9      ... at a version: the newest match, kept there by `dot upgrade`
    packages.ps1 node@latest         back to the default line and the newest version
    packages.ps1 all                 every stack
    packages.ps1 list                list stacks (installed ones ticked) and the versions picked
    packages.ps1 -Remembered         reinstall the stacks picked before (used by `dot update`)
    packages.ps1 -Ask                ask which stacks to install (first install)
    -DryRun                          show what would be installed, change nothing
#>
param([switch]$Core, [switch]$Remembered, [switch]$Ask, [switch]$DryRun, [Parameter(ValueFromRemainingArguments)][string[]]$Names)
$ErrorActionPreference = 'Stop'
$dot = Split-Path $PSScriptRoot
$chosenFile = "$dot\packages\stacks.local"
$pinFile = "$dot\packages\versions.local"
. "$PSScriptRoot\lib.ps1"
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }
function Update-Path {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}
function Test-App($cmd) {
  if ($cmd -eq 'clink') { return [bool](Find-Clink) }
  [bool](Get-Command $cmd -ErrorAction SilentlyContinue)
}
function Assert-Winget {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget not found. Install/update "App Installer" from the Microsoft Store, then run this again.'
  }
}
function Remove-App($id, $why) {
  Write-Host "  removing $id ($why) ..." -ForegroundColor DarkGray -NoNewline
  winget uninstall --id $id -e --silent --accept-source-agreements --disable-interactivity | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host " failed (winget $LASTEXITCODE)" -ForegroundColor Yellow } else { Write-Host ' done' -ForegroundColor DarkGray }
}

# Install one app. -Version: that exact version, else the newest.
# -ById: look the winget id up instead of trusting the command on PATH (a line or version was picked,
# and another line may provide the same command). -Others: the other lines of an exclusive app.
function Install-App {
  param([string]$Id, [string]$Cmd, [string]$Version, [switch]$ById, [string[]]$Others = @())
  $what = if ($Version) { "$Id $Version" } else { $Id }
  if (-not $ById -and -not $Version -and $Cmd -and (Test-App $Cmd)) { Say "$Id (already)"; return }
  if ($DryRun -and -not (Get-Command winget -ErrorAction SilentlyContinue)) { Say "$what (would install)"; return }
  Assert-Winget
  $have = Get-InstalledVersion $Id
  if ($have -and (-not $Version -or $have -eq $Version)) { Say "$Id $have (already)"; return }
  if ($DryRun) { Say "$what (would $(if ($have) { "replace $have" } else { 'install' }))"; return }
  foreach ($o in $Others) { if (Get-InstalledVersion $o) { Remove-App $o "switching to $Id" } }
  $verb = 'install'
  if ($have) {
    # winget won't put an older version over a newer one: remove it first
    if ((Compare-Version $Version $have) -lt 0) { Remove-App $Id "going back from $have" } else { $verb = 'upgrade' }
  }
  $at = if ($Version) { @('--version', $Version) } else { @() }
  Write-Host "  $what ..." -ForegroundColor DarkGray -NoNewline
  winget $verb --id $Id -e @at --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
  # -1978335189 = already installed / no newer version
  if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) { Write-Host " failed (winget $LASTEXITCODE)" -ForegroundColor Yellow }
  else { Write-Host ' installed' -ForegroundColor DarkGray }
  Update-Path
}
function Read-Apps($lines) {
  foreach ($l in $lines) { $l = $l.Trim(); if ($l -and -not $l.StartsWith('#')) { $id, $cmd = $l -split '\s+', 2; [pscustomobject]@{ id = $id; cmd = $cmd } } }
}
function Get-Chosen { if (Test-Path $chosenFile) { @(Get-Content $chosenFile | Where-Object { $_ -and -not $_.StartsWith('#') }) } else { @() } }

Update-Path

if ($Core) {
  foreach ($a in Read-Apps (Get-Content "$dot\packages\core.txt")) { Install-App $a.id $a.cmd }
  return
}

$stacks = Read-Stacks "$dot\packages\stacks.txt"
$chosen = Get-Chosen
$pins = Read-Pins $pinFile
$touched = @{}   # apps whose line / version changed in this run (default line id -> 1)

# --- choices -------------------------------------------------

# Remember a line + version for an app ('latest' = the newest); the default line + newest is not written down
function Set-Pin($App, [string]$Id, [string]$Version) {
  foreach ($a in $App.alts) { $pins.Remove($a.id) }
  if ($Id -ne $App.alts[0].id -or $Version -ne 'latest') { $pins[$Id] = $Version }
  $touched[$App.alts[0].id] = 1
}
# "22, newest" / "1.2.21" / "newest"
function Get-ChoiceText($App) {
  $r = Resolve-App $App $pins
  $v = if ($r.version) { $r.version } else { 'newest' }
  if ($App.alts.Count -gt 1) { "$($r.label), $v" } else { $v }
}
function Test-Stack($n) { -not @($stacks[$n].apps | Where-Object { -not (Test-App $_.cmd) }) }
# what was picked for a stack's apps, for notes: "node 22, newest"
function Get-PinNote($n) {
  @($stacks[$n].apps | Where-Object { (Resolve-App $_ $pins).chosen } | ForEach-Object { "$($_.cmd) $(Get-ChoiceText $_)" }) -join '; '
}

# "22" / "lts" / "3.12" -> a line of the app; else a version on its current line ("1.2" -> newest 1.2.x)
function Set-Spec($App, [string]$Spec, [string]$Name) {
  if ($Spec -eq 'latest') { Set-Pin $App $App.alts[0].id 'latest'; return }
  $line = $App.alts | Where-Object { $_.label -eq $Spec -or ".$($_.id)." -like "*.$Spec.*" } | Select-Object -First 1
  if ($line -and $App.alts.Count -gt 1) { Set-Pin $App $line.id 'latest'; return }
  $r = Resolve-App $App $pins
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw "winget is needed to look up $Name versions." }
  $vers = @(Get-AppVersions $r.id)
  $v = if ($vers) { Find-Version $vers $Spec }
  if (-not $v) {
    $lines = if ($App.alts.Count -gt 1) { " Lines: $(($App.alts | ForEach-Object label) -join ', ')." } else { '' }
    Write-Host "  No version $Spec for $($App.cmd) ($($r.id)).$lines$(if ($vers) { " Newest: $($vers[0])." })" -ForegroundColor Red
    exit 1
  }
  Set-Pin $App $r.id $v
}

# Menu: which stacks. $null on Esc
function Select-Stacks([switch]$First) {
  $names = @($stacks.Keys)
  $items = @($names | ForEach-Object { '{0,-8} {1}' -f $_, $stacks[$_].desc })
  $notes = @($names | ForEach-Object { (@($(if (Test-Stack $_) { 'installed' }), (Get-PinNote $_)) | Where-Object { $_ }) -join ' - ' })
  $checked = if ($First) { @() } else { @(for ($i = 0; $i -lt $names.Count; $i++) { if ($chosen -contains $names[$i]) { $i } }) }
  $title = if ($First) { 'Optional stacks (more later: dot stack)' } else { 'Stacks to keep installed' }
  $k = Show-Menu $title $items $notes -Multi -Checked $checked
  if ($null -eq $k) { return $null }
  , [string[]]@($k | ForEach-Object { $names[$_] })
}

# Menu: one app's release line, then its version
function Select-AppVersion($App) {
  $r = Resolve-App $App $pins
  $line = $App.alts[0]
  if ($App.alts.Count -gt 1) {
    $items = @($App.alts | ForEach-Object { $_.label })
    $notes = @(for ($i = 0; $i -lt $App.alts.Count; $i++) {
      (@($(if ($i -eq 0) { 'default' }), $(if ($App.alts[$i].id -eq $r.id -and $r.chosen) { 'your pick' }), $App.alts[$i].id) | Where-Object { $_ }) -join ' - '
    })
    $start = [Math]::Max(0, [array]::IndexOf(@($App.alts | ForEach-Object id), $r.id))
    $k = Show-Menu "$($App.cmd): release line" $items $notes -Start $start
    if ($null -eq $k) { return }
    $line = $App.alts[$k]
  }
  Say "looking up $($line.id) versions ..."
  $vers = @(Get-AppVersions $line.id)
  if (-not $vers) { Say "no version list from winget; $($App.cmd) follows the newest"; Set-Pin $App $line.id 'latest'; return }
  $have = Get-InstalledVersion $line.id
  $groups = @(Get-VersionGroups $vers)
  $items = @("newest  ($($vers[0]))") + @($groups | ForEach-Object { $_.version }) + @('other version ...')
  $notes = @('follows updates (dot upgrade)') +
           @($groups | ForEach-Object { "newest $($_.line).x, stays on it$(if ($_.version -eq $have) { ' - installed' })" }) +
           @('type it: 1.2 picks the newest 1.2.x')
  if ($have -and $groups.version -notcontains $have) { $notes[0] += " - installed: $have" }
  $start = 0
  if ($r.id -eq $line.id -and $r.version) { $i = [array]::IndexOf(@($groups | ForEach-Object version), $r.version); if ($i -ge 0) { $start = $i + 1 } }
  $label = if ($App.alts.Count -gt 1) { " $($line.label)" } else { '' }
  $k = Show-Menu "$($App.cmd)$label version" $items $notes -Start $start
  if ($null -eq $k) { return }
  $version = 'latest'
  if ($k -eq $items.Count - 1) {
    while ($true) {
      $t = (Read-Host '  Version (Enter = newest)').Trim()
      if (-not $t) { break }
      $m = Find-Version $vers $t
      if ($m) { $version = $m; break }
      Write-Host "  No $t. Newest: $($vers[0]), oldest: $($vers[-1])" -ForegroundColor Yellow
    }
  }
  elseif ($k -gt 0) { $version = $groups[$k - 1].version }
  Set-Pin $App $line.id $version
}

# Menu: newest everywhere, keep the picks, or pick for some apps
function Select-Versions([string[]]$StackNames) {
  $apps = @(foreach ($n in $StackNames) { $stacks[$n].apps })
  $mine = @($apps | Where-Object { (Resolve-App $_ $pins).chosen })
  $opts = @(); $notes = @()
  if ($mine) { $opts += 'keep my picks'; $notes += (@($mine | ForEach-Object { "$($_.cmd) $(Get-ChoiceText $_)" }) -join '; ') }
  $opts += 'default line, newest version'; $notes += $(if ($mine) { 'forgets the picks' } else { 'recommended' })
  $opts += 'pick a line / version ...'; $notes += 'e.g. Node 22, Python 3.12, Bun 1.2'
  $k = Show-Menu 'Versions' $opts $notes
  if ($null -eq $k -or $opts[$k] -eq 'keep my picks') { return }
  if ($opts[$k] -like 'default*') { foreach ($a in $mine) { Set-Pin $a $a.alts[0].id 'latest' }; return }
  $items = @($apps | ForEach-Object { '{0,-10} {1}' -f $_.cmd, (Get-ChoiceText $_) })
  $notes = @($apps | ForEach-Object { if ($_.alts.Count -gt 1) { "lines: $(($_.alts | ForEach-Object label) -join ', ')" } else { $_.alts[0].id } })
  $which = Show-Menu 'Pick versions for' $items $notes -Multi
  if ($null -ne $which) { foreach ($i in $which) { Select-AppVersion $apps[$i] } }
}

# --- what to install -----------------------------------------

$menu = $false   # the stack list came from the menu: it replaces the remembered one
if ($Ask) {
  if (Test-Path $chosenFile) { $Remembered = $true }   # asked before: keep that answer
  else {
    $Names = Select-Stacks -First
    if (-not $Names) { if (-not $DryRun) { Set-Content $chosenFile '# none picked (dot stack <name> to add)' }; Say 'no stacks'; return }
    Select-Versions $Names
    $menu = $true
  }
}
elseif (-not $Remembered -and -not $Names -and (Test-Console)) {
  $Names = Select-Stacks
  if ($null -eq $Names) { Say 'nothing changed'; return }
  if ($Names) { Select-Versions $Names }
  $menu = $true
}
if ($Remembered) { $Names = $chosen; if (-not $Names) { return } }

if (-not $Names -and -not $menu -or $Names -contains 'list') {
  Write-Host "`nStacks  (dot stack: menu, dot stack <name[@version]...>: install, 'all' for every one)" -ForegroundColor Magenta
  foreach ($n in $stacks.Keys) {
    $ok = Test-Stack $n
    $mark = if ($ok) { '[x]' } else { '[ ]' }
    $color = if ($ok) { 'Green' } else { 'Gray' }
    Write-Host ('  {0} {1,-8} {2}' -f $mark, $n, $stacks[$n].desc) -ForegroundColor $color -NoNewline
    $p = Get-PinNote $n; if ($p) { Write-Host "   $p" -ForegroundColor DarkGray } else { Write-Host '' }
  }
  return
}

# names: a stack, 'all', or an app's command (pnpm -> the node stack), each with an optional @line/@version
$list = @(); $bad = @()
foreach ($x in $Names) {
  $nm, $spec = $x -split '@', 2
  if ($nm -eq 'all') { $list += @($stacks.Keys); continue }
  $app = $null
  if ($stacks.Contains($nm)) { $list += $nm; $app = $stacks[$nm].apps[0] }
  else {
    foreach ($s in $stacks.Keys) { foreach ($a in $stacks[$s].apps) { if (-not $app -and $a.cmd -eq $nm) { $list += $s; $app = $a } } }
    if (-not $app) { $bad += $x; continue }
  }
  if ($spec) { Set-Spec $app $spec $x }
}
if ($bad) { Write-Host "  Unknown stack: $($bad -join ', '). Pick from: $($stacks.Keys -join ', ')" -ForegroundColor Red; exit 1 }
$list = @($list | Select-Object -Unique)

# --- install -------------------------------------------------

foreach ($n in $list) {
  Write-Host "  [$n] $($stacks[$n].desc)" -ForegroundColor Blue
  foreach ($a in $stacks[$n].apps) {
    $r = Resolve-App $a $pins
    $others = if ($a.exclusive) { @($a.alts | Where-Object { $_.id -ne $r.id } | ForEach-Object id) } else { @() }
    # a version, or a line other than what may already be on PATH: look the id up, don't trust the command
    $byId = $r.version -or ($a.alts.Count -gt 1 -and ($r.chosen -or $touched.ContainsKey($a.alts[0].id)))
    Install-App -Id $r.id -Cmd $a.cmd -Version $r.version -ById:$byId -Others $others
  }
}

if ($DryRun) { Say '(dry run: nothing installed or saved)'; return }
if ($touched.Count) { Save-Pins $pinFile $pins }
if (-not $Remembered) {
  $all = if ($menu) { $list } else { @($chosen + $list | Select-Object -Unique) }
  $dropped = @($chosen | Where-Object { $all -notcontains $_ })
  if ($dropped) { Say "no longer kept up to date: $($dropped -join ', ') (still installed; remove with winget uninstall)" }
  Set-Content $chosenFile (@('# stacks kept installed by `dot update` (remove a line to stop)') + $all)
}
if ($list -contains 'rust' -and -not (Test-App 'cl')) {
  Write-Host '  ! Rust needs a C linker. Either install the Visual Studio C++ build tools, or use GCC:' -ForegroundColor Yellow
  Write-Host '      dot stack cpp; rustup default stable-x86_64-pc-windows-gnu' -ForegroundColor Yellow
}
if ($list) { Write-Host '  Open a new terminal to use the new commands.' -ForegroundColor DarkGray }
