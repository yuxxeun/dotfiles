<#
  Colour theme, per machine: Catppuccin flavours, Rose Pine, Nord, Everforest, Kanagawa, Tokyo Night. Colours come from config/themes.json only.
    theme.ps1              list the flavours, current one marked
    theme.ps1 nord         pick one (written to config/theme.local; `dot theme` then re-applies)
    theme.ps1 -Get         the current theme as an object (used by install.ps1, console.ps1, editors.ps1)
    theme.ps1 -Starship    write the prompt config with the current palette (the shells call this
                           when config/starship.toml is newer than the generated copy)
#>
param([string]$Name, [switch]$Get, [switch]$Starship)
$dot = Split-Path $PSScriptRoot
$local = "$dot\config\theme.local"
$all = [IO.File]::ReadAllText("$dot\config\themes.json") | ConvertFrom-Json   # UTF-8 (Frapp$([char]0xE9)); Get-Content would misread it on PowerShell 5.1
$keys = @($all.PSObject.Properties.Name | Where-Object { $_ -notlike '_*' })
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Get-Theme {
  $k = if (Test-Path $local) { (Get-Content $local -TotalCount 1).Trim().ToLower() } else { 'mocha' }
  if ($keys -notcontains $k) { $k = 'mocha' }
  $p = $all.$k
  # 16 terminal colours. Dark flavours: dim surfaces for black, light text for white; Latte the other way round.
  $black, $white, $bBlack, $bWhite = if ($p.dark) { $p.surface1, $p.subtext1, $p.surface2, $p.subtext0 } else { $p.subtext1, $p.surface2, $p.subtext0, $p.surface1 }
  [pscustomobject]@{
    Key = $k; Name = $p.name; Label = $p.label; Dark = [bool]$p.dark; P = $p
    Catppuccin = -not $p.scheme
    Scheme = $(if ($p.scheme) { $p.scheme } else { "Catppuccin $($p.name)" })   # name in Windows Terminal
    VsTheme = $(if ($p.vscode) { $p.vscode } else { "Catppuccin $($p.label)" })  # name in VS Code
    VsExt = $(if ($p.vscodeExt) { $p.vscodeExt } else { 'Catppuccin.catppuccin-vsc' })
    AllSchemes = @($keys | ForEach-Object { if ($all.$_.scheme) { $all.$_.scheme } else { "Catppuccin $($all.$_.name)" } })
    Ansi = @($black, $p.red, $p.green, $p.yellow, $p.blue, $p.mauve, $p.teal, $white,
             $bBlack, $p.red, $p.green, $p.yellow, $p.blue, $p.mauve, $p.teal, $bWhite)
  }
}

function Write-Starship($t) {
  # same prompt, palette swapped: copy of config/starship.toml with a [palettes.theme] block
  $src = [IO.File]::ReadAllText("$dot\config\starship.toml")
  $src = [regex]::Replace($src, '(?m)^palette\s*=.*$', 'palette = "theme"')
  if ($t.P.symbols) {   # a theme's own prompt symbols, and no folder icons between them
    foreach ($s in $t.P.symbols.PSObject.Properties) { $src = $src.Replace($s.Name, $s.Value) }
    $src = [regex]::Replace($src, '(?ms)^\[directory\.substitutions\].*?(?=^\[)', '')
  }
  $block = "`n[palettes.theme]   # $($t.Scheme), from config/themes.json`n" + (($t.P.PSObject.Properties | Where-Object { $_.Value -is [string] -and $_.Value -like '#*' } | ForEach-Object { "$($_.Name) = `"$($_.Value)`"" }) -join "`n") + "`n"
  $out = "$env:LOCALAPPDATA\dotfiles\starship.toml"
  New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
  [IO.File]::WriteAllText($out, $src + $block, $utf8)
  $out
}

if ($Get) { return Get-Theme }
if ($Starship) { Write-Starship (Get-Theme) | Out-Null; return }

if ($Name) {
  $Name = $Name.ToLower().Replace([string][char]0xE9, 'e')   # frappé -> frappe
  if ($keys -notcontains $Name) { Write-Host "  Pick one of: $($keys -join ', ')" -ForegroundColor Red; exit 1 }
  Set-Content $local $Name
  Write-Host "Theme: $($all.$Name.label)" -ForegroundColor Magenta
  return
}

# list with a swatch of each flavour
$cur = (Get-Theme).Key
$esc = [char]27
function Swatch($hex) { $r = [Convert]::ToInt32($hex.Substring(1, 2), 16); $g = [Convert]::ToInt32($hex.Substring(3, 2), 16); $b = [Convert]::ToInt32($hex.Substring(5, 2), 16); "$esc[48;2;$r;$g;${b}m  $esc[0m" }
Write-Host "`nThemes  (dot theme <name>)" -ForegroundColor Magenta
$moon = [char]::ConvertFromUtf32(0xF0594); $sun = [char]::ConvertFromUtf32(0xF0599)   # nf-md weather-night / weather-sunny
foreach ($group in @(@{ Dark = $true; Title = "$moon  Gelap (dark)" }, @{ Dark = $false; Title = "$sun  Terang (light)" })) {
  Write-Host "`n  $($group.Title)" -ForegroundColor $(if ($group.Dark) { 'Blue' } else { 'Yellow' })
  foreach ($k in $keys | Where-Object { [bool]$all.$_.dark -eq $group.Dark }) {
    $p = $all.$k
    $mark = if ($k -eq $cur) { '>' } else { ' ' }
    $sw = ($p.base, $p.surface1, $p.text, $p.red, $p.peach, $p.yellow, $p.green, $p.teal, $p.blue, $p.mauve | ForEach-Object { Swatch $_ }) -join ''
    $label = if ($p.scheme) { $p.label } else { "Catppuccin $($p.label)" }
    if ($p.from) { $label += "  ($($p.from))" }
    Write-Host ("  {0} {1,-17} {2}  {3}" -f $mark, $k, $sw, $label)
  }
}
