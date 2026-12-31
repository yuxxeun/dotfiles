# Pester 5+: the colour themes in config/themes.json.  Run: Invoke-Pester tests
BeforeDiscovery {
  $all = [IO.File]::ReadAllText("$PSScriptRoot\..\config\themes.json") | ConvertFrom-Json
  $themes = @($all.PSObject.Properties | Where-Object { $_.Name -notlike '_*' } | ForEach-Object { @{ Key = $_.Name; Theme = $_.Value; Mocha = $all.mocha } })
}

Describe 'Theme <Key>' -ForEach $themes {
  It 'has every colour' {
    foreach ($c in $Mocha.PSObject.Properties | Where-Object { "$($_.Value)" -like '#*' }) { $Theme.($c.Name) | Should -Match '^#[0-9a-fA-F]{6}$' -Because $c.Name }
  }
  It 'only replaces symbols the prompt still has' {
    $prompt = [IO.File]::ReadAllText("$PSScriptRoot\..\config\starship.toml")
    foreach ($s in $Theme.symbols.PSObject.Properties) { $prompt.Contains($s.Name) | Should -BeTrue -Because $s.Name }
  }
}
