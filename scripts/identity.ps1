<#
  Git identities (name + email), kept in ~/.config/git/identities, never in this repo.
    identity.ps1                                   list them, and which one applies here
    identity.ps1 add <name> "<Full Name>" <email>            default for every repo
    identity.ps1 add <name> "<Full Name>" <email> <folder>   for every repo under <folder>
    identity.ps1 use <name>                        just for the repo you're in
    identity.ps1 rm <name>                         delete it (and its folder rules)
#>
param([string]$Action = 'list', [string]$Name, [string]$FullName, [string]$Email, [string]$Folder, [string]$Cwd = $PWD.Path)
$ErrorActionPreference = 'Continue'   # git writes notes to stderr; Windows PowerShell would treat them as fatal
$dir = Join-Path $HOME '.config\git\identities'
function Say($m, $c = 'DarkGray') { Write-Host "  $m" -ForegroundColor $c }
function Get-IdFile($n) { Join-Path $dir "$n.gitconfig" }
function Fwd($p) { $p -replace '\\', '/' }
function Read-Id($file) {
  [pscustomobject]@{
    id = [IO.Path]::GetFileNameWithoutExtension($file)
    name = (git config -f $file user.name)
    email = (git config -f $file user.email)
    file = $file
  }
}
# includeIf rules in ~/.gitconfig: key -> folder, value -> identity file
function Get-Rules {
  $lines = git config --global --get-regexp '^includeif\.gitdir/i:.*\.path$' 2>$null
  foreach ($l in $lines) {
    $key, $val = $l -split ' ', 2
    [pscustomobject]@{ key = $key; folder = ($key -replace '^includeif\.gitdir/i:', '' -replace '\.path$', ''); file = $val }
  }
}
function Need($v, $what) { if (-not $v) { throw "Missing $what. Usage: dot identity add <name> `"<Full Name>`" <email> [folder]" } }

switch ($Action) {
  'add' {
    Need $Name 'name'; Need $FullName 'full name'; Need $Email 'email'
    if ($Name -notmatch '^[\w-]+$') { throw "Use letters, digits, - or _ for the identity name (got '$Name')." }
    if ($Email -notmatch '^[^@\s]+@[^@\s]+$') { throw "'$Email' doesn't look like an email address." }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $file = Get-IdFile $Name
    git config -f $file user.name $FullName
    git config -f $file user.email $Email
    if ($Folder) {
      $full = if ([IO.Path]::IsPathRooted($Folder)) { $Folder } else { Join-Path $Cwd $Folder }
      if ($Folder -like '~*') { $full = Join-Path $HOME $Folder.Substring(1).TrimStart('\', '/') }
      $full = (Fwd ([IO.Path]::GetFullPath($full))).TrimEnd('/') + '/'
      git config --global "includeIf.gitdir/i:$full.path" (Fwd $file)
      Say "identity '$Name' ($FullName <$Email>) for repos under $full" Green
    } else {
      git config --global user.name $FullName
      git config --global user.email $Email
      Say "identity '$Name' ($FullName <$Email>) is now the default" Green
    }
  }
  'use' {
    Need $Name 'name'
    $file = Get-IdFile $Name
    if (-not (Test-Path $file)) { throw "No identity '$Name'. See: dot identity" }
    $root = git -C $Cwd rev-parse --show-toplevel 2>$null
    if (-not $root) { throw "$Cwd is not inside a git repo." }
    $i = Read-Id $file
    git -C $Cwd config --local user.name $i.name
    git -C $Cwd config --local user.email $i.email
    Say "$root now commits as $($i.name) <$($i.email)>" Green
  }
  { $_ -in 'rm', 'remove' } {
    Need $Name 'name'
    $file = Get-IdFile $Name
    if (-not (Test-Path $file)) { throw "No identity '$Name'." }
    foreach ($r in Get-Rules | Where-Object { (Fwd $_.file) -eq (Fwd $file) }) { git config --global --unset $r.key }
    Remove-Item $file
    Say "identity '$Name' removed" Green
  }
  'list' {
    $ids = @(Get-ChildItem $dir -Filter *.gitconfig -ErrorAction SilentlyContinue | ForEach-Object { Read-Id $_.FullName })
    $rules = @(Get-Rules)
    $defEmail = git config --global user.email
    Write-Host "`nGit identities" -ForegroundColor Magenta
    if (-not $ids) { Say 'none yet. Add one:  dot identity add personal "Your Name" you@mail.com' }
    foreach ($i in $ids) {
      $where = @($rules | Where-Object { (Fwd $_.file) -eq (Fwd $i.file) } | ForEach-Object folder)
      $tag = if ($where) { 'in ' + ($where -join ', ') } elseif ($i.email -eq $defEmail) { 'default' } else { '' }
      Write-Host ('  {0,-12} {1} <{2}>  ' -f $i.id, $i.name, $i.email) -NoNewline
      Write-Host $tag -ForegroundColor Blue
    }
    $here = git -C $Cwd config user.email 2>$null
    if (git -C $Cwd rev-parse --git-dir 2>$null) {
      Write-Host "`n  this repo commits as: $(git -C $Cwd config user.name) <$here>" -ForegroundColor DarkGray
    } elseif (-not $defEmail) {
      Write-Host "`n  ! no default email: commits will fail until you add one" -ForegroundColor Yellow
    }
  }
  default { throw "Unknown action '$Action'. Use: list, add, use, rm" }
}
