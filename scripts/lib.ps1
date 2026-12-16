# Shared helpers, dot-sourced by install.ps1 and the scripts.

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

# Arrow-key menu. Single: returns the picked index. -Multi: returns the ticked indexes (an empty
# array when none). $null on Esc. Without a console it falls back to typing numbers.
#   Up/Down (or k/j), PgUp/PgDn, Home/End move; Space ticks; a ticks all; Enter accepts; Esc/q cancels.
function Show-Menu {
  param([string]$Title, [string[]]$Items, [string[]]$Notes = @(), [switch]$Multi, [int[]]$Checked = @(), [int]$Start = 0, [int]$Height = 14)
  $n = $Items.Count
  if (-not $n) { return $null }
  $Notes = @(for ($i = 0; $i -lt $n; $i++) { if ($i -lt $Notes.Count -and $Notes[$i]) { $Notes[$i] } else { '' } })
  $sel = New-Object bool[] $n
  foreach ($i in $Checked) { if ($i -ge 0 -and $i -lt $n) { $sel[$i] = $true } }
  $pos = [Math]::Min([Math]::Max($Start, 0), $n - 1)

  if (-not (Test-Console)) {
    Write-Host "`n  $Title" -ForegroundColor Blue
    for ($i = 0; $i -lt $n; $i++) {
      $box = if (-not $Multi) { '' } elseif ($sel[$i]) { '[x] ' } else { '[ ] ' }
      Write-Host ('   {0,2}) {1}{2}  ' -f ($i + 1), $box, $Items[$i]) -NoNewline; Write-Host $Notes[$i] -ForegroundColor DarkGray
    }
    $q = if ($Multi) { '  Numbers, e.g. 1 3 (Enter keeps the ticked ones)' } else { "  Number (Enter = $($pos + 1))" }
    $a = Read-Host $q
    $picked = @($a -split '[\s,]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $n })
    if ($Multi) {
      if (-not $a.Trim()) { $picked = @(for ($i = 0; $i -lt $n; $i++) { if ($sel[$i]) { $i } }) }
      return , [int[]]$picked
    }
    if ($picked) { return $picked[0] } else { return $pos }
  }

  $h = [Math]::Min($Height, $n); $off = 0
  $w = [Math]::Max(30, [Console]::WindowWidth - 1)
  $help = if ($Multi) { 'up/down move   space tick   a all   enter ok   esc cancel' } else { 'up/down move   enter ok   esc cancel' }
  $draw = {
    if ($pos -lt $off) { $off = $pos } elseif ($pos -ge $off + $h) { $off = $pos - $h + 1 }
    Write-Host ("  $Title").PadRight($w) -ForegroundColor Blue
    for ($r = 0; $r -lt $h; $r++) {
      $i = $off + $r
      $more = if ($r -eq 0 -and $off -gt 0) { '^' } elseif ($r -eq $h - 1 -and $off + $h -lt $n) { 'v' } else { ' ' }
      $box = if (-not $Multi) { '' } elseif ($sel[$i]) { '[x] ' } else { '[ ] ' }
      $text = '  {0}{1} {2}{3}' -f $more, $(if ($i -eq $pos) { '>' } else { ' ' }), $box, $Items[$i]
      if ($text.Length -gt $w) { $text = $text.Substring(0, $w) }
      $note = if ($Notes[$i]) { '   ' + $Notes[$i] } else { '' }
      $room = $w - $text.Length
      if ($note.Length -gt $room) { $note = $note.Substring(0, $room) }
      $color = if ($i -eq $pos) { 'Cyan' } elseif ($sel[$i]) { 'Green' } else { 'Gray' }
      Write-Host $text -NoNewline -ForegroundColor $color
      Write-Host $note.PadRight($room) -ForegroundColor DarkGray
    }
    Write-Host ('  ' + $help).PadRight($w) -ForegroundColor DarkGray
  }

  Write-Host ''
  $cursor = $true
  try { $cursor = [Console]::CursorVisible; [Console]::CursorVisible = $false } catch { $cursor = $true }
  $result = $null
  try {
    . $draw
    $top = [Console]::CursorTop - ($h + 2)   # after any scrolling the first draw caused
    while ($true) {
      $k = [Console]::ReadKey($true)
      $c = $k.KeyChar
      if ($k.Key -eq 'UpArrow' -or $c -eq 'k') { $pos = ($pos - 1 + $n) % $n }
      elseif ($k.Key -eq 'DownArrow' -or $c -eq 'j') { $pos = ($pos + 1) % $n }
      elseif ($k.Key -eq 'PageUp') { $pos = [Math]::Max(0, $pos - $h) }
      elseif ($k.Key -eq 'PageDown') { $pos = [Math]::Min($n - 1, $pos + $h) }
      elseif ($k.Key -eq 'Home') { $pos = 0 }
      elseif ($k.Key -eq 'End') { $pos = $n - 1 }
      elseif ($Multi -and $k.Key -eq 'Spacebar') { $sel[$pos] = -not $sel[$pos] }
      elseif ($Multi -and $c -eq 'a') { $on = $sel -notcontains $false; for ($i = 0; $i -lt $n; $i++) { $sel[$i] = -not $on } }
      elseif ($k.Key -eq 'Enter') {
        $result = if ($Multi) { , [int[]]@(for ($i = 0; $i -lt $n; $i++) { if ($sel[$i]) { $i } }) } else { $pos }
        break
      }
      elseif ($k.Key -eq 'Escape' -or $c -eq 'q') { break }
      [Console]::SetCursorPosition(0, $top); . $draw
    }
  }
  finally { try { [Console]::CursorVisible = $cursor } catch { $null = $_ } }

  # fold the menu into one line: title + what was picked
  [Console]::SetCursorPosition(0, $top)
  for ($r = 0; $r -lt $h + 2; $r++) { Write-Host (' ' * $w) }
  [Console]::SetCursorPosition(0, $top)
  $picked = if ($null -eq $result) { 'cancelled' } elseif ($Multi) { if ($result.Count) { ($result | ForEach-Object { ($Items[$_] -split '\s{2,}')[0].Trim() }) -join ', ' } else { 'none' } } else { $Items[$result].Trim() }
  Write-Host "  $Title " -NoNewline -ForegroundColor Blue; Write-Host $picked -ForegroundColor Green
  if ($Multi -and $null -ne $result) { return , $result }
  $result
}

# --- Stacks and versions ---

# packages/stacks.txt -> ordered name -> @{ desc; apps }. An app line is
#   id[|id2|...]  command  [exclusive]
# ids joined by | are release lines of one app (Node LTS | Node 22 | ...), the first is the default.
# id:label names a line in menus (else the part of the id that differs). exclusive: only one line
# can be installed at a time (they share a folder), so switching removes the other.
function Read-Stacks([string]$Path) {
  $stacks = [ordered]@{}; $cur = $null
  foreach ($l in Get-Content $Path) {
    $t = $l.Trim()
    if ($t -match '^\[(\w+)\]\s*(.*)$') { $cur = $Matches[1]; $stacks[$cur] = @{ desc = $Matches[2]; apps = @() }; continue }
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
    $stacks[$cur].apps += [pscustomobject]@{ alts = $alts; cmd = $f[1]; exclusive = ($f -contains 'exclusive') }
  }
  $stacks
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

# Versions winget offers for an id, newest first
function Get-AppVersions([string]$Id) {
  $ErrorActionPreference = 'Continue'   # winget on stderr is not fatal here
  $out = winget show --id $Id -e --versions --accept-source-agreements --disable-interactivity 2>$null
  $past = $false
  foreach ($l in $out) { $t = "$l".Trim(); if ($t -match '^-{3,}$') { $past = $true } elseif ($past -and $t -match '^\d[\w.+-]*$') { $t } }
}

# The installed version of a winget id, or $null
function Get-InstalledVersion([string]$Id) {
  $ErrorActionPreference = 'Continue'   # winget on stderr is not fatal here
  $out = winget list --id $Id -e --accept-source-agreements --disable-interactivity 2>$null
  foreach ($l in $out) { if ("$l" -match "(?:^|\s)$([regex]::Escape($Id))\s+(\S+)") { return $Matches[1] } }
  $null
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
