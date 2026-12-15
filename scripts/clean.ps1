<#
  Free disk space: package-manager caches, old temp files, the Recycle Bin.
  Shows what it found and how big it is, then asks before deleting anything.
  Caches only hold downloads: tools fetch them again when needed. Projects are never touched.
    clean.ps1          scan, then ask
    clean.ps1 -Yes     no question (for scripts)
#>
param([switch]$Yes)
$ErrorActionPreference = 'Continue'
function Has($c) { [bool](Get-Command $c -ErrorAction SilentlyContinue) }
function Get-Size($path, [int]$OlderThanDays = 0) {
  if (-not $path -or -not (Test-Path $path)) { return 0 }
  $cut = (Get-Date).AddDays(-$OlderThanDays)
  $sum = 0
  Get-ChildItem $path -Recurse -Force -File -ErrorAction SilentlyContinue |
    Where-Object { $OlderThanDays -eq 0 -or $_.LastWriteTime -lt $cut } | ForEach-Object { $sum += $_.Length }
  $sum
}
function Format-Size($b) { if ($b -ge 1GB) { '{0:N1} GB' -f ($b / 1GB) } elseif ($b -ge 1MB) { '{0:N0} MB' -f ($b / 1MB) } else { '{0:N0} KB' -f ($b / 1KB) } }
function Clear-Folder($path, [int]$OlderThanDays = 0) {
  $cut = (Get-Date).AddDays(-$OlderThanDays)
  Get-ChildItem $path -Force -ErrorAction SilentlyContinue |
    Where-Object { $OlderThanDays -eq 0 -or $_.LastWriteTime -lt $cut } |
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue   # files in use are skipped
}

$L = $env:LOCALAPPDATA
$items = @(
  @{ name = 'npm cache';       path = "$L\npm-cache";                 run = { if (Has npm) { npm cache clean --force 2>&1 | Out-Null } else { Clear-Folder "$L\npm-cache" } } }
  @{ name = 'pnpm store (unused packages)'; path = $null;             run = { pnpm store prune 2>&1 | Out-Null }; tool = 'pnpm' }
  @{ name = 'yarn cache';      path = "$L\Yarn\Cache";                run = { if (Has yarn) { yarn cache clean 2>&1 | Out-Null } else { Clear-Folder "$L\Yarn\Cache" } } }
  @{ name = 'bun cache';       path = "$HOME\.bun\install\cache";     run = { if (Has bun) { bun pm cache rm 2>&1 | Out-Null } else { Clear-Folder "$HOME\.bun\install\cache" } } }
  @{ name = 'pip cache';       path = "$L\pip\cache";                 run = { if (Has pip) { pip cache purge 2>&1 | Out-Null } else { Clear-Folder "$L\pip\cache" } } }
  @{ name = 'uv cache';        path = "$L\uv\cache";                  run = { if (Has uv) { uv cache clean 2>&1 | Out-Null } else { Clear-Folder "$L\uv\cache" } } }
  @{ name = 'Go build cache';  path = "$L\go-build";                  run = { if (Has go) { go clean -cache 2>&1 | Out-Null } else { Clear-Folder "$L\go-build" } } }
  @{ name = 'winget downloads'; path = "$env:TEMP\WinGet";            run = { Clear-Folder "$env:TEMP\WinGet" } }
  @{ name = 'crash dumps';     path = "$L\CrashDumps";                run = { Clear-Folder "$L\CrashDumps" } }
  @{ name = 'temp files older than 2 days'; path = $env:TEMP; days = 2; run = { Clear-Folder $env:TEMP 2 } }
)

Write-Host "`nScanning..." -ForegroundColor DarkGray
$found = @()
foreach ($i in $items) {
  if ($i.tool -and -not (Has $i.tool)) { continue }
  if ($i.tool -eq 'pnpm') {
    $store = (pnpm store path 2>$null | Select-Object -Last 1)
    $i.size = 0; $i.note = if ($store) { "store: $store" } else { '' }
    $found += $i; continue
  }
  $days = if ($i.days) { $i.days } else { 0 }
  $i.size = Get-Size $i.path $days
  if ($i.size -gt 1MB) { $found += $i }
}
# Recycle Bin, all drives
$bin = (New-Object -ComObject Shell.Application).NameSpace(10)
$binSize = 0; foreach ($x in $bin.Items()) { $binSize += $x.Size }
if ($binSize -gt 1MB) { $found += @{ name = 'Recycle Bin (gone for good)'; size = $binSize; run = { Clear-RecycleBin -Force -ErrorAction SilentlyContinue } } }

if (-not $found) { Write-Host '  Nothing worth cleaning.' -ForegroundColor Green; return }
Write-Host "`nCan be cleaned:" -ForegroundColor Magenta
$total = 0
foreach ($f in $found) {
  $total += $f.size
  $s = if ($f.size) { Format-Size $f.size } else { '?' }
  Write-Host ('  {0,10}  {1}' -f $s, $f.name) -NoNewline
  if ($f.note) { Write-Host "  ($($f.note))" -ForegroundColor DarkGray } else { Write-Host '' }
}
Write-Host ('  {0,10}  total' -f (Format-Size $total)) -ForegroundColor Blue

$drives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -gt 0 }
$before = @{}; foreach ($d in $drives) { $before[$d.Name] = $d.Free }
if (-not $Yes -and (Read-Host "`n  Clean all of this? [y/N]") -notmatch '^(y|ya|yes)$') { Write-Host '  Nothing deleted.' -ForegroundColor DarkGray; return }

foreach ($f in $found) { Write-Host "  cleaning $($f.name)..." -ForegroundColor DarkGray; & $f.run }
Write-Host ''
foreach ($d in Get-PSDrive -PSProvider FileSystem | Where-Object { $before.ContainsKey($_.Name) }) {
  $freed = $d.Free - $before[$d.Name]
  $pct = [math]::Round(100 * $d.Used / ($d.Used + $d.Free))
  Write-Host ('  {0}:  {1} free ({2}% used){3}' -f $d.Name, (Format-Size $d.Free), $pct, $(if ($freed -gt 1MB) { ", freed $(Format-Size $freed)" })) -ForegroundColor Green
}
