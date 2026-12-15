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
