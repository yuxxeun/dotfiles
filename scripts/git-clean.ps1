# Delete local branches that are merged into the main branch, or whose remote branch is gone.
# Never touches the current branch or main/master/develop. Asks before deleting.
param([string]$Repo = $PWD.Path)
$ErrorActionPreference = 'Continue'   # git writes notes to stderr; Windows PowerShell would treat them as fatal
if (-not (git -C $Repo rev-parse --git-dir 2>$null)) { Write-Host "  $Repo is not inside a git repo." -ForegroundColor Red; exit 1 }

git -C $Repo fetch --prune --quiet 2>$null
$current = git -C $Repo branch --show-current
$main = (git -C $Repo symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>$null) -replace '^origin/', ''
if (-not $main) { $main = @('main', 'master') | Where-Object { git -C $Repo rev-parse --verify --quiet "refs/heads/$_" } | Select-Object -First 1 }
$keep = @($current, $main, 'main', 'master', 'develop') | Where-Object { $_ }

$merged = @(git -C $Repo branch --format='%(refname:short)' --merged $main 2>$null)
$gone = @(git -C $Repo for-each-ref --format='%(refname:short) %(upstream:track)' refs/heads | Where-Object { $_ -match ' \[gone\]$' } | ForEach-Object { ($_ -split ' ')[0] })
$list = @($merged + $gone | Where-Object { $_ -and $keep -notcontains $_ } | Select-Object -Unique)

if (-not $list) { Write-Host '  nothing to clean' -ForegroundColor Green; return }
Write-Host "`n  Branches to delete ($main = main branch):" -ForegroundColor Magenta
foreach ($b in $list) {
  $why = if ($gone -contains $b) { 'gone on remote' } else { 'merged' }
  Write-Host ('    {0,-40} {1}' -f $b, $why) -ForegroundColor DarkGray
}
if ((Read-Host "`n  Delete these $($list.Count) branch(es)? [y/N]") -notmatch '^(y|ya|yes)$') { Write-Host '  kept' -ForegroundColor DarkGray; return }
foreach ($b in $list) { git -C $Repo branch -D $b | Out-Null; Write-Host "  deleted $b" -ForegroundColor DarkGray }
