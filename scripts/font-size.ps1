# Set the font size for Windows Terminal (terminal/settings.json) and the Git Bash window (mintty/minttyrc).
param([Parameter(Mandatory)][ValidateRange(8, 40)][int]$Size)
$dot = Split-Path $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)

$wt = "$dot\terminal\settings.json"
$text = [IO.File]::ReadAllText($wt) -replace '("size":\s*)\d+', "`${1}$Size"
[IO.File]::WriteAllText($wt, $text, $utf8)

$mt = "$dot\mintty\minttyrc"
$text = [IO.File]::ReadAllText($mt) -replace '(?m)^FontHeight=\d+', "FontHeight=$Size"
[IO.File]::WriteAllText($mt, $text, $utf8)

Write-Host "Font size -> $Size (Windows Terminal + Git Bash)" -ForegroundColor Magenta
