#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-AvoidNewObject' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports the Net parameter set of New-Object' {
      $ast = ConvertTo-Ast -Code 'New-Object -TypeName System.IO.FileInfo'

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-AvoidNewObject'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Extent.Text | Should-BeString -Expected 'New-Object -TypeName System.IO.FileInfo'
      $results[0].SuggestedCorrections | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections[0].Text | Should-BeString -Expected '[System.IO.FileInfo]::new()'
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
New-Object -TypeName System.IO.FileInfo
New-Object -TypeName System.Timers.Timer
'@

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'New-Object -TypeName System.IO.FileInfo'
      $results[1].Extent.Text | Should-BeString -Expected 'New-Object -TypeName System.Timers.Timer'
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = 'New-Object -TypeName System.IO.FileInfo -ArgumentList (1, 2)'; Correction = '[System.IO.FileInfo]::new(1, 2)' }
      @{ Code = 'New-Object -TypeName System.IO.FileInfo -ArgumentList @(1, 2)'; Correction = '[System.IO.FileInfo]::new(1, 2)' }
      @{ Code = 'New-Object -TypeName System.IO.FileInfo -ArgumentList 1, 2'; Correction = '[System.IO.FileInfo]::new(1, 2)' }
      @{ Code = 'New-Object -TypeName System.IO.FileInfo -ArgumentList C:\folder\file.txt'; Correction = "[System.IO.FileInfo]::new('C:\folder\file.txt')" }
      @{ Code = 'New-Object -TypeName System.IO.FileInfo'; Correction = '[System.IO.FileInfo]::new()' }
      @{ Code = "New-Object -TypeName 'System.IO.FileInfo'"; Correction = '[System.IO.FileInfo]::new()' }
      @{ Code = "New-Object -TypeName System.IO.FileInfo -ArgumentList 'C:\folder\file.txt'"; Correction = "[System.IO.FileInfo]::new('C:\folder\file.txt')" }
      @{ Code = "New-Object System.IO.FileInfo 'C:\folder\file.txt'"; Correction = "[System.IO.FileInfo]::new('C:\folder\file.txt')" }
      @{ Code = 'Microsoft.PowerShell.Utility\New-Object -TypeName System.IO.FileInfo'; Correction = '[System.IO.FileInfo]::new()' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections[0].Text | Should-BeString -Expected $Correction
    }
  }
  Context 'Edge cases' {
    It 'ignores the ComObject parameter set' {
      $ast = ConvertTo-Ast -Code @'
New-Object -ComObject WScript.Shell
New-Object -ComObject WScript.Shell -Strict
New-Object -ComObject WScript.Shell -Property @{ Value = 1 }
'@

      @(Measure-AvoidNewObject -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'ignores New-Object calls that splat all parameters' {
      $ast = ConvertTo-Ast -Code 'New-Object @parameters'

      @(Measure-AvoidNewObject -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'ignores other commands' {
      $ast = ConvertTo-Ast -Code "Get-Item -Path '.'"

      @(Measure-AvoidNewObject -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports without a correction when the type is not a constant' {
      $ast = ConvertTo-Ast -Code 'New-Object -TypeName $typeName'

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports without a correction when -Property is used' {
      $ast = ConvertTo-Ast -Code "New-Object -TypeName System.IO.FileInfo -Property @{ Name = 'value' }"

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports without a correction when the argument list is a variable' {
      $ast = ConvertTo-Ast -Code 'New-Object -TypeName System.IO.FileInfo -ArgumentList $arguments'

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports without a correction when an argument is a command' {
      $ast = ConvertTo-Ast -Code "New-Object -TypeName System.IO.FileInfo -ArgumentList (Get-Item -Path '.')"

      $results = @(Measure-AvoidNewObject -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  New-Object -TypeName System.IO.FileInfo
}
$scriptBlock = { New-Object -TypeName System.Timers.Timer }
'@

      @(Measure-AvoidNewObject -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { New-Object -TypeName System.IO.FileInfo }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-AvoidNewObject -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'New-Object -TypeName System.IO.FileInfo' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-AvoidNewObject')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].SuggestedCorrections | Should-BeCollection -Count 1
      $ruleResults[0].SuggestedCorrections[0].Text | Should-BeString -Expected '[System.IO.FileInfo]::new()'
    }
  }
}
