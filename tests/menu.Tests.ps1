# Pester 5+: Show-Menu driven by key presses, with the console replaced by mocks.  Run: Invoke-Pester tests
BeforeAll {
  . "$PSScriptRoot\..\scripts\lib.ps1"
  $script:keys = [Collections.Queue]::new()
  # 'Up' 'Down' 'PageDown' 'Enter' 'Escape' 'Spacebar' 'Backspace' are keys; anything else is typed text
  function Send-Key([string[]]$Keys) {
    $script:keys.Clear()
    $named = @{ Up = 'UpArrow'; Down = 'DownArrow'; PageDown = 'PageDown'; PageUp = 'PageUp'; Home = 'Home'; End = 'End'
                Enter = 'Enter'; Escape = 'Escape'; Spacebar = 'Spacebar'; Backspace = 'Backspace' }
    $chars = @{ Enter = [char]13; Escape = [char]27; Spacebar = ' '; Backspace = [char]8 }
    foreach ($k in $Keys) {
      if ($named.ContainsKey($k)) {
        $c = if ($chars.ContainsKey($k)) { [char]$chars[$k] } else { [char]0 }
        $script:keys.Enqueue([ConsoleKeyInfo]::new($c, [ConsoleKey]$named[$k], $false, $false, $false))
      }
      else { foreach ($c in $k.ToCharArray()) { $script:keys.Enqueue([ConsoleKeyInfo]::new($c, [ConsoleKey]::NoName, $false, $false, $false)) } }
    }
  }
  Mock Test-Console { $true }
  Mock Read-MenuKey { if (-not $script:keys.Count) { throw 'menu wanted more keys than the test sent' }; $script:keys.Dequeue() }
  Mock Get-MenuRow { 20 }
  Mock Set-MenuRow { }
  Mock Get-MenuWidth { 80 }
  Mock Set-MenuCursor { $true }
  Mock Write-Host { }
  $five = @('one', 'two', 'three', 'four', 'five')
}

Describe 'single choice' {
  It 'moves down and accepts' { Send-Key Down, Down, Enter; Show-Menu 't' $five | Should -Be 2 }
  It 'wraps from the top to the bottom' { Send-Key Up, Enter; Show-Menu 't' $five | Should -Be 4 }
  It 'starts at -Start' { Send-Key Enter; Show-Menu 't' $five -Start 3 | Should -Be 3 }
  It 'takes j / k' { Send-Key j, j, k, Enter; Show-Menu 't' $five | Should -Be 1 }
  It 'returns $null on Esc and on q' {
    Send-Key Escape; Show-Menu 't' $five | Should -BeNullOrEmpty
    Send-Key q; Show-Menu 't' $five | Should -BeNullOrEmpty
  }
  It 'pages through a long list' {
    Send-Key PageDown, Enter
    Show-Menu 't' @(1..10 | ForEach-Object { "item$_" }) -Height 3 | Should -Be 3
  }
}

Describe 'multiple choice' {
  It 'ticks with Space' {
    Send-Key Spacebar, Down, Down, Spacebar, Enter
    $r = Show-Menu 't' $five -Multi
    $r -join ',' | Should -Be '0,2'
  }
  It 'keeps the -Checked ones' { Send-Key Enter; (Show-Menu 't' $five -Multi -Checked 1, 3) -join ',' | Should -Be '1,3' }
  It 'a ticks all, a again none (an empty array, not $null)' {
    Send-Key a, Enter; (Show-Menu 't' $five -Multi).Count | Should -Be 5
    Send-Key a, a, Enter
    $r = Show-Menu 't' $five -Multi
    $null -eq $r | Should -BeFalse
    $r.Count | Should -Be 0
  }
  It 'returns $null on Esc' { Send-Key Spacebar, Escape; Show-Menu 't' $five -Multi | Should -BeNullOrEmpty }
}

Describe 'search (-Filter)' {
  BeforeAll { $vers = @('newest  (22.24.0)', '22.24.0', '22.22.1', '22.19.0', '22.1.0', '20.19.5') }
  It 'typing narrows the list, prefix matches first' { Send-Key '22.1', Enter; Show-Menu 't' $vers -Filter | Should -Be 3 }
  It 'moves within the matches' { Send-Key '22.1', Down, Enter; Show-Menu 't' $vers -Filter | Should -Be 4 }
  It 'Backspace widens it again' { Send-Key '20', Backspace, Enter; Show-Menu 't' $vers -Filter | Should -Be 1 }
  It 'j and q are text, not commands' { Send-Key 'jq', Escape, Enter; Show-Menu 't' $vers -Filter | Should -Be 0 }
  It 'Esc clears the search first, then cancels' {
    Send-Key '19', Escape, Down, Enter; Show-Menu 't' $vers -Filter | Should -Be 1
    Send-Key '19', Escape, Escape; Show-Menu 't' $vers -Filter | Should -BeNullOrEmpty
  }
  It 'Enter does nothing while nothing matches' { Send-Key 'zz', Enter, Backspace, Backspace, Enter; Show-Menu 't' $vers -Filter | Should -Be 0 }
}

Describe 'without a console' {
  BeforeAll { Mock Test-Console { $false } }
  It 'takes a number' { Mock Read-Host { '2' }; Show-Menu 't' $five | Should -Be 1 }
  It 'Enter keeps -Start' { Mock Read-Host { '' }; Show-Menu 't' $five -Start 4 | Should -Be 4 }
  It 'takes numbers for -Multi, Enter keeps the ticked ones' {
    Mock Read-Host { '1 3' }; (Show-Menu 't' $five -Multi) -join ',' | Should -Be '0,2'
    Mock Read-Host { '' }; (Show-Menu 't' $five -Multi -Checked 4) -join ',' | Should -Be '4'
  }
  It 'takes text to find with -Filter' { Mock Read-Host { '22.1' }; Show-Menu 't' @('newest', '22.24.0', '22.19.0') -Filter | Should -Be 2 }
}
