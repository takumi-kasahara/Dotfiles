#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-AvoidPositionalParameter' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports an argument that binds by position' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem 'C:\src'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-AvoidPositionalParameter'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Extent.Text | Should-BeString -Expected '''C:\src'''
      $results[0].Message | Should-BeString -Expected 'The argument `''C:\src''` binds to a parameter by position. Use the parameter name instead.'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports every positional argument of a command' {
      $ast = ConvertTo-Ast -Code @'
Copy-Item 'C:\src' 'C:\dst'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected '''C:\src'''
      $results[1].Extent.Text | Should-BeString -Expected '''C:\dst'''
    }
    It 'reports an argument that precedes a named parameter' {
      $ast = ConvertTo-Ast -Code @'
Split-Path $path -Extension
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '$path'
    }
    It 'reports a module-qualified command' {
      $ast = ConvertTo-Ast -Code @'
Microsoft.PowerShell.Management\Get-Item 'C:\src'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '''C:\src'''
    }
    It 'reports a command that the session cannot resolve' {
      $ast = ConvertTo-Ast -Code @'
function Get-SomeThing { param ([string]$Path) }
Get-SomeThing 'C:\src'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '''C:\src'''
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem 'C:\first'
Get-Item 'C:\second'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected '''C:\first'''
      $results[1].Extent.Text | Should-BeString -Expected '''C:\second'''
    }
  }
  Context 'Edge cases' {
    It 'does not report named parameters' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem -Path 'C:\src' -Recurse
Get-Item -Path:'C:\src'
Copy-Item -LiteralPath 'C:\src' -Destination 'C:\dst'
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report an argument that follows a parameter name' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem -Path 'C:\src' | Where-Object -Property Name -EQ 'target'
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports an argument that follows a switch parameter' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem -Recurse 'C:\src'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '''C:\src'''
    }
    It 'does not report a script block' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem -Path 'C:\src' | ForEach-Object { $_.Name }
Get-ChildItem -Path 'C:\src' | Where-Object { $_.Name -eq 'target' }
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report splatted parameters' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem @parameters
Invoke-ScriptAnalyzer @invokeScriptAnalyzerParameters
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a native or external command' {
      $ast = ConvertTo-Ast -Code @'
cmd /D /E:ON /V:OFF /S /C call autoexec.bat
cmd.exe /D /E:ON /V:OFF /S /C call autoexec.bat
npm test
npm.cmd test
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a dynamic invocation' {
      $ast = ConvertTo-Ast -Code @'
& $executable 'argument'
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report the dot-source operator' {
      $ast = ConvertTo-Ast -Code @'
. (Join-Path -Path $PSScriptRoot -ChildPath '.ConvertToAst.ps1')
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a positional argument of a .ps1 script invoked by path' {
      $ast = ConvertTo-Ast -Code @'
.\deploy.ps1 'prod'
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '''prod'''
    }
    It 'does not report the Pester commands' {
      $ast = ConvertTo-Ast -Code @'
Describe 'Measure-Something' {
  BeforeAll {
    $actual = 'value'
  }
  It 'reports something' {
    $actual | Should-Be -Expected 'value'
    $actual | Should-HaveType -Expected ([string])
  }
}
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a positional argument of a Pester Should-* command' {
      $ast = ConvertTo-Ast -Code @'
Describe 'Measure-Something' {
  It 'reports something' {
    $actual | Should-BeString 'value'
  }
}
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '''value'''
    }
    It 'reports a positional argument of a module-qualified Pester Should-* command' {
      $ast = ConvertTo-Ast -Code @'
Describe 'Measure-Something' {
  It 'reports something' {
    $actual | Pester\Should-BeString 'value'
  }
}
'@

      $results = @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '''value'''
    }
    It 'does not report a command without arguments' {
      $ast = ConvertTo-Ast -Code @'
Get-Location
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  Get-Item 'C:\src'
}
$scriptBlock = { Get-Item 'C:\src' }
'@

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { Get-Item ''C:\src'' }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-AvoidPositionalParameter -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'Get-Item "C:\src"' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-AvoidPositionalParameter')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected '"C:\src"'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
