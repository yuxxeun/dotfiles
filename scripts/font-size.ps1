# Set the font size for Windows Terminal (config/terminal.json) and the Git Bash window (config/minttyrc).
param([Parameter(Mandatory)][ValidateRange(8, 40)][int]$Size)
$dot = Split-Path $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)

$wt = "$dot\config\terminal.json"
$text = [IO.File]::ReadAllText($wt) -replace '("size":\s*)\d+', "`${1}$Size"
[IO.File]::WriteAllText($wt, $text, $utf8)

$mt = "$dot\config\minttyrc"
$text = [IO.File]::ReadAllText($mt) -replace '(?m)^FontHeight=\d+', "FontHeight=$Size"
[IO.File]::WriteAllText($mt, $text, $utf8)

Write-Host "Font size -> $Size (Windows Terminal + Git Bash)" -ForegroundColor Magenta
