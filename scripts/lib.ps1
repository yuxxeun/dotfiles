# Shared helpers, dot-sourced by install.ps1 and the scripts.

function Say($m, $c = 'DarkGray') { Write-Host "  $m" -ForegroundColor $c }

# Copy <path> to <path>.bak-<timestamp> before it is replaced. Skipped when the file is the
# same as its newest backup. Keeps the newest $Keep backups plus the oldest one (the file as it was
# before dotfiles, which dot uninstall puts back).
function Backup-File([string]$Path, [int]$Keep = 3) {
  if (-not (Test-Path $Path)) { return }
  $old = @(Get-ChildItem "$Path.bak-*" -Force -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
  $dest = $null
  if (-not $old -or (Get-FileHash $old[0].FullName).Hash -ne (Get-FileHash $Path).Hash) {
    $dest = "$Path.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
    Copy-Item $Path $dest -Force
  }
  $all = @(Get-ChildItem "$Path.bak-*" -Force -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
  if ($all.Count -gt $Keep + 1) { $all[$Keep..($all.Count - 2)] | Remove-Item -Force -ErrorAction SilentlyContinue }
  $dest
}

# Oldest backup of <path> (from before dotfiles), or $null
function Get-FirstBackup([string]$Path) {
  Get-ChildItem "$Path.bak-*" -Force -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -First 1
}

# clink.bat, wherever it was installed (winget, the clink installer, scoop or Chocolatey), or $null
function Find-Clink {
  $c = @("${env:ProgramFiles(x86)}\clink\clink.bat", "$env:ProgramFiles\clink\clink.bat", "$env:LOCALAPPDATA\Programs\clink\clink.bat",
         "$env:USERPROFILE\scoop\apps\clink\current\clink.bat") + @(Get-ChildItem "$env:ProgramData\chocolatey\lib\clink*" -Recurse -Filter clink.bat -ErrorAction SilentlyContinue | ForEach-Object FullName)
  $hit = $c | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
  if (-not $hit) { $g = Get-Command clink.bat, clink -ErrorAction SilentlyContinue | Select-Object -First 1; if ($g) { $hit = $g.Source } }
  $hit
}

# JSON with comments and trailing commas: drop // comments (outside strings) and trailing commas before parsing.
# (Windows Terminal, VS Code settings)
function Read-Jsonc($path) {
  $t = [IO.File]::ReadAllText($path)
  $t = [regex]::Replace($t, '("(?:\\.|[^"\\])*")|//[^\n]*|/\*[\s\S]*?\*/', { param($m) if ($m.Groups[1].Success) { $m.Value } else { '' } })
  $t = [regex]::Replace($t, '("(?:\\.|[^"\\])*")|,(\s*[}\]])', { param($m) if ($m.Groups[1].Success) { $m.Value } else { $m.Groups[2].Value } })
  if ($t.Trim()) { $t | ConvertFrom-Json } else { New-Object psobject }
}

# --- Menus ---

# A real console we can read keys from (not CI, not piped input)
function Test-Console {
  try { [Environment]::UserInteractive -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected -and [Console]::WindowWidth -gt 0 }
  catch { $false }
}
# Console access used by Show-Menu, one function each so tests can replace them
function Read-MenuKey { [Console]::ReadKey($true) }
function Get-MenuRow { [Console]::CursorTop }
function Set-MenuRow([int]$Row) { [Console]::SetCursorPosition(0, $Row) }
function Get-MenuWidth { [Math]::Max(30, [Console]::WindowWidth - 1) }
function Set-MenuCursor([bool]$Visible) { try { $was = [Console]::CursorVisible; [Console]::CursorVisible = $Visible; $was } catch { $true } }

# Indexes of the items matching a search: those starting with it first (22.1 -> 22.19.0), then the rest containing it
function Find-MenuItem([string[]]$Items, [string]$Query) {
  $q = [WildcardPattern]::Escape($Query)
  $first = @(for ($i = 0; $i -lt $Items.Count; $i++) { if ($Items[$i] -like "$q*") { $i } })
  $first + @(for ($i = 0; $i -lt $Items.Count; $i++) { if ($Items[$i] -like "*$q*" -and $first -notcontains $i) { $i } })
}

# Arrow-key menu. Single: returns the picked index. -Multi: returns the ticked indexes (an empty
# array when none). $null on Esc. Without a console it falls back to typing numbers.
#   Up/Down (or k/j), PgUp/PgDn, Home/End move; Space ticks; a ticks all; Enter accepts; Esc/q cancels.
# -Filter (single only): typing narrows the list (22.1 -> items containing it), Backspace undoes,
#   Esc clears the filter first; j/k/q are then plain letters.
function Show-Menu {
  param([string]$Title, [string[]]$Items, [string[]]$Notes = @(), [switch]$Multi, [int[]]$Checked = @(), [int]$Start = 0, [int]$Height = 14, [switch]$Filter)
  $n = $Items.Count
  if (-not $n) { return $null }
  if ($Multi) { $Filter = $false }
  $Notes = @(for ($i = 0; $i -lt $n; $i++) { if ($i -lt $Notes.Count -and $Notes[$i]) { $Notes[$i] } else { '' } })
  $sel = New-Object bool[] $n
  foreach ($i in $Checked) { if ($i -ge 0 -and $i -lt $n) { $sel[$i] = $true } }
  $start = [Math]::Min([Math]::Max($Start, 0), $n - 1)

  if (-not (Test-Console)) {
    Write-Host "`n  $Title" -ForegroundColor Blue
    for ($i = 0; $i -lt $n; $i++) {
      $box = if (-not $Multi) { '' } elseif ($sel[$i]) { '[x] ' } else { '[ ] ' }
      Write-Host ('   {0,2}) {1}{2}  ' -f ($i + 1), $box, $Items[$i]) -NoNewline; Write-Host $Notes[$i] -ForegroundColor DarkGray
    }
    $q = if ($Multi) { '  Numbers, e.g. 1 3 (Enter keeps the ticked ones)' } elseif ($Filter) { "  Number or text to find (Enter = $($start + 1))" } else { "  Number (Enter = $($start + 1))" }
    $a = "$(Read-Host $q)".Trim()
    if ($Filter -and $a -and $a -notmatch '^\d+$') {
      $hit = @(Find-MenuItem $Items $a)
      if ($hit) { return $hit[0] } else { return $start }
    }
    $picked = @($a -split '[\s,]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $n })
    if ($Multi) {
      if (-not $a) { $picked = @(for ($i = 0; $i -lt $n; $i++) { if ($sel[$i]) { $i } }) }
      return , [int[]]$picked
    }
    if ($picked) { return $picked[0] } else { return $start }
  }

  $h = [Math]::Min($Height, $n); $off = 0; $query = ''
  $w = Get-MenuWidth
  $help = if ($Multi) { 'up/down move   space tick   a all   enter ok   esc cancel' }
          elseif ($Filter) { 'type to find   up/down move   enter ok   esc clear/cancel' }
          else { 'up/down move   enter ok   esc cancel' }
  $view = @(0..($n - 1))          # indexes of the items shown (all, or those matching the filter)
  $pos = $start                   # position in $view
  $draw = {
    $vn = $view.Count
    if ($pos -lt $off) { $off = $pos } elseif ($pos -ge $off + $h) { $off = $pos - $h + 1 }
    if ($off -gt [Math]::Max(0, $vn - $h)) { $off = [Math]::Max(0, $vn - $h) }
    $head = "  $Title"; if ($Filter -and $query) { $head += "   find: $query ($vn)" } elseif ($Filter) { $head += '   (type to find)' }
    if ($head.Length -gt $w) { $head = $head.Substring(0, $w) }
    Write-Host $head.PadRight($w) -ForegroundColor Blue
    for ($r = 0; $r -lt $h; $r++) {
      if ($off + $r -ge $vn) { Write-Host ''.PadRight($w); continue }
      $i = $view[$off + $r]
      $more = if ($r -eq 0 -and $off -gt 0) { '^' } elseif ($r -eq $h - 1 -and $off + $h -lt $vn) { 'v' } else { ' ' }
      $box = if (-not $Multi) { '' } elseif ($sel[$i]) { '[x] ' } else { '[ ] ' }
      $text = '  {0}{1} {2}{3}' -f $more, $(if ($off + $r -eq $pos) { '>' } else { ' ' }), $box, $Items[$i]
      if ($text.Length -gt $w) { $text = $text.Substring(0, $w) }
      $note = if ($Notes[$i]) { '   ' + $Notes[$i] } else { '' }
      $room = $w - $text.Length
      if ($note.Length -gt $room) { $note = $note.Substring(0, $room) }
      $color = if ($off + $r -eq $pos) { 'Cyan' } elseif ($sel[$i]) { 'Green' } else { 'Gray' }
      Write-Host $text -NoNewline -ForegroundColor $color
      Write-Host $note.PadRight($room) -ForegroundColor DarkGray
    }
    Write-Host ('  ' + $help).PadRight($w) -ForegroundColor DarkGray
  }
  $refilter = {
    $view = if ($query) { @(Find-MenuItem $Items $query) } else { @(0..($n - 1)) }
    $pos = 0
  }

  Write-Host ''
  $cursor = Set-MenuCursor $false
  $result = $null
  try {
    . $draw
    $top = (Get-MenuRow) - ($h + 2)   # after any scrolling the first draw caused
    while ($true) {
      $k = Read-MenuKey
      $c = $k.KeyChar; $key = "$($k.Key)"
      $vn = $view.Count
      $letters = -not $Filter   # j/k/q/a are commands unless typing searches
      if ($key -eq 'UpArrow' -or ($letters -and $c -eq 'k')) { if ($vn) { $pos = ($pos - 1 + $vn) % $vn } }
      elseif ($key -eq 'DownArrow' -or ($letters -and $c -eq 'j')) { if ($vn) { $pos = ($pos + 1) % $vn } }
      elseif ($key -eq 'PageUp') { $pos = [Math]::Max(0, $pos - $h) }
      elseif ($key -eq 'PageDown') { $pos = [Math]::Max(0, [Math]::Min($vn - 1, $pos + $h)) }
      elseif ($key -eq 'Home') { $pos = 0 }
      elseif ($key -eq 'End') { $pos = [Math]::Max(0, $vn - 1) }
      elseif ($Multi -and $key -eq 'Spacebar') { $sel[$view[$pos]] = -not $sel[$view[$pos]] }
      elseif ($Multi -and $c -eq 'a') { $on = $sel -notcontains $false; for ($i = 0; $i -lt $n; $i++) { $sel[$i] = -not $on } }
      elseif ($key -eq 'Enter') {
        if ($Multi) { $result = [int[]]@(for ($i = 0; $i -lt $n; $i++) { if ($sel[$i]) { $i } }); break }
        if ($vn) { $result = $view[$pos]; break }
      }
      elseif ($Filter -and $key -eq 'Backspace') { if ($query) { $query = $query.Substring(0, $query.Length - 1); . $refilter } }
      elseif ($key -eq 'Escape') { if ($Filter -and $query) { $query = ''; . $refilter } else { break } }
      elseif ($letters -and $c -eq 'q') { break }
      elseif ($Filter -and $c -and -not [char]::IsControl($c)) { $query += $c; . $refilter }
      Set-MenuRow $top; . $draw
    }
  }
  finally { $null = Set-MenuCursor $cursor }

  # fold the menu into one line: title + what was picked
  Set-MenuRow $top
  for ($r = 0; $r -lt $h + 2; $r++) { Write-Host (' ' * $w) }
  Set-MenuRow $top
  $picked = if ($null -eq $result) { 'cancelled' } elseif ($Multi) { if ($result.Count) { ($result | ForEach-Object { ($Items[$_] -split '\s{2,}')[0].Trim() }) -join ', ' } else { 'none' } } else { $Items[$result].Trim() }
  Write-Host "  $Title " -NoNewline -ForegroundColor Blue; Write-Host $picked -ForegroundColor Green
  if ($Multi -and $null -ne $result) { return , $result }
  $result
}

# --- Stacks and versions ---

# packages/stacks.txt -> ordered name -> @{ desc; apps }. An app line is
#   id[|id2|...]  command  [exclusive] [mise=tool[:prefix]]
# ids joined by | are release lines of one app (Node LTS | Node 22 | ...), the first is the default.
# id:label names a line in menus (else the part of the id that differs). exclusive: only one line
# can be installed at a time (they share a folder), so switching removes the other.
# mise=tool: with `dot stack manager mise` the app comes from mise instead (versions per project);
# :prefix goes before a line's label (java:temurin- -> java@temurin-21).
# An id corepack/<tool> is installed with Corepack (version per project from package.json).
# The command - means the app has none we know of (a desktop app): noCmd, and winget says if it is installed.
function Read-Stacks([string]$Path) { ConvertFrom-StackText (Get-Content $Path) }

# packages/stacks.txt plus the apps you named yourself (packages/custom.local, same format, marked custom)
function Read-AllStacks([string]$Dot) {
  $stacks = Read-Stacks "$Dot\packages\stacks.txt"
  $f = "$Dot\packages\custom.local"
  if (Test-Path $f) {
    $mine = Read-Stacks $f
    foreach ($n in $mine.Keys) { if (-not $stacks.Contains($n) -and $mine[$n].apps) { $mine[$n].custom = $true; $stacks[$n] = $mine[$n] } }
  }
  $stacks
}
function Save-CustomStacks([string]$Dot, $Stacks) {
  $f = "$Dot\packages\custom.local"
  $names = @($Stacks.Keys | Where-Object { $Stacks[$_].custom })
  if (-not $names) { Remove-Item $f -ErrorAction SilentlyContinue; return }
  Set-Content $f (@('# apps installed by name with `dot stack <name>`, same format as stacks.txt') + @(foreach ($n in $names) {
    ''; "[$n] $($Stacks[$n].desc)"
    foreach ($a in $Stacks[$n].apps) { "$(($a.alts | ForEach-Object id) -join '|')  $(if ($a.noCmd) { '-' } else { $a.cmd })" }
  }))
}

function ConvertFrom-StackText([string[]]$Lines) {
  $stacks = [ordered]@{}; $cur = $null
  foreach ($l in $Lines) {
    $t = "$l".Trim()
    if ($t -match '^\[([^\]\s]+)\]\s*(.*)$') { $cur = $Matches[1]; $stacks[$cur] = @{ desc = $Matches[2]; apps = @() }; continue }
    if (-not $cur -or -not $t -or $t.StartsWith('#')) { continue }
    $f = @($t -split '\s+')
    $alts = @(foreach ($a in $f[0] -split '\|') { $id, $label = $a -split ':', 2; [pscustomobject]@{ id = $id; label = $label } })
    if ($alts.Count -gt 1) {
      # label = the id minus the dotted segments every line shares at the start and the end
      $segs = @($alts | ForEach-Object { , @($_.id -split '\.') })
      $min = ($segs | ForEach-Object { $_.Count } | Measure-Object -Minimum).Minimum
      $pre = 0; while ($pre -lt $min -and $segs[0][$pre] -notmatch '^\d' -and @($segs | ForEach-Object { $_[$pre] } | Select-Object -Unique).Count -eq 1) { $pre++ }
      $suf = 0; while ($suf -lt $min - $pre -and $segs[0][$segs[0].Count - 1 - $suf] -notmatch '^\d' -and @($segs | ForEach-Object { $_[$_.Count - 1 - $suf] } | Select-Object -Unique).Count -eq 1) { $suf++ }
      for ($i = 0; $i -lt $alts.Count; $i++) {
        if (-not $alts[$i].label) {
          $s = $segs[$i]; $mid = if ($s.Count - $suf - 1 -ge $pre) { $s[$pre..($s.Count - $suf - 1)] -join '.' } else { '' }
          $alts[$i].label = if ($mid) { $mid } else { $alts[$i].id }
        }
      }
    }
    $mise = $f | Where-Object { $_ -like 'mise=*' } | Select-Object -First 1
    $tool, $prefix = if ($mise) { $mise.Substring(5) -split ':', 2 } else { $null, $null }
    $kind = if ($f[0] -like 'corepack/*') { 'corepack' } else { 'winget' }
    $stacks[$cur].apps += [pscustomobject]@{ alts = $alts; cmd = $(if ($f[1] -eq '-') { $cur } else { $f[1] }); noCmd = ($f[1] -eq '-'); exclusive = ($f -contains 'exclusive'); mise = $tool; misePrefix = "$prefix"; kind = $kind }
  }
  $stacks
}

# --- Any app by name ---

# `winget search` output -> rows of name, id, version, match ("Moniker: php"). The table is read by what
# a row looks like, not by column: the headers are translated and names may hold wide characters.
function ConvertFrom-WingetSearch([string[]]$Lines) {
  foreach ($l in $Lines) {
    if ("$l" -match '^(?<name>\S.*?)\s+(?<id>(?=\S*[A-Za-z])[\w+-]+(?:\.[\w+-]+)+)\s+(?<ver>[vV]?\d\S*)(?:\s+(?<match>\S.*?))?\s*$') {
      [pscustomobject]@{ name = $Matches.name; id = $Matches.id; version = $Matches.ver; match = "$($Matches.match)" }
    }
  }
}

# Rows -> apps, best match for the name first. Release lines of one app (PostgreSQL.PostgreSQL.17, .18)
# become one app with its ids newest first. sure: the name is the app's own id or winget's short name for it.
function Group-WingetApp([string]$Query, $Rows) {
  $apps = [ordered]@{}
  foreach ($r in @($Rows)) {
    if ($r.version -match $script:PreRelease) { continue }
    $segs = @($r.id -split '\.'); $words = @($segs | Where-Object { $_ -notmatch '^\d+$' })
    $score = if ($r.id -eq $Query) { 100 }
             elseif (-not @($words | Where-Object { $_ -ne $Query })) { 90 }
             elseif ($r.match -match "^Moniker: $([regex]::Escape($Query))$") { 85 }
             elseif ($words[-1] -eq $Query) { 80 }
             elseif ($r.name -eq $Query) { 70 }
             elseif ($r.match -match "^Command: $([regex]::Escape($Query))$") { 60 }
             elseif ($r.id -like "*$Query*" -or $r.name -like "*$Query*") { 30 } else { 10 }
    $key = if ($r.id -eq $Query) { $r.id } else { $words -join '.' }   # a full id means that line only
    if (-not $apps.Contains($key)) { $apps[$key] = [pscustomobject]@{ key = $key; name = $r.name; score = 0; sure = $false; cmd = $false; rows = @() } }
    $a = $apps[$key]; $a.rows += $r; $a.score = [Math]::Max($a.score, $score)
    if ($r.match -match "^Command: $([regex]::Escape($Query))$") { $a.cmd = $true }
  }
  $order = @{}; $i = 0; foreach ($k in $apps.Keys) { $order[$k] = $i++ }
  $list = @($apps.Values | Sort-Object @{ e = 'score'; Descending = $true }, @{ e = { $order[$_.key] } })
  foreach ($a in $list) {
    $a.rows = @($a.rows | Sort-Object { [regex]::Replace($_.id, '\d+', { param($m) $m.Value.PadLeft(8, '0') }) } -Descending)
    if ($a.rows.Count -gt 1) { $a.name = ($a.rows[0].name -replace '\s+v?\d[\d.]*$', '') }
  }
  if ($list -and $list[0].score -ge 80 -and ($list.Count -eq 1 -or $list[1].score -lt $list[0].score)) { $list[0].sure = $true }
  $list
}

# packages/versions.local: "<winget id>  <version | latest>", one per app you chose a line or version for
function Read-Pins([string]$Path) {
  $h = @{}
  if (Test-Path $Path) {
    foreach ($l in Get-Content $Path) { $t = $l.Trim(); if ($t -and -not $t.StartsWith('#')) { $id, $v = $t -split '\s+', 2; $h[$id] = if ($v) { $v.Trim() } else { 'latest' } } }
  }
  $h
}
function Save-Pins([string]$Path, [hashtable]$Pins) {
  if (-not $Pins.Count) { Remove-Item $Path -ErrorAction SilentlyContinue; return }
  Set-Content $Path (@('# release line / version per app, picked with `dot stack` (delete a line to go back to the default)') +
    @($Pins.Keys | Sort-Object | ForEach-Object { '{0,-38} {1}' -f $_, $Pins[$_] }))
}

# The line + version to use for one app of a stack: the line named in the pins, else the default.
# version is $null for "the newest of that line".
function Resolve-App($App, [hashtable]$Pins) {
  foreach ($a in $App.alts) {
    if ($Pins.ContainsKey($a.id)) {
      $v = $Pins[$a.id]; if ($v -eq 'latest') { $v = $null }
      return [pscustomobject]@{ id = $a.id; label = $a.label; version = $v; chosen = $true }
    }
  }
  [pscustomobject]@{ id = $App.alts[0].id; label = $App.alts[0].label; version = $null; chosen = $false }
}

# A command's .cmd / .exe / .bat, the first on PATH (not npm.ps1: the execution policy may block it), or $null
function Find-Cli([string]$Name) {
  $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue |
       Where-Object { $_.Extension -in '.cmd', '.exe', '.bat' } | Select-Object -First 1
  if ($c) { $c.Source } else { $null }
}

# --- Version lists (cached a day, fetched in the background) ---
# A source is winget:<id>, mise:<tool> or npm:<package>.

$script:VersionJobs = @{}
$script:LibFile = $PSCommandPath

$script:PreRelease = '(?i)alpha|beta|rc\d*\b|-rc|preview|nightly|canary|dev|next|\d(a|b)\d+$'

# Newest first. Pre-releases (rc, alpha, 3.15.0a2, nightly) are left out.
function Sort-Version([string[]]$Versions) {
  $key = { [regex]::Replace($_, '\d+', { param($m) $m.Value.PadLeft(12, '0') }) }
  @($Versions | Where-Object { $_ -and $_ -notmatch $script:PreRelease } |
    Sort-Object $key -Descending -Unique)
}

# Ask the source itself (slow: winget takes seconds)
function Get-RemoteVersion([string]$Source) {
  $ErrorActionPreference = 'Continue'   # a native tool on stderr is not fatal here
  $kind, $name = $Source -split ':', 2
  $raw = @()
  if ($kind -eq 'mise') { if (Get-Command mise -ErrorAction SilentlyContinue) { $raw = @(mise ls-remote $name 2>$null | ForEach-Object { "$_".Trim() }) } }
  elseif ($kind -eq 'npm') {
    $npm = Find-Cli npm
    if ($npm) { $j = @(& $npm view $name versions --json 2>$null) -join "`n"; if ($j) { $raw = @(($j | ConvertFrom-Json) | ForEach-Object { "$_" }) } }   # 5.1 passes the array whole
  }
  elseif (Get-Command winget -ErrorAction SilentlyContinue) {
    $past = $false
    foreach ($l in winget show --id $name -e --versions --accept-source-agreements --disable-interactivity 2>$null) {
      $t = "$l".Trim(); if ($t -match '^-{3,}$') { $past = $true } elseif ($past -and $t -match '^\d[\w.+-]*$') { $raw += $t }
    }
  }
  Sort-Version $raw
}

function Get-VersionCacheFile([string]$Source) { "$env:LOCALAPPDATA\dotfiles\cache\versions\$($Source -replace '[^\w.-]', '_').txt" }
function Test-VersionCache([string]$Source, [int]$MaxHours = 24) {
  $f = Get-VersionCacheFile $Source
  (Test-Path $f) -and ((Get-Date) - (Get-Item $f).LastWriteTime).TotalHours -lt $MaxHours
}

# Versions of a source, newest first: from the cache when it is under a day old, else from the
# background fetch Start-VersionPrefetch began, else fetched now. A bare id means winget:<id>.
function Get-AppVersions([string]$Source, [switch]$Fresh) {
  if ($Source -notmatch '^(winget|mise|npm):') { $Source = "winget:$Source" }
  $f = Get-VersionCacheFile $Source
  if (-not $Fresh -and (Test-VersionCache $Source)) { $v = @(Get-Content $f | Where-Object { $_ }); if ($v) { return $v } }
  $job = $script:VersionJobs[$Source]
  $v = @()
  if ($job) { $v = @(Receive-Job $job -Wait -AutoRemoveJob -ErrorAction SilentlyContinue); $script:VersionJobs.Remove($Source) }
  if (-not $v) { $v = @(Get-RemoteVersion $Source) }   # no job, or it came back empty (winget can fail when busy)
  if ($v) { New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null; Set-Content $f $v }
  $v
}

# Start fetching version lists in parallel, so menus don't wait on each one in turn
function Start-VersionPrefetch([string[]]$Sources, [switch]$Wait) {
  foreach ($s in @($Sources | Select-Object -Unique)) {
    if ($s -notmatch '^(winget|mise|npm):') { $s = "winget:$s" }
    if ($script:VersionJobs.ContainsKey($s) -or (Test-VersionCache $s)) { continue }
    # a few at a time: many winget processes at once start failing. -Wait queues the rest,
    # otherwise they are left to Get-AppVersions (a menu shouldn't wait here)
    while (@($script:VersionJobs.Values | Where-Object { $_.State -eq 'Running' }).Count -ge 6) {
      if (-not $Wait) { return }
      Start-Sleep -Milliseconds 200
    }
    $script:VersionJobs[$s] = Start-Job -ArgumentList $script:LibFile, $s -ScriptBlock { param($lib, $src) . $lib; Get-RemoteVersion $src }
  }
}
function Stop-VersionPrefetch {
  foreach ($j in @($script:VersionJobs.Values)) { Remove-Job $j -Force -ErrorAction SilentlyContinue }
  $script:VersionJobs.Clear()
}

# The installed version of a winget id, or $null
function Get-InstalledVersion([string]$Id) {
  $ErrorActionPreference = 'Continue'   # winget on stderr is not fatal here
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { return $null }
  $out = winget list --id $Id -e --accept-source-agreements --disable-interactivity 2>$null
  foreach ($l in $out) { if ("$l" -match "(?:^|\s)$([regex]::Escape($Id))\s+(\S+)") { return $Matches[1] } }
  $null
}

# winget can uninstall a portable app, say it went well, and leave its command behind in WinGet\Links: a link
# to a file that is gone (seen with yq on GitHub's runners). Deletes only such dead links of this id; returns them.
function Remove-DeadLink([string]$Id, [string[]]$Dirs = @("$env:LOCALAPPDATA\Microsoft\WinGet\Links", "$env:ProgramFiles\WinGet\Links")) {
  foreach ($l in Get-ChildItem $Dirs -Force -ErrorAction SilentlyContinue | Where-Object { $_.LinkType -eq 'SymbolicLink' }) {
    $to = "$(@($l.Target)[0])"
    if ($to -like "*\WinGet\Packages\${Id}_*" -and -not (Test-Path -LiteralPath $to)) { [IO.File]::Delete($l.FullName); $l.FullName }
  }
}

# Installed versions of many winget ids from one `winget list` (id -> version; missing = not installed)
function Get-WingetInstalled([string[]]$Ids) {
  $ErrorActionPreference = 'Continue'
  $h = @{}
  if (-not $Ids -or -not (Get-Command winget -ErrorAction SilentlyContinue)) { return $h }
  $out = @(winget list --accept-source-agreements --disable-interactivity 2>$null)
  foreach ($id in $Ids) {
    $re = "(?:^|\s)$([regex]::Escape($id))\s+(\S+)"
    foreach ($l in $out) { if ("$l" -match $re) { $h[$id] = $Matches[1]; break } }
  }
  $h
}

# --- mise ---

# packages/manager.local: 'mise' (versions per project) or 'winget' (one version per machine, the default)
function Get-StackManager([string]$Dot) {
  $f = "$Dot\packages\manager.local"
  if ((Test-Path $f) -and ((Get-Content $f -TotalCount 1) -match '^\s*mise\b')) { 'mise' } else { 'winget' }
}
# packages/auto.local: the daily background check of stack updates. 'check' (the default: the greeting
# says what is waiting), 'install' (installs it too) or 'off'
function Get-StackAuto([string]$Dot) {
  $f = "$Dot\packages\auto.local"
  $m = if (Test-Path $f) { "$(Get-Content $f -TotalCount 1)".Trim() } else { '' }
  if ($m -in 'check', 'install', 'off') { $m } else { 'check' }
}
# Is this app installed with mise on this machine?
function Test-MiseApp($App, [string]$Manager) { $Manager -eq 'mise' -and [bool]$App.mise }

# The mise request for an app's line + version: node@22, node@lts, java@temurin-21, bun@1.2.23
function Get-MiseSpec($App, $Resolved) {
  if ($Resolved.version) { return "$($App.mise)@$($Resolved.version)" }
  $l = if ($App.alts.Count -gt 1) { "$($Resolved.label)" } else { '' }
  $v = if (-not $l -or $l -eq 'current') { 'latest' } elseif ($l -eq 'LTS') { 'lts' } else { "$($App.misePrefix)$l" }
  "$($App.mise)@$v"
}
# Versions mise lists for one line of the app: 22 -> 22.x, java 21 -> temurin-21.x; LTS / current -> all
function Select-LineVersion($App, [string]$Label, [string[]]$Versions) {
  if ($Label -match '^\d') {
    $p = "$($App.misePrefix)$Label"
    @($Versions | Where-Object { $_ -eq $p -or $_.StartsWith("$p.") -or $_.StartsWith("$p+") })
  }
  elseif ($App.misePrefix) { @($Versions | Where-Object { $_.StartsWith($App.misePrefix) }) }
  else { @($Versions | Where-Object { $_ -match '^\d' }) }
}
# `mise ls --global --json`: tool -> entries (version, requested_version, installed, active)
function Get-MiseTool {
  $ErrorActionPreference = 'Continue'
  if (-not (Get-Command mise -ErrorAction SilentlyContinue)) { return $null }
  $j = @(mise ls --global --json 2>$null) -join "`n"
  if ($j.Trim()) { try { $j | ConvertFrom-Json } catch { $null } }
}

# -1 / 0 / 1, comparing the numbers in two version strings (3.12.10 > 3.12.9)
function Compare-Version([string]$A, [string]$B) {
  $x = @([regex]::Matches($A, '\d+') | ForEach-Object { [long]$_.Value }); $y = @([regex]::Matches($B, '\d+') | ForEach-Object { [long]$_.Value })
  for ($i = 0; $i -lt [Math]::Max($x.Count, $y.Count); $i++) {
    $p = if ($i -lt $x.Count) { $x[$i] } else { 0 }; $q = if ($i -lt $y.Count) { $y[$i] } else { 0 }
    if ($p -ne $q) { if ($p -lt $q) { return -1 } else { return 1 } }
  }
  0
}

# "22" / "1.2" / "1.2.3" -> the newest matching version in the list (newest first), or $null
function Find-Version([string[]]$Versions, [string]$Spec) {
  if ($Versions -contains $Spec) { return $Spec }
  $Versions | Where-Object { $_.StartsWith("$Spec.") -or $_.StartsWith("$Spec-") } | Select-Object -First 1
}

# One entry per release (newest of each major, or of each minor when there are few majors), newest first
function Get-VersionGroups([string[]]$Versions, [int]$Max = 12) {
  $majors = @($Versions | ForEach-Object { ($_ -split '\.')[0] } | Select-Object -Unique)
  $parts = if ($majors.Count -ge 3) { 1 } else { 2 }
  $seen = @{}
  foreach ($v in $Versions) {
    $s = @($v -split '\.')
    $key = ($s[0..([Math]::Min($parts, $s.Count) - 1)]) -join '.'
    if (-not $seen.ContainsKey($key)) { $seen[$key] = 1; [pscustomobject]@{ line = $key; version = $v } }
    if ($seen.Count -ge $Max) { break }
  }
}
