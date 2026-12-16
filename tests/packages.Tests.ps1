# Pester 5+: scripts/packages.ps1 from the command line, in a copy of the repo, as dry runs
# (nothing is installed, nothing is written).  Run: Invoke-Pester tests
BeforeAll {
  $root = Join-Path $TestDrive 'dot'
  New-Item -ItemType Directory -Force $root | Out-Null
  Copy-Item "$PSScriptRoot\..\scripts", "$PSScriptRoot\..\packages" $root -Recurse
  Remove-Item "$root\packages\*.local" -ErrorAction SilentlyContinue
  # Windows PowerShell 5.1, like `dot`; stdin from nowhere, so no menus
  function Invoke-Stack([string[]]$Arguments) {
    $out = '' | & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$root\scripts\packages.ps1" @Arguments 2>&1 | Out-String
    [pscustomobject]@{ out = $out; code = $LASTEXITCODE }
  }
}

Describe 'dot stack (dry run)' {
  It 'picks release lines from name@line' {
    $r = Invoke-Stack node@22, python@3.12, java@21, dotnet@8, -DryRun
    $r.code | Should -Be 0
    foreach ($id in 'OpenJS.NodeJS.22', 'Python.Python.3.12', 'EclipseAdoptium.Temurin.21.JDK', 'Microsoft.DotNet.SDK.8') { $r.out | Should -Match ([regex]::Escape($id)) }
    $r.out | Should -Match 'dry run'
  }
  It 'sets pnpm up through Corepack' {
    (Invoke-Stack node, -DryRun).out | Should -Match 'pnpm.*Corepack'
  }
  It 'fails on an unknown stack' {
    $r = Invoke-Stack nosuch@1, -DryRun
    $r.code | Should -Be 1
    $r.out | Should -Match 'Unknown stack'
  }
  It 'lists the stacks and the manager' {
    $r = Invoke-Stack list
    $r.out | Should -Match 'from: winget'
    $r.out | Should -Match 'node\s+Node\.js'
  }
  It 'with the mise manager, asks mise for the line' {
    Set-Content "$root\packages\manager.local" 'mise'
    try {
      $r = Invoke-Stack node@22, java@21, bun, -DryRun
      $r.out | Should -Match 'mise use -g node@22'
      $r.out | Should -Match 'mise use -g java@temurin-21'
      $r.out | Should -Match 'mise use -g bun@latest'
    }
    finally { Remove-Item "$root\packages\manager.local" }
  }
  It 'manager rejects anything but mise or winget' { (Invoke-Stack manager, brew).code | Should -Be 1 }
  It 'rm needs a known stack' { (Invoke-Stack rm, nosuch).code | Should -Be 1 }
  It 'upgrade needs known stacks' {
    $r = Invoke-Stack upgrade, nosuch
    $r.code | Should -Be 1
    $r.out | Should -Match 'Unknown stack'
  }
  It 'auto tells the mode, takes check / install / off / on, and rejects the rest' {
    (Invoke-Stack auto).out | Should -Match '^\s*check'
    (Invoke-Stack auto, on, -DryRun).out | Should -Match 'check'
    (Invoke-Stack auto, install, -DryRun).out | Should -Match 'admin'
    (Invoke-Stack auto, sometimes).code | Should -Be 1
  }
  It 'wrote nothing' {
    @(Get-ChildItem "$root\packages\*.local").Count | Should -Be 0
  }
}
