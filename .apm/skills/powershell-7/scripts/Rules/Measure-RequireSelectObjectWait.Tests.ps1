#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-RequireSelectObjectWait' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports Select-Object -First after a native command' {
      $ast = ConvertTo-Ast -Code 'git.exe log --oneline | Select-Object -First 1'

      $results = @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-RequireSelectObjectWait'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Message | Should-BeString -Expected 'Specify `-Wait` with `Select-Object -First`/`-Index` after a native command.'
      $results[0].Extent.Text | Should-BeString -Expected 'Select-Object -First 1'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = 'git.exe log --oneline | Select-Object -Index 0'; ExpectedExtent = 'Select-Object -Index 0' }
      @{ Code = 'git.exe log --oneline | Select-Object -First 1 -Skip 1'; ExpectedExtent = 'Select-Object -First 1 -Skip 1' }
      @{ Code = 'git.exe log --oneline | Select-Object -Firs 1'; ExpectedExtent = 'Select-Object -Firs 1' }
      @{ Code = 'git.exe log --oneline | Select-Object -Inde 0'; ExpectedExtent = 'Select-Object -Inde 0' }
      @{ Code = 'git.exe log --oneline | Microsoft.PowerShell.Utility\Select-Object -First 1'; ExpectedExtent = 'Microsoft.PowerShell.Utility\Select-Object -First 1' }
      @{ Code = '& git.exe log --oneline | Select-Object -First 1'; ExpectedExtent = 'Select-Object -First 1' }
      @{ Code = '$lines = git.exe log --oneline | Select-Object -First 1'; ExpectedExtent = 'Select-Object -First 1' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected $ExpectedExtent
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
git.exe log --oneline | Select-Object -First 1
git.exe status --short | Select-Object -Index 0
git.exe status --short | Select-Object -Index 0 -Wait:$false
'@

      $results = @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 3
      $results[0].Extent.Text | Should-BeString -Expected 'Select-Object -First 1'
      $results[1].Extent.Text | Should-BeString -Expected 'Select-Object -Index 0'
      $results[2].Extent.Text | Should-BeString -Expected 'Select-Object -Index 0 -Wait:$false'
    }
  }
  Context 'Edge cases' {
    It 'does not report Select-Object with -Wait, including an abbreviation' {
      $ast = ConvertTo-Ast -Code @'
git.exe status --short | Select-Object -Index 0 -Wait:$true
git.exe log --oneline | Select-Object -First 1 -Wait
git.exe log --oneline | Select-Object -Index 0 -Wai
'@

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report Select-Object without -First or -Index' {
      $ast = ConvertTo-Ast -Code @'
git.exe log --oneline | Select-Object -Last 1
git.exe log --oneline | Select-Object -Unique
git.exe log --oneline | Select-Object
'@

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a call that also specifies -SkipLast or -SkipIndex' {
      $ast = ConvertTo-Ast -Code @'
git.exe log --oneline | Select-Object -First 1 -SkipLast 1
git.exe log --oneline | Select-Object -Index 0 -SkipIndex 1
git.exe log --oneline | Select-Object -First 1 -SkipL 1
'@

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report Select-Object after a PowerShell command' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem -Path '.' | Select-Object -First 1
git.exe log --oneline | ForEach-Object { $_ } | Select-Object -First 1
git.exe log --oneline | Sort-Object | Select-Object -First 1
'@

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a standalone Select-Object command' {
      $ast = ConvertTo-Ast -Code 'Select-Object -First 1 -InputObject $value'

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a dynamically named upstream command' {
      $ast = ConvertTo-Ast -Code '& $nativeCommand | Select-Object -First 1'

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report other commands that mention Select-Object' {
      $ast = ConvertTo-Ast -Code @'
Get-Command -Name Select-Object
Get-Help -Name Select-Object
'@

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  git.exe log --oneline | Select-Object -First 1
}
$scriptBlock = { git.exe status --short | Select-Object -Index 0 }
'@

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { git.exe log --oneline | Select-Object -First 1 }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-RequireSelectObjectWait -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'git.exe log --oneline | Select-Object -First 1' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-RequireSelectObjectWait')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Select-Object -First 1'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
