# Pester 5+: the stack and version helpers in scripts/lib.ps1.  Run: Invoke-Pester tests
BeforeAll {
  . "$PSScriptRoot\..\scripts\lib.ps1"
  $stacks = Read-Stacks "$PSScriptRoot\..\packages\stacks.txt"
}

Describe 'Read-Stacks' {
  It 'names release lines after the part of the id that differs' {
    ($stacks['node'].apps[0].alts.label) -join ',' | Should -Be 'LTS,24,22,20,current'
    ($stacks['python'].apps[0].alts.label)[0] | Should -Match '^3\.\d+$'
    ($stacks['java'].apps[0].alts.label)[0] | Should -Match '^\d+$'
    ($stacks['dotnet'].apps[0].alts.label)[0] | Should -Match '^\d+$'
  }
  It 'reads exclusive, mise= and corepack/' {
    $node = $stacks['node'].apps[0]
    $node.exclusive | Should -BeTrue
    $node.mise | Should -Be 'node'
    $node.kind | Should -Be 'winget'
    $stacks['node'].apps[1].kind | Should -Be 'corepack'
    $stacks['node'].apps[1].cmd | Should -Be 'pnpm'
    $stacks['java'].apps[0].mise | Should -Be 'java'
    $stacks['java'].apps[0].misePrefix | Should -Be 'temurin-'
    $stacks['rust'].apps[0].mise | Should -BeNullOrEmpty
  }
  It 'parses a file of its own' {
    $f = Join-Path $TestDrive 'stacks.txt'
    Set-Content $f @('# comment', '[demo] Demo stack', 'Vendor.Tool.2.1|Vendor.Tool.2.0:old  tool  exclusive  mise=tool:v', '', 'Other.App  app')
    $s = Read-Stacks $f
    $s['demo'].desc | Should -Be 'Demo stack'
    $s['demo'].apps.Count | Should -Be 2
    ($s['demo'].apps[0].alts.label) -join ',' | Should -Be '2.1,old'
    $s['demo'].apps[0].misePrefix | Should -Be 'v'
    $s['demo'].apps[1].alts[0].label | Should -BeNullOrEmpty
  }
}

Describe 'Version helpers' {
  It 'Compare-Version compares numbers, not text' {
    Compare-Version '3.12.10' '3.12.9' | Should -Be 1
    Compare-Version '1.2' '1.2.0' | Should -Be 0
    Compare-Version '9.0.0' '10.0.0' | Should -Be -1
  }
  It 'Find-Version takes an exact version or the newest match of a prefix' {
    $v = @('22.21.0', '22.20.1', '22.2.0', '20.19.5')
    Find-Version $v '22' | Should -Be '22.21.0'
    Find-Version $v '22.2' | Should -Be '22.2.0'
    Find-Version $v '20.19.5' | Should -Be '20.19.5'
    Find-Version $v '18' | Should -BeNullOrEmpty
  }
  It 'Sort-Version puts the newest first and drops pre-releases' {
    (Sort-Version @('1.2.0', '1.10.0', '1.9.1', '2.0.0-rc.1', '3.15.0a2', '1.10.0')) -join ',' | Should -Be '1.10.0,1.9.1,1.2.0'
    (Sort-Version @('temurin-21.0.5+11', 'temurin-21.0.10+7')) -join ',' | Should -Be 'temurin-21.0.10+7,temurin-21.0.5+11'
  }
  It 'Get-VersionGroups keeps the newest of each major, or of each minor when majors are few' {
    (Get-VersionGroups @('26.1.0', '26.0.0', '24.5.0', '22.9.0') | ForEach-Object version) -join ',' | Should -Be '26.1.0,24.5.0,22.9.0'
    (Get-VersionGroups @('1.4.5', '1.4.4', '1.3.2', '1.2.9') | ForEach-Object line) -join ',' | Should -Be '1.4,1.3,1.2'
  }
}

Describe 'Picks' {
  It 'Resolve-App falls back to the default line' {
    $r = Resolve-App $stacks['node'].apps[0] @{}
    $r.id | Should -Be 'OpenJS.NodeJS.LTS'
    $r.chosen | Should -BeFalse
    $r.version | Should -BeNullOrEmpty
  }
  It 'Resolve-App follows a pinned line and version' {
    $r = Resolve-App $stacks['node'].apps[0] @{ 'OpenJS.NodeJS.22' = '22.21.0' }
    $r.label | Should -Be '22'
    $r.version | Should -Be '22.21.0'
    (Resolve-App $stacks['node'].apps[0] @{ 'OpenJS.NodeJS.20' = 'latest' }).version | Should -BeNullOrEmpty
  }
  It 'Read-Pins / Save-Pins round-trip, and an empty set removes the file' {
    $f = Join-Path $TestDrive 'versions.local'
    Save-Pins $f @{ 'Oven-sh.Bun' = '1.2.23'; 'OpenJS.NodeJS.22' = 'latest' }
    $p = Read-Pins $f
    $p['Oven-sh.Bun'] | Should -Be '1.2.23'
    $p['OpenJS.NodeJS.22'] | Should -Be 'latest'
    Save-Pins $f @{}
    Test-Path $f | Should -BeFalse
  }
}

Describe 'mise' {
  It 'Get-MiseSpec turns a line or version into a mise request' {
    $node = $stacks['node'].apps[0]
    Get-MiseSpec $node (Resolve-App $node @{}) | Should -Be 'node@lts'
    Get-MiseSpec $node (Resolve-App $node @{ 'OpenJS.NodeJS.22' = 'latest' }) | Should -Be 'node@22'
    Get-MiseSpec $node (Resolve-App $node @{ 'OpenJS.NodeJS' = 'latest' }) | Should -Be 'node@latest'
    Get-MiseSpec $node (Resolve-App $node @{ 'OpenJS.NodeJS.22' = '22.21.0' }) | Should -Be 'node@22.21.0'
    $java = $stacks['java'].apps[0]
    Get-MiseSpec $java (Resolve-App $java @{ 'EclipseAdoptium.Temurin.21.JDK' = 'latest' }) | Should -Be 'java@temurin-21'
    Get-MiseSpec $stacks['bun'].apps[0] (Resolve-App $stacks['bun'].apps[0] @{}) | Should -Be 'bun@latest'
  }
  It 'Select-LineVersion keeps the versions of one line' {
    $v = @('26.1.0', '22.21.0', '22.2.0', '220.0.0')
    (Select-LineVersion $stacks['node'].apps[0] '22' $v) -join ',' | Should -Be '22.21.0,22.2.0'
    (Select-LineVersion $stacks['node'].apps[0] 'LTS' $v).Count | Should -Be 4
    $j = @('temurin-25.0.1', 'temurin-21.0.5+11', 'zulu-21.0.1', 'temurin-210.0.0')
    (Select-LineVersion $stacks['java'].apps[0] '21' $j) -join ',' | Should -Be 'temurin-21.0.5+11'
  }
  It 'Test-MiseApp needs the mise manager and a mise= tool' {
    Test-MiseApp $stacks['node'].apps[0] 'mise' | Should -BeTrue
    Test-MiseApp $stacks['node'].apps[0] 'winget' | Should -BeFalse
    Test-MiseApp $stacks['rust'].apps[0] 'mise' | Should -BeFalse
  }
  It 'Get-StackAuto reads packages/auto.local, check by default' {
    New-Item -ItemType Directory -Force "$TestDrive\a\packages" | Out-Null
    Get-StackAuto "$TestDrive\a" | Should -Be 'check'
    Set-Content "$TestDrive\a\packages\auto.local" 'install'
    Get-StackAuto "$TestDrive\a" | Should -Be 'install'
    Set-Content "$TestDrive\a\packages\auto.local" 'nonsense'
    Get-StackAuto "$TestDrive\a" | Should -Be 'check'
  }
  It 'Get-StackManager reads packages/manager.local, winget by default' {
    New-Item -ItemType Directory -Force "$TestDrive\d\packages" | Out-Null
    Get-StackManager "$TestDrive\d" | Should -Be 'winget'
    Set-Content "$TestDrive\d\packages\manager.local" 'mise'
    Get-StackManager "$TestDrive\d" | Should -Be 'mise'
  }
}

Describe 'Version cache' {
  BeforeAll { $script:lad = $env:LOCALAPPDATA; $env:LOCALAPPDATA = "$TestDrive\lad" }
  AfterAll { $env:LOCALAPPDATA = $script:lad }
  It 'asks the source once, then reads the cache' {
    Mock Get-RemoteVersion { @('2.0.0', '1.0.0') }
    (Get-AppVersions 'winget:Some.App') -join ',' | Should -Be '2.0.0,1.0.0'
    (Get-AppVersions 'Some.App') -join ',' | Should -Be '2.0.0,1.0.0'
    Should -Invoke Get-RemoteVersion -Times 1 -Exactly
    Test-Path (Get-VersionCacheFile 'winget:Some.App') | Should -BeTrue
  }
  It 'does not cache an empty answer' {
    Mock Get-RemoteVersion { @() }
    @(Get-AppVersions 'mise:nothing').Count | Should -Be 0
    Test-Path (Get-VersionCacheFile 'mise:nothing') | Should -BeFalse
  }
}

Describe 'Find-MenuItem' {
  It 'ranks items starting with the search first' {
    $items = @('newest  (22.24.0)', '22.24.0', '22.22.1', '22.19.0', '22.1.0')
    (Find-MenuItem $items '22.1') -join ',' | Should -Be '3,4,2'
    (Find-MenuItem $items 'zzz').Count | Should -Be 0
  }
}

Describe 'Read-Jsonc' {
  It 'keeps non-ASCII names and // inside strings, ignores comments and trailing commas' {
    $f = Join-Path $TestDrive 'settings.json'
    $name = 'Caf' + [char]0xE9
    [IO.File]::WriteAllText($f, "{`n  // line`n  /* block */`n  `"name`": `"$name`",`n  `"url`": `"https://aka.ms/x`",`n  `"list`": [1, 2,],`n}", (New-Object Text.UTF8Encoding($false)))
    $s = Read-Jsonc $f
    $s.name | Should -BeExactly $name
    $s.url | Should -Be 'https://aka.ms/x'
    $s.list.Count | Should -Be 2
  }
}

Describe 'Any app by name' {
  BeforeAll {
    $rows = @(ConvertFrom-WingetSearch @(
      'Name                       Id                       Version      Match',
      '---------------------------------------------------------------------',
      'PostgreSQL 9               PostgreSQL.PostgreSQL.9  9.6.24       Tag: postgresql',
      'PostgreSQL 17              PostgreSQL.PostgreSQL.17 17.4         Tag: postgresql',
      'PostgreSQL 18              PostgreSQL.PostgreSQL.18 18.1-2       Tag: postgresql',
      'PostgreSQL 19              PostgreSQL.PostgreSQL.19 19.0-beta1   Tag: postgresql',
      'DBeaver 24 Community       DBeaver.DBeaver          24.1         Tag: postgresql'))
  }
  It 'reads the table by its rows' {
    $rows.Count | Should -Be 5
    $rows[1].name | Should -Be 'PostgreSQL 17'
    $rows[1].id | Should -Be 'PostgreSQL.PostgreSQL.17'
    $rows[1].version | Should -Be '17.4'
  }
  It 'takes a clear match, newest stable line first' {
    $a = @(Group-WingetApp 'postgresql' $rows)
    $a[0].sure | Should -BeTrue
    $a[0].rows.id -join ' ' | Should -Be 'PostgreSQL.PostgreSQL.18 PostgreSQL.PostgreSQL.17 PostgreSQL.PostgreSQL.9'
  }
  It 'does not guess: related apps, or two that fit equally' {
    @(Group-WingetApp 'sql' $rows)[0].sure | Should -BeFalse
    $two = @(ConvertFrom-WingetSearch 'Foo A.foo 1.0', 'Foo B.foo 2.0')
    @(Group-WingetApp 'foo' $two)[0].sure | Should -BeFalse
  }
  It 'keeps custom stacks across a save, and stacks.txt wins' {
    New-Item -ItemType Directory "$TestDrive\packages" -Force | Out-Null
    Set-Content "$TestDrive\packages\stacks.txt" "[go] Go`nGoLang.Go go"
    Set-Content "$TestDrive\packages\custom.local" "[go] other`nX.go go`n[notepad++] Notepad++`nNotepad++.Notepad++ -`n[pg] PG`nP.P.18|P.P.17 pg"
    Save-CustomStacks $TestDrive (Read-AllStacks $TestDrive)
    $s = Read-AllStacks $TestDrive
    $s.Keys -join ' ' | Should -Be 'go notepad++ pg'
    $s['go'].apps[0].alts[0].id | Should -Be 'GoLang.Go'
    $s['notepad++'].apps[0].noCmd | Should -BeTrue
    $s['notepad++'].apps[0].cmd | Should -Be 'notepad++'
    $s['pg'].apps[0].alts.label -join ' ' | Should -Be '18 17'
  }
}

Describe 'Remove-DeadLink' {
  It 'deletes only dead links of that app' {
    $links = "$TestDrive\Links"; $pk = "$TestDrive\WinGet\Packages"
    New-Item -ItemType Directory $links, "$pk\A.live_src", "$pk\A.dead_src", "$pk\B.dead_src" -Force | Out-Null
    foreach ($n in 'A.live', 'A.dead', 'B.dead') {
      Set-Content "$pk\${n}_src\x.exe" 'x'
      New-Item -ItemType SymbolicLink "$links\$n.exe" -Target "$pk\${n}_src\x.exe" | Out-Null
    }
    Set-Content "$links\plain.exe" 'x'
    Remove-Item "$pk\A.dead_src\x.exe", "$pk\B.dead_src\x.exe"
    Remove-DeadLink 'A.live' $links | Should -BeNullOrEmpty
    Remove-DeadLink 'A.dead' $links | Should -Be "$links\A.dead.exe"
    (Get-ChildItem $links -Force).Name -join ' ' | Should -Be 'A.live.exe B.dead.exe plain.exe'
  }
}
