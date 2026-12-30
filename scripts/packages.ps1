<#
  Apps via winget, mise and Corepack.
    packages.ps1 -Core               the base apps (packages/core.txt)
    packages.ps1                     menu: tick stacks, then pick release lines / versions
                                     (without a console: the list, like `list`)
    packages.ps1 node bun go         install stacks from packages/stacks.txt and remember them
    packages.ps1 node@22 python@3.12 ... on a release line (see stacks.txt)
    packages.ps1 bun@1.2 pnpm@9      ... at a version: the newest match, kept there by `dot upgrade`
    packages.ps1 elixir postgresql@16 any other app: found in winget by name (or full id) and kept like a stack;
                                     no version = the newest stable one (packages/custom.local)
    packages.ps1 node@latest         back to the default line and the newest version
    packages.ps1 all                 every stack
    packages.ps1 list                list stacks (installed ones ticked) and the versions picked
    packages.ps1 rm node bun [-Yes]  uninstall stacks and stop keeping them
    packages.ps1 upgrade [node pnpm] update your stacks (or these stacks / apps) now, to the newest of
                                     each line; -Latest (or the word latest) also lets go of exact versions
    packages.ps1 auto [check|install|off]  daily background check: the greeting says what is waiting
                                     (check, the default), installs it too (install), or nothing (off)
    packages.ps1 manager mise        node, python, bun, ... from mise: a version per project
    packages.ps1 manager winget      ... from winget: one version for the machine (the default)
    packages.ps1 -Remembered         reinstall the stacks picked before (used by `dot update`)
    packages.ps1 -Ask                ask which stacks to install (first install)
    -DryRun                          show what would be done, change nothing
#>
param([switch]$Core, [switch]$Remembered, [switch]$Ask, [switch]$DryRun, [switch]$Yes, [switch]$Latest,
      [Parameter(ValueFromRemainingArguments)][string[]]$Names)
$ErrorActionPreference = 'Stop'
$dot = Split-Path $PSScriptRoot
$chosenFile = "$dot\packages\stacks.local"
$pinFile = "$dot\packages\versions.local"
$managerFile = "$dot\packages\manager.local"
$binDir = "$env:LOCALAPPDATA\dotfiles\bin"          # Corepack's pnpm shims
$shimDir = "$env:LOCALAPPDATA\mise\shims"           # mise's node, python, ...
. "$PSScriptRoot\lib.ps1"
# PATH as a new terminal gets it: mise shims and dotfiles\bin first (the shells put them there too)
function Update-Path {
  $pre = @($shimDir, $binDir | Where-Object { Test-Path $_ })
  $env:Path = (@($pre) + [Environment]::GetEnvironmentVariable('Path', 'Machine') + [Environment]::GetEnvironmentVariable('Path', 'User')) -join ';'
}
# Add a folder to the user PATH (for apps started outside a terminal) and to this process
function Add-UserPath([string]$Dir) {
  New-Item -ItemType Directory -Force $Dir | Out-Null
  $p = [Environment]::GetEnvironmentVariable('Path', 'User')
  if (@($p -split ';') -notcontains $Dir) { [Environment]::SetEnvironmentVariable('Path', (@($Dir) + @($p -split ';' | Where-Object { $_ })) -join ';', 'User') }
  Update-Path
}
function Test-App($cmd) {
  if ($cmd -eq 'clink') { return [bool](Find-Clink) }
  [bool](Get-Command $cmd -ErrorAction SilentlyContinue)
}
# npm / corepack as found first on PATH (mise's shim before a system Node), but never the .ps1:
# Windows PowerShell's execution policy may block it
function Get-Cli([string]$Name) { Find-Cli $Name }
function Assert-Winget {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget not found. Install/update "App Installer" from the Microsoft Store, then run this again.'
  }
}
function Write-Result([string]$Tool, [int]$Code, [string]$Done = 'installed') {
  if ($Code -ne 0) { Write-Host " failed ($Tool $Code)" -ForegroundColor Yellow } else { Write-Host " $Done" -ForegroundColor DarkGray }
}
# Uninstall with winget; is it gone? Tried twice: a program in use, or one a virus scanner holds, fails at first
function Remove-App($id, $why) {
  Write-Host "  removing $id ($why) ..." -ForegroundColor DarkGray -NoNewline
  foreach ($try in 1, 2) {
    winget uninstall --id $id -e --silent --accept-source-agreements --disable-interactivity | Out-Null
    $code = $LASTEXITCODE
    if ($code -eq -1978335212) {   # "not installed": true, or an older winget (1.11) that misses it by id
      $folder = Get-Item "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\${id}_*" -ErrorAction SilentlyContinue | Select-Object -First 1
      if ($folder) {   # a portable app that is still there: its folder's name is its product code
        winget uninstall --product-code $folder.Name --silent --accept-source-agreements --disable-interactivity | Out-Null
        $code = $LASTEXITCODE
      }
      elseif (-not (Get-WingetInstalled @($id)).ContainsKey($id)) { $code = 0 }
    }
    if ($code -eq 0) { break }
    if ($try -eq 1) { Start-Sleep -Seconds 3 }
  }
  Write-Result winget $code 'done'
  $code -eq 0
}

# Install one app with winget. -Version: that exact version, else the newest.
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
  foreach ($o in $Others) { if (Get-InstalledVersion $o) { $null = Remove-App $o "switching to $Id" } }
  $verb = 'install'
  if ($have) {
    # winget won't put an older version over a newer one: remove it first
    if ((Compare-Version $Version $have) -lt 0) { $null = Remove-App $Id "going back from $have" } else { $verb = 'upgrade' }
  }
  $at = if ($Version) { @('--version', $Version) } else { @() }
  Write-Host "  $what ..." -ForegroundColor DarkGray -NoNewline
  winget $verb --id $Id -e @at --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
  # -1978335189 = already installed / no newer version
  $code = if ($LASTEXITCODE -eq -1978335189) { 0 } else { $LASTEXITCODE }
  Write-Result winget $code
  Update-Path
}
function Read-Apps($lines) {
  foreach ($l in $lines) { $l = $l.Trim(); if ($l -and -not $l.StartsWith('#')) { $id, $cmd = $l -split '\s+', 2; [pscustomobject]@{ id = $id; cmd = $cmd } } }
}
function Get-Chosen { if (Test-Path $chosenFile) { @(Get-Content $chosenFile | Where-Object { $_ -and -not $_.StartsWith('#') }) } else { @() } }
function Save-Chosen([string[]]$List) {
  Set-Content $chosenFile (@('# stacks kept installed by `dot update` (remove a line to stop)') + @($List))
}

Update-Path

if ($Core) {
  foreach ($a in Read-Apps (Get-Content "$dot\packages\core.txt")) { Install-App $a.id $a.cmd }
  return
}

$stacks = Read-AllStacks $dot
$chosen = @(Get-Chosen)   # @(): one stack would otherwise be a string, and + would join text
$pins = Read-Pins $pinFile
$manager = Get-StackManager $dot
$touched = @{}   # apps whose line / version changed in this run (default line id -> 1)
$script:wingetHave = $null

# winget ids of every stack -> installed version, from one `winget list` (asked once per run)
function Get-WingetHave {
  if ($null -eq $script:wingetHave) {
    $ids = @(foreach ($n in $stacks.Keys) { foreach ($a in $stacks[$n].apps) { if ($a.kind -eq 'winget') { $a.alts.id } } })
    $script:wingetHave = Get-WingetInstalled $ids
  }
  $script:wingetHave
}

# --- mise and Corepack ----------------------------------------

$script:miseReady = $false
function Initialize-Mise {
  if ($script:miseReady) { return }
  if (-not (Get-Command mise -ErrorAction SilentlyContinue)) { Install-App jdx.mise mise; Update-Path }
  if (-not (Get-Command mise -ErrorAction SilentlyContinue)) { throw 'mise did not install. Try: winget install jdx.mise' }
  Add-UserPath $shimDir
  # read .nvmrc / .node-version / .python-version too, not only mise.toml
  $ErrorActionPreference = 'Continue'
  $cur = "$(mise settings get idiomatic_version_file_enable_tools 2>$null)"
  foreach ($t in 'node', 'python') { if ($cur -notmatch "\b$t\b") { mise settings add idiomatic_version_file_enable_tools $t 2>$null | Out-Null } }
  $script:miseReady = $true
}

function Install-MiseApp($App, $Resolved) {
  $spec = Get-MiseSpec $App $Resolved
  if ($DryRun) { Say "mise use -g $spec (would run)"; return }
  Initialize-Mise
  $ErrorActionPreference = 'Continue'
  Write-Host "  mise $spec ..." -ForegroundColor DarkGray -NoNewline
  mise use -g $spec 2>&1 | Out-Null
  Write-Result mise $LASTEXITCODE
  Update-Path
  $left = @($App.alts | Where-Object { (Get-WingetHave).ContainsKey($_.id) })
  foreach ($l in $left) {
    Say "winget's $($l.id) $((Get-WingetHave)[$l.id]) is still installed; new terminals use mise's $($App.cmd). Remove it: winget uninstall --id $($l.id)"
  }
}

function Install-CorepackApp($App, $Resolved, [switch]$Force) {
  $tool = ($App.alts[0].id -split '/', 2)[1]
  $ver = if ($Resolved.version) { $Resolved.version } else { 'latest' }
  if (-not $Force -and -not $Resolved.version -and (Test-Path "$binDir\$tool.cmd")) { Say "$tool via Corepack (already)"; return }
  if ($DryRun) { Say "$tool@$ver via Corepack (would set up)"; return }
  $ErrorActionPreference = 'Continue'
  $npm = Get-Cli npm
  if (-not $npm) { Write-Host "  ! $tool needs Node.js first (dot stack node)" -ForegroundColor Yellow; return }
  $env:COREPACK_ENABLE_DOWNLOAD_PROMPT = '0'
  [Environment]::SetEnvironmentVariable('COREPACK_ENABLE_DOWNLOAD_PROMPT', '0', 'User')
  if (-not (Get-Cli corepack)) {
    # Node 25+ no longer ships Corepack
    Write-Host '  corepack (npm) ...' -ForegroundColor DarkGray -NoNewline
    & $npm install -g corepack 2>&1 | Out-Null
    Write-Result npm $LASTEXITCODE
    if (Get-Command mise -ErrorAction SilentlyContinue) { mise reshim 2>&1 | Out-Null }
    Update-Path
  }
  $cp = Get-Cli corepack
  if (-not $cp) { Write-Host '  ! corepack not found after npm install -g corepack' -ForegroundColor Yellow; return }
  Add-UserPath $binDir
  Write-Host "  $tool@$ver via Corepack ..." -ForegroundColor DarkGray -NoNewline
  & $cp enable $tool --install-directory $binDir 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { & $cp install -g "$tool@$ver" 2>&1 | Out-Null }
  Write-Result corepack $LASTEXITCODE
  $c = Get-Command $tool -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($c -and -not $c.Source.StartsWith($binDir, 'OrdinalIgnoreCase')) {
    Say "another $tool comes first on PATH ($($c.Source)); remove it so projects get their own version"
  }
}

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
function Test-Stack($n) {
  -not @($stacks[$n].apps | Where-Object {
    if ($_.noCmd) { $have = Get-WingetHave; -not @($_.alts | Where-Object { $have.ContainsKey($_.id) }) } else { -not (Test-App $_.cmd) }
  })
}
# what was picked for a stack's apps, for notes: "node 22, newest"
function Get-PinNote($n) {
  @($stacks[$n].apps | Where-Object { (Resolve-App $_ $pins).chosen } | ForEach-Object { "$($_.cmd) $(Get-ChoiceText $_)" }) -join '; '
}

# Where an app's versions come from, for one of its lines
function Get-VersionSource($App, $Line) {
  if ($App.kind -eq 'corepack') { "npm:$(($App.alts[0].id -split '/', 2)[1])" }
  elseif (Test-MiseApp $App $manager) { "mise:$($App.mise)" }
  else { "winget:$($Line.id)" }
}
function Get-LineVersion($App, $Line) {
  $v = @(Get-AppVersions (Get-VersionSource $App $Line))
  if (Test-MiseApp $App $manager) { $v = Select-LineVersion $App "$($Line.label)" $v }
  @($v)
}

# "22" / "lts" / "3.12" -> a line of the app; else a version ("1.2" -> newest 1.2.x), looked up on the
# current line, then on the line the version belongs to (node@22.11 -> the 22 line)
function Set-Spec($App, [string]$Spec, [string]$Name) {
  if ($Spec -eq 'latest') { Set-Pin $App $App.alts[0].id 'latest'; return }
  $line = $App.alts | Where-Object { $_.label -eq $Spec -or ".$($_.id)." -like "*.$Spec.*" } | Select-Object -First 1
  if ($line -and $App.alts.Count -gt 1) { Set-Pin $App $line.id 'latest'; return }
  $r = Resolve-App $App $pins
  $lines = @($App.alts | Where-Object { $_.id -eq $r.id }) + @($App.alts | Where-Object { $_.id -ne $r.id -and $_.label -and $Spec.StartsWith("$($_.label).") })
  $first = $null
  foreach ($l in $lines) {
    $vers = @(Get-LineVersion $App $l)
    if (-not $first -and $vers) { $first = $vers[0] }
    $v = if ($vers) { Find-Version $vers $Spec }
    if ($v) { Set-Pin $App $l.id $v; return }
  }
  $names = if ($App.alts.Count -gt 1) { " Lines: $(($App.alts | ForEach-Object label) -join ', ')." } else { '' }
  $why = if ($first) { " Newest: $first." } else { " (no version list: is $((Get-VersionSource $App $lines[0]) -replace ':.*') installed?)" }
  Write-Host "  No version $Spec for $($App.cmd).$names$why" -ForegroundColor Red
  exit 1
}

# An app that is in no stack: look the name up in winget and add it to $stacks. One clear match is taken,
# otherwise you choose. Returns its name in $stacks, or $null (not found / not chosen)
function Add-CustomStack([string]$Name) {
  if ($Name -notmatch '^\w[\w.+#-]*$' -or -not (Get-Command winget -ErrorAction SilentlyContinue)) { return $null }
  if ($Name -in 'npm', 'npx') { Write-Host '  npm comes with Node.js: dot stack node' -ForegroundColor Yellow; return $null }
  $ErrorActionPreference = 'Continue'   # winget on stderr is not fatal here
  Say "looking for $Name in winget ..."
  $find = { ConvertFrom-WingetSearch @(winget search @args --source winget --accept-source-agreements --disable-interactivity 2>$null) }
  $found = @(Group-WingetApp $Name @(& $find $Name) | Select-Object -First 30)
  if (-not $found) { return $null }
  $app = $found[0]
  if (-not $app.sure) {
    if ($app.score -lt 30) { Write-Host "  winget has no app called $Name, only related ones" -ForegroundColor Yellow }
    if (-not (Test-Console)) {
      Write-Host "  Not sure which app '$Name' is. Use the id: dot stack <id>" -ForegroundColor Yellow
      foreach ($f in $found | Select-Object -First 8) { Say ('{0,-40} {1}' -f $f.rows[0].id, $f.name) }
      return $null
    }
    $k = Show-Menu "Which $Name?" @($found | ForEach-Object name) @($found | ForEach-Object { "$($_.rows[0].id)  $($_.rows[0].version)" }) -Filter
    if ($null -eq $k) { return $null }
    $app = $found[$k]
  }
  $ids = @($app.rows | ForEach-Object id)
  # postgresql -> [postgresql]; a full id -> its last word, unless a stack has that name
  $key = $Name.ToLower()
  if ($key.Contains('.')) { $short = @($key -split '\.' | Where-Object { $_ -notmatch '^\d+$' })[-1]; if (-not $stacks.Contains($short)) { $key = $short } }
  # its command, if winget says that this name is one
  $cmd = if ($app.cmd -or @(& $find --command $key -e | Where-Object { $ids -contains $_.id })) { $key } else { '-' }
  $desc = ($app.name -replace '[^\x20-\x7E]', '').Trim()
  $new = ConvertFrom-StackText "[$key] $desc", "$($ids -join '|')  $cmd"
  $new[$key].custom = $true
  $stacks[$key] = $new[$key]
  $script:wingetHave = $null   # asked before this app was known
  Write-Host "  $Name -> $($app.name)  ($($app.key))" -ForegroundColor Green
  $key
}

# Words -> stack names: a stack, 'all', an app's command (pnpm -> the node stack), or any app winget knows;
# each with an optional @line/@version, which is remembered. Unknown ones end the script.
function Resolve-Names([string[]]$Words) {
  $list = @(); $bad = @()
  foreach ($x in $Words) {
    $nm, $spec = $x -split '@', 2
    if ($nm -eq 'all') { $list += @($stacks.Keys); continue }
    $app = $null
    if ($stacks.Contains($nm)) { $list += $nm; $app = $stacks[$nm].apps[0] }
    else {
      foreach ($s in $stacks.Keys) {
        foreach ($a in $stacks[$s].apps) {
          $id = @($a.alts.id | Where-Object { $_ -eq $nm })[0]   # a full id picks that release line
          if ($app -or -not ($id -or $a.cmd -eq $nm)) { continue }
          $list += $s; $app = $a
          if ($id) { Set-Pin $a $id 'latest' }
        }
      }
      if (-not $app) {
        $key = Add-CustomStack $nm
        if (-not $key) { $bad += $x; continue }
        $list += $key; $app = $stacks[$key].apps[0]
      }
    }
    if ($spec) { Set-Spec $app $spec $x }
  }
  if ($bad) { Write-Host "  Unknown stack or app: $($bad -join ', '). Stacks: $($stacks.Keys -join ', '). Others: a name or id from winget search" -ForegroundColor Red; exit 1 }
  , [string[]]@($list | Select-Object -Unique)
}

# Menu: which stacks. $null on Esc
function Select-Stacks([switch]$First) {
  $names = @($stacks.Keys)
  $items = @($names | ForEach-Object { '{0,-8} {1}' -f $_, $stacks[$_].desc })
  $notes = @($names | ForEach-Object { (@($(if (Test-Stack $_) { 'installed' }), (Get-PinNote $_)) | Where-Object { $_ }) -join ' - ' })
  $checked = if ($First) { @() } else { @(for ($i = 0; $i -lt $names.Count; $i++) { if ($chosen -contains $names[$i]) { $i } }) }
  $title = if ($First) { 'Optional stacks (more later: dot stack)' } else { 'Stacks to keep installed' }
  $items += '{0,-8} {1}' -f 'other', 'any app in winget: type its name'
  $k = Show-Menu $title $items $notes -Multi -Checked $checked
  if ($null -eq $k) { return $null }
  $picked = @($k | Where-Object { $_ -lt $names.Count } | ForEach-Object { $names[$_] })
  if ($k -contains $names.Count) {
    $typed = @("$(Read-Host '  Names, version optional (elixir postgresql@16)')" -split '[\s,]+' | Where-Object { $_ })
    if ($typed) { $picked += Resolve-Names $typed }
  }
  , [string[]]@($picked | Select-Object -Unique)
}

# Menu, once per machine: mise or winget for the apps that can come from either
function Select-Manager([string[]]$StackNames) {
  if ((Test-Path $managerFile) -or -not @(foreach ($n in $StackNames) { $stacks[$n].apps | Where-Object { $_.mise } })) { return }
  $k = Show-Menu 'Install Node, Python, Bun, Go, ... with' @('mise', 'winget') @(
    'a version per project (.nvmrc, .python-version, mise.toml) - recommended',
    'one version for the whole machine')
  if ($null -eq $k) { return }
  $script:manager = @('mise', 'winget')[$k]
  if (-not $DryRun) { Set-Content $managerFile $script:manager }
}

# Menu: one app's release line, then its version (all versions; type to find one)
function Select-AppVersion($App) {
  $r = Resolve-App $App $pins
  $mise = Test-MiseApp $App $manager
  $line = $App.alts[0]
  if ($App.alts.Count -gt 1) {
    $have = if ($mise) { @{} } else { Get-WingetHave }
    $items = @($App.alts | ForEach-Object { $_.label })
    $notes = @(for ($i = 0; $i -lt $App.alts.Count; $i++) {
      $a = $App.alts[$i]
      (@($(if ($i -eq 0) { 'default' }), $(if ($a.id -eq $r.id -and $r.chosen) { 'your pick' }),
         $(if ($have.ContainsKey($a.id)) { "installed $($have[$a.id])" }), $(if (-not $mise) { $a.id })) | Where-Object { $_ }) -join ' - '
    })
    $start = [Math]::Max(0, [array]::IndexOf(@($App.alts | ForEach-Object id), $r.id))
    $k = Show-Menu "$($App.cmd): release line" $items $notes -Start $start
    if ($null -eq $k) { return }
    $line = $App.alts[$k]
  }
  Say "looking up $("$($App.cmd) $($line.label)".Trim()) versions ..."
  $vers = @(Get-LineVersion $App $line)
  if (-not $vers) { Say "no version list; $($App.cmd) follows the newest"; Set-Pin $App $line.id 'latest'; return }
  $installed = @()
  if ($mise) { $t = Get-MiseTool; if ($t -and $t.($App.mise)) { $installed = @($t.($App.mise) | ForEach-Object version) } }
  elseif ($App.kind -eq 'winget') { $h = Get-WingetHave; if ($h.ContainsKey($line.id)) { $installed = @($h[$line.id]) } }
  $heads = @{}; foreach ($g in Get-VersionGroups $vers 100000) { $heads[$g.version] = $g.line }
  $items = @("newest  ($($vers[0]))") + $vers
  $notes = @('follows updates (dot upgrade)') + @($vers | ForEach-Object {
    (@($(if ($heads.ContainsKey($_)) { "newest $($heads[$_]).x" }), $(if ($installed -contains $_) { 'installed' })) | Where-Object { $_ }) -join ' - '
  })
  $start = 0
  if ($r.id -eq $line.id -and $r.version) { $i = [array]::IndexOf($vers, $r.version); if ($i -ge 0) { $start = $i + 1 } }
  $label = if ($App.alts.Count -gt 1) { " $($line.label)" } else { '' }
  $k = Show-Menu "$($App.cmd)$label version" $items $notes -Start $start -Filter
  if ($null -eq $k) { return }
  $version = if ($k -eq 0) { 'latest' } else { $vers[$k - 1] }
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
  if ($null -eq $which) { return }
  # fetch every list now, in parallel, while the line menus are answered
  Start-VersionPrefetch @(foreach ($i in $which) { foreach ($l in $apps[$i].alts) { Get-VersionSource $apps[$i] $l } })
  foreach ($i in $which) { Select-AppVersion $apps[$i] }
}

# --- remove ----------------------------------------------------

# What uninstalling a stack would do, one line each
function Get-RemovePlan($n) {
  $have = Get-WingetHave
  $tools = Get-MiseTool
  foreach ($a in $stacks[$n].apps) {
    if ($a.kind -eq 'corepack') {
      $t = ($a.alts[0].id -split '/', 2)[1]
      if (Test-Path "$binDir\$t.cmd") { [pscustomobject]@{ app = $a; kind = 'corepack'; what = $t; text = "$t (Corepack shims)" } }
      continue
    }
    if ($a.mise -and $tools -and $tools.($a.mise)) { [pscustomobject]@{ app = $a; kind = 'mise'; what = $a.mise; text = "$($a.mise) (mise, global)" } }
    foreach ($l in $a.alts) { if ($have.ContainsKey($l.id)) { [pscustomobject]@{ app = $a; kind = 'winget'; what = $l.id; text = "$($l.id) $($have[$l.id]) (winget)" } } }
  }
}

$script:stuck = @()   # stacks winget could not uninstall
function Remove-Stack([string[]]$StackNames, [switch]$Confirmed) {
  $plan = @(foreach ($n in $StackNames) { Get-RemovePlan $n })
  if ($plan) {
    Write-Host "  Uninstalls: $(($plan | ForEach-Object text) -join ', ')" -ForegroundColor Blue
    if ($DryRun) { Say '(dry run: nothing removed)'; return }
    if (-not $Confirmed -and -not $Yes) {
      $ok = if (Test-Console) { (Show-Menu "Remove $($StackNames -join ', ')?" @('no', 'yes, uninstall')) -eq 1 }
            else { (Read-Host '  Uninstall? [y/N]') -match '^(y|yes)$' }
      if (-not $ok) { Say 'nothing removed'; return }
    }
    $ErrorActionPreference = 'Continue'
    foreach ($p in $plan) {
      switch ($p.kind) {
        'winget' { if (-not (Remove-App $p.what 'dot stack rm')) { $script:stuck += @($StackNames | Where-Object { $stacks[$_].apps -contains $p.app }) } }
        'mise' { Write-Host "  mise unuse -g $($p.what) ..." -ForegroundColor DarkGray -NoNewline; mise unuse -g $p.what 2>&1 | Out-Null; Write-Result mise $LASTEXITCODE 'done' }
        'corepack' {
          $cp = Get-Cli corepack
          Write-Host "  corepack disable $($p.what) ..." -ForegroundColor DarkGray -NoNewline
          if ($cp) { & $cp disable $p.what --install-directory $binDir 2>&1 | Out-Null; Write-Result corepack $LASTEXITCODE 'done' }
          else { Remove-Item "$binDir\$($p.what)*" -Force -ErrorAction SilentlyContinue; Write-Host ' done' -ForegroundColor DarkGray }
        }
      }
    }
    Update-Path
  }
  elseif ($DryRun) { Say '(dry run: nothing to remove)'; return }
  # still installed: keep it on the list, so `dot stack rm` can be run again
  if ($script:stuck) {
    Write-Host "  Not removed: $($script:stuck -join ', '). Close the app, then: dot stack rm $($script:stuck -join ' ')" -ForegroundColor Yellow
    $StackNames = @($StackNames | Where-Object { $script:stuck -notcontains $_ })
    if (-not $StackNames) { return }
  }
  foreach ($n in $StackNames) {
    foreach ($a in $stacks[$n].apps) {
      foreach ($l in $a.alts) { $pins.Remove($l.id) }
      if ($a.noCmd) { continue }
      $c = Get-Command $a.cmd -ErrorAction SilentlyContinue | Select-Object -First 1
      if ($c) { Say "$($a.cmd) is still on PATH, not installed by dotfiles: $($c.Source)" }
    }
  }
  Save-Pins $pinFile $pins
  $script:chosen = @($chosen | Where-Object { $StackNames -notcontains $_ })
  Save-Chosen $script:chosen
  foreach ($n in $StackNames) { if ($stacks[$n].custom) { $stacks.Remove($n) } }
  Save-CustomStacks $dot $stacks
  Say "removed: $($StackNames -join ', ')"
}

# --- commands ----------------------------------------------------

if ($Names -and $Names[0] -eq 'manager') {
  $want = "$($Names[1])"
  if (-not $want) { Write-Host "  $manager  (dot stack manager mise | winget)"; return }
  if ($want -notin 'mise', 'winget') { Write-Host "  Pick mise or winget, not $want" -ForegroundColor Red; exit 1 }
  if (-not $DryRun) { Set-Content $managerFile $want }
  $apps = @(foreach ($n in $chosen) { $stacks[$n].apps | Where-Object { $_.mise } | ForEach-Object cmd })
  Say "node, python, bun, ... now come from $want."
  if ($apps) {
    Say "Reinstall $($apps -join ', ') that way: dot stack $(@($chosen) -join ' ')"
    if ($want -eq 'mise') { Say "The winget copies stay until you remove them (dot doctor names them)." }
    else { Say "mise's copies stay until you remove them: mise unuse -g <tool>" }
  }
  return
}

if ($Names -and $Names[0] -eq 'upgrade') {
  & "$PSScriptRoot\upgrade.ps1" -StacksOnly -Only @($Names | Select-Object -Skip 1) -Latest:$Latest
  exit $LASTEXITCODE
  return
}

if ($Names -and $Names[0] -eq 'auto') {
  $autoFile = "$dot\packages\auto.local"
  $want = "$($Names[1])" -replace '^on$', 'check'
  $about = @{ check = 'once a day the greeting says which stack updates are waiting (dot stack upgrade installs them)'
              install = 'once a day stack updates are installed in the background (log: %LOCALAPPDATA%\dotfiles\stack-upgrade.log)'
              off = 'no background check; dot stack upgrade when you like' }
  if (-not $want) { $m = Get-StackAuto $dot; Write-Host "  $m - $($about[$m])"; Say 'dot stack auto check | install | off'; return }
  if (-not $about.ContainsKey($want)) { Write-Host "  Pick check, install or off, not $want" -ForegroundColor Red; exit 1 }
  if (-not $DryRun) { Set-Content $autoFile $want }
  Say "$want - $($about[$want])"
  if ($want -eq 'install') { Say 'winget apps installed for all users (Node, Python, ...) may ask for admin when they update' }
  if ($want -eq 'off') { Remove-Item "$env:LOCALAPPDATA\dotfiles\stack-updates.txt" -ErrorAction SilentlyContinue }
  return
}

if ($Names -and $Names[0] -eq 'rm') {
  $rm = @($Names | Select-Object -Skip 1)
  $bad = @($rm | Where-Object { -not $stacks.Contains($_) })
  if (-not $rm -or $bad) { Write-Host "  dot stack rm <stack...>  (from: $($stacks.Keys -join ', '))" -ForegroundColor Red; exit 1 }
  Remove-Stack $rm
  if ($script:stuck) { exit 1 }
  return
}

# --- what to install -----------------------------------------

$menu = $false   # the stack list came from the menu: it replaces the remembered one
$drop = @()      # unticked in the menu and to be uninstalled
try {
  if ($Ask) {
    if (Test-Path $chosenFile) { $Remembered = $true }   # asked before: keep that answer
    else {
      $Names = Select-Stacks -First
      if (-not $Names) { if (-not $DryRun) { Set-Content $chosenFile '# none picked (dot stack <name> to add)' }; Say 'no stacks'; return }
      Select-Manager $Names
      Select-Versions $Names
      $menu = $true
    }
  }
  elseif (-not $Remembered -and -not $Names -and (Test-Console)) {
    $Names = Select-Stacks
    if ($null -eq $Names) { Say 'nothing changed'; return }
    $gone = @($chosen | Where-Object { $Names -notcontains $_ })
    if ($gone) {
      $k = Show-Menu "Unticked: $($gone -join ', ')" @('keep them installed, just stop updating', 'uninstall them')
      if ($k -eq 1) { $drop = $gone }
    }
    if ($Names) { Select-Manager $Names; Select-Versions $Names }
    $menu = $true
  }
  if ($Remembered) { $Names = $chosen; if (-not $Names) { return } }

  if (-not $Names -and -not $menu -or $Names -contains 'list') {
    Write-Host "`nStacks  (dot stack: menu, dot stack <name[@version]...>: install these or any app in winget)" -ForegroundColor Magenta
    Write-Host "  node, python, bun, ... from: $manager  (dot stack manager mise | winget)" -ForegroundColor DarkGray
    foreach ($n in $stacks.Keys) {
      $ok = Test-Stack $n
      $mark = if ($ok) { '[x]' } else { '[ ]' }
      $color = if ($ok) { 'Green' } else { 'Gray' }
      Write-Host ('  {0} {1,-8} {2}' -f $mark, $n, $stacks[$n].desc) -ForegroundColor $color -NoNewline
      $p = Get-PinNote $n; if ($p) { Write-Host "   $p" -ForegroundColor DarkGray } else { Write-Host '' }
    }
    return
  }

  $list = Resolve-Names $Names
}
finally { Stop-VersionPrefetch }

# --- install -------------------------------------------------

foreach ($n in $list) {
  Write-Host "  [$n] $($stacks[$n].desc)" -ForegroundColor Blue
  foreach ($a in $stacks[$n].apps) {
    $r = Resolve-App $a $pins
    $changed = $touched.ContainsKey($a.alts[0].id)
    if ($a.kind -eq 'corepack') { Install-CorepackApp $a $r -Force:$changed; continue }
    if (Test-MiseApp $a $manager) { Install-MiseApp $a $r; continue }
    $others = if ($a.exclusive) { @($a.alts | Where-Object { $_.id -ne $r.id } | ForEach-Object id) } else { @() }
    # a version, or a line other than what may already be on PATH: look the id up, don't trust the command
    $byId = $a.noCmd -or $r.version -or ($a.alts.Count -gt 1 -and ($r.chosen -or $changed))
    Install-App -Id $r.id -Cmd $a.cmd -Version $r.version -ById:$byId -Others $others
  }
}

if ($drop) { Remove-Stack $drop -Confirmed }
if ($DryRun) { Say '(dry run: nothing installed or saved)'; return }
if ($touched.Count) { Save-Pins $pinFile $pins }
Save-CustomStacks $dot $stacks
if (-not $Remembered) {
  $all = if ($menu) { $list } else { @(@($chosen) + @($list) | Select-Object -Unique) }
  $all = @($all) + $script:stuck
  $dropped = @($chosen | Where-Object { $all -notcontains $_ -and $drop -notcontains $_ })
  if ($dropped) { Say "no longer kept up to date: $($dropped -join ', ') (still installed; dot stack rm <name> uninstalls)" }
  Save-Chosen $all
}
if ($list -contains 'rust' -and -not (Test-App 'cl')) {
  Write-Host '  ! Rust needs a C linker. Either install the Visual Studio C++ build tools, or use GCC:' -ForegroundColor Yellow
  Write-Host '      dot stack cpp; rustup default stable-x86_64-pc-windows-gnu' -ForegroundColor Yellow
}
if ($list) { Write-Host '  Open a new terminal to use the new commands.' -ForegroundColor DarkGray }
