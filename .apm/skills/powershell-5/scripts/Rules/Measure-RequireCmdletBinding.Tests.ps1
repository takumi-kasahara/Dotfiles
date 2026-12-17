#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-RequireCmdletBinding' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports a function without a parameter block' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { }
'@

      $results = @(Measure-RequireCmdletBinding -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-RequireCmdletBinding'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Extent.Text | Should-BeString -Expected 'function Test-Something { }'
      $results[0].Message | Should-BeString -Expected 'The function `Test-Something` does not declare the `[CmdletBinding()]` attribute. Add it before the parameter block.'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a function that declares only a parameter block' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { param ([string]$Name) }
'@

      $results = @(Measure-RequireCmdletBinding -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'function Test-Something { param ([string]$Name) }'
    }
    It 'reports a filter' {
      $ast = ConvertTo-Ast -Code @'
filter Test-Something { param ([string]$Name) }
'@

      $results = @(Measure-RequireCmdletBinding -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'filter Test-Something { param ([string]$Name) }'
    }
    It 'reports every function in the script block' {
      $ast = ConvertTo-Ast -Code @'
function Test-First { }
function Test-Second { }
'@

      $results = @(Measure-RequireCmdletBinding -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'function Test-First { }'
      $results[1].Extent.Text | Should-BeString -Expected 'function Test-Second { }'
    }
  }
  Context 'Edge cases' {
    It 'does not report a function that declares the attribute' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { [CmdletBinding()] param ([string]$Name) }
'@

      @(Measure-RequireCmdletBinding -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report the attribute that names an argument' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { [CmdletBinding(SupportsShouldProcess)] param () }
'@

      @(Measure-RequireCmdletBinding -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report the fully qualified attribute' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { [System.Management.Automation.CmdletBindingAttribute()] param () }
'@

      @(Measure-RequireCmdletBinding -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a workflow' {
      $ast = ConvertTo-Ast -Code @'
workflow Test-Something { 'body' }
'@

      @(Measure-RequireCmdletBinding -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a class method' {
      $ast = ConvertTo-Ast -Code @'
class TestClass {
  [void] Invoke() { }
  TestClass() { }
  [void] Invoke([string] $Name) { }
}
'@

      @(Measure-RequireCmdletBinding -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a function that follows a class' {
      $ast = ConvertTo-Ast -Code @'
class TestClass {
  [void] Invoke() { }
}
function Test-Something { }
'@

      $results = @(Measure-RequireCmdletBinding -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'function Test-Something { }'
    }
    It 'does not report a configuration' {
      $ast = ConvertTo-Ast -Code @'
configuration Test-Something { Node localhost { } }
'@

      @(Measure-RequireCmdletBinding -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-First { }
$scriptBlock = { function Test-Second { } }
'@

      $results = @(Measure-RequireCmdletBinding -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'function Test-First { }'
      $results[1].Extent.Text | Should-BeString -Expected 'function Test-Second { }'
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-RequireCmdletBinding -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'function Test-Something { }' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-RequireCmdletBinding')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'function Test-Something { }'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
