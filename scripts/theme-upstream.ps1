# Compare config/themes.json with where its colours come from, so the themes don't quietly go stale.
#   theme-upstream.ps1             report: changed colours, new or removed Omarchy themes, missing VS Code extensions
#   theme-upstream.ps1 -Fix        also write the changed colours into config/themes.json
#   theme-upstream.ps1 -Markdown f also write the report as Markdown to f (the weekly workflow shows it)
# Checked: the 4 Catppuccin flavours (catppuccin/palette), every theme marked "from": "omarchy" (Omarchy's
# themes/<name>/colors.toml, mapped the same way as when they were added), and every vscodeExt in the marketplace.
# "kept": true = Omarchy dropped the theme and we keep it on purpose: not reported any more.
# Rose Pine, Nord, Everforest, Kanagawa and Tokyo Night have fixed palettes and are not checked.
param([switch]$Fix, [string]$Markdown)
$ErrorActionPreference = 'Stop'
$dot = Split-Path $PSScriptRoot
$file = "$dot/config/themes.json"   # "/" works on Windows and on the Linux runner
$text = [IO.File]::ReadAllText($file)
$themes = $text | ConvertFrom-Json
$keys = $themes.PSObject.Properties.Name | Where-Object { $_ -notlike '_*' }
$names = 'rosewater', 'flamingo', 'pink', 'mauve', 'red', 'maroon', 'peach', 'yellow', 'green', 'teal', 'sky', 'sapphire', 'blue',
         'lavender', 'text', 'subtext1', 'subtext0', 'overlay2', 'overlay1', 'overlay0', 'surface2', 'surface1', 'surface0', 'base', 'mantle', 'crust'
$headers = @{ 'User-Agent' = 'dotfiles-theme-check' }
if ($env:GITHUB_TOKEN) { $headers.Authorization = "Bearer $env:GITHUB_TOKEN" }   # more API calls per hour in CI
function Get-Web($url) { Invoke-RestMethod -Uri $url -Headers $headers -TimeoutSec 30 }

$changes = [ordered]@{}   # theme -> list of "colour: ours -> upstream"
$notes = New-Object System.Collections.Generic.List[string]
function Compare-Palette($key, $want) {
  $diff = foreach ($n in $names) {
    $ours = "$($themes.$key.$n)".ToLower(); $up = "$($want[$n])".ToLower()
    if ($up -and $ours -ne $up) { [pscustomobject]@{ Name = $n; Ours = $ours; Up = $up } }
  }
  if ($diff) { $changes[$key] = @($diff) }
}

# ── Catppuccin ──
try {
  $cp = Get-Web 'https://raw.githubusercontent.com/catppuccin/palette/main/palette.json'
  foreach ($k in 'latte', 'frappe', 'macchiato', 'mocha') {
    $want = @{}; foreach ($n in $names) { $want[$n] = $cp.$k.colors.$n.hex }
    Compare-Palette $k $want
  }
} catch { $notes.Add("Catppuccin palette could not be read: $($_.Exception.Message)") }

# ── Omarchy ──
function Mix($a, $b, $f) {   # a colour between a and b (f = 0..1), as when the themes were converted
  $x = 1, 3, 5 | ForEach-Object { [Convert]::ToInt32($a.Substring($_, 2), 16) }
  $y = 1, 3, 5 | ForEach-Object { [Convert]::ToInt32($b.Substring($_, 2), 16) }
  '#' + ((0..2 | ForEach-Object { '{0:x2}' -f [int][math]::Round($x[$_] + ($y[$_] - $x[$_]) * $f) }) -join '')
}
function ConvertFrom-Omarchy($toml) {
  $c = @{}
  foreach ($m in [regex]::Matches($toml, '(?m)^\s*([a-z_]+)\s*=\s*"(#[0-9A-Fa-f]{6})"')) { $c[$m.Groups[1].Value] = $m.Groups[2].Value.ToLower() }
  function G { foreach ($k in $args) { if ($c[$k]) { return $c[$k] } } }
  @{
    rosewater = G accent; flamingo = G bright_red; pink = G bright_magenta; mauve = G magenta
    red = G red; maroon = G bright_red; peach = G orange bright_yellow; yellow = G yellow
    green = G green; teal = G cyan; sky = G bright_cyan; sapphire = G cyan; blue = G blue
    lavender = G bright_blue; text = G foreground; subtext1 = G light_foreground
    subtext0 = Mix (G light_foreground) (G dark_foreground) 0.5
    overlay2 = Mix (G dark_foreground) (G light_foreground) 0.3; overlay1 = G dark_foreground
    overlay0 = Mix (G dark_foreground) (G muted) 0.5
    surface2 = G muted; surface1 = G selection; surface0 = G lighter_background
    base = G background; mantle = G dark_background; crust = G darker_background
  }
}
$newThemes = @(); $goneThemes = @(); $omarchyTree = 'https://github.com/basecamp/omarchy/tree/HEAD/themes'
try {
  $repo = Get-Web 'https://api.github.com/repos/basecamp/omarchy'   # moved repos redirect; this gives the current name
  $omarchyTree = "https://github.com/$($repo.full_name)/tree/$($repo.default_branch)/themes"
  $upstream = @((Get-Web "https://api.github.com/repos/$($repo.full_name)/contents/themes?ref=$($repo.default_branch)") |
    Where-Object type -eq 'dir' | ForEach-Object name)
  $ours = @($keys | Where-Object { $themes.$_.from -eq 'omarchy' })
  # Omarchy themes we carry under our own name, from their original source
  $alias = 'catppuccin', 'catppuccin-latte', 'everforest', 'kanagawa', 'nord', 'rose-pine', 'tokyo-night'
  $newThemes = @($upstream | Where-Object { $ours -notcontains $_ -and $alias -notcontains $_ })
  $goneThemes = @($ours | Where-Object { $upstream -notcontains $_ -and -not $themes.$_.kept })
  foreach ($k in $ours | Where-Object { $upstream -contains $_ }) {
    $toml = Get-Web "https://raw.githubusercontent.com/$($repo.full_name)/$($repo.default_branch)/themes/$k/colors.toml"
    Compare-Palette $k (ConvertFrom-Omarchy $toml)
  }
} catch { $notes.Add("Omarchy themes could not be read: $($_.Exception.Message)") }

# ── VS Code extensions ──
$missingExt = @()
foreach ($x in @($keys | ForEach-Object { $themes.$_.vscodeExt } | Where-Object { $_ }) + 'Catppuccin.catppuccin-vsc-icons' | Select-Object -Unique) {
  try {
    $body = @{ filters = @(@{ criteria = @(@{ filterType = 7; value = $x }) }); flags = 0 } | ConvertTo-Json -Depth 6
    $r = Invoke-RestMethod -Method Post -Uri 'https://marketplace.visualstudio.com/_apis/public/gallery/extensionquery' -TimeoutSec 30 `
      -ContentType 'application/json' -Headers @{ Accept = 'application/json;api-version=3.0-preview.1' } -Body $body
    if (-not $r.results[0].extensions) { $missingExt += $x }
  } catch { $notes.Add("VS Code marketplace could not be asked about ${x}: $($_.Exception.Message)") }
}

# ── report ──
$found = $changes.Count + $newThemes.Count + $goneThemes.Count + $missingExt.Count
$md = New-Object System.Collections.Generic.List[string]
$arrow = [char]0x2192   # non-ASCII as a char code: Windows PowerShell reads this file as ANSI
if ($changes.Count) {
  Write-Host "`nColours changed upstream" -ForegroundColor Magenta; $md.Add("### Colours changed upstream`n")
  foreach ($k in $changes.Keys) {
    Write-Host "  $k" -ForegroundColor Cyan; $md.Add("**$k**`n")
    foreach ($d in $changes[$k]) { Write-Host ("    {0,-10} {1} -> {2}" -f $d.Name, $d.Ours, $d.Up); $md.Add("- ``$($d.Name)``: ``$($d.Ours)`` $arrow ``$($d.Up)``") }
    $md.Add('')
  }
}
if ($newThemes) {
  Write-Host "`nNew Omarchy themes (not in themes.json yet)" -ForegroundColor Magenta; $newThemes | ForEach-Object { Write-Host "  $_" }
  $md.Add("### New Omarchy themes`n"); $newThemes | ForEach-Object { $md.Add("- [$_]($omarchyTree/$_)") }; $md.Add('')
}
if ($goneThemes) {
  Write-Host "`nOmarchy themes no longer upstream" -ForegroundColor Magenta; $goneThemes | ForEach-Object { Write-Host "  $_" }
  $md.Add("### Removed from Omarchy`n"); $goneThemes | ForEach-Object { $md.Add("- $_") }; $md.Add('')
}
if ($missingExt) {
  Write-Host "`nVS Code extensions gone from the marketplace" -ForegroundColor Magenta; $missingExt | ForEach-Object { Write-Host "  $_" }
  $md.Add("### VS Code extensions gone from the marketplace`n"); $missingExt | ForEach-Object { $md.Add("- ``$_``") }; $md.Add('')
}
foreach ($n in $notes) { Write-Host "  ! $n" -ForegroundColor Yellow }
if ($notes) { $md.Add("### Could not check`n"); $notes | ForEach-Object { $md.Add("- $_") }; $md.Add('') }
if (-not $found) { Write-Host "`nThemes match upstream." -ForegroundColor Green }
elseif ($changes.Count) { $md.Add("Run ``dot theme-check -Fix`` to take the new colours, then commit.") }

if ($Markdown) { [IO.File]::WriteAllText($Markdown, ($md -join "`n"), (New-Object Text.UTF8Encoding($false))) }

# ── -Fix: write the upstream colours in place (keeps the file's layout) ──
if ($Fix -and $changes.Count) {
  foreach ($k in $changes.Keys) {
    $start = $text.IndexOf("`"$k`": {"); $end = $text.IndexOf('}', $start)
    $block = $text.Substring($start, $end - $start)
    foreach ($d in $changes[$k]) { $block = [regex]::Replace($block, "(`"$($d.Name)`":\s*`")#[0-9A-Fa-f]{6}(`")", "`${1}$($d.Up)`${2}") }
    $text = $text.Substring(0, $start) + $block + $text.Substring($end)
  }
  $null = $text | ConvertFrom-Json   # still valid JSON
  [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding($false)))
  Write-Host "`nconfig/themes.json updated: $($changes.Count) theme(s). Run dot apply to see them." -ForegroundColor Green
}
exit 0
