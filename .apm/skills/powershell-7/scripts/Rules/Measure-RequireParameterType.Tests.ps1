#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-RequireParameterType' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports an untyped parameter' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { param($Path) }
'@

      $results = @(Measure-RequireParameterType -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-RequireParameterType'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Message | Should-BeString -Expected 'Specify a type for parameter `$Path`.'
      $results[0].Extent.Text | Should-BeString -Expected '$Path'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = 'function Test-Something { param($Path) }'; Expected = '$Path' }
      @{ Code = 'function Test-Something { param([Parameter(Mandatory)]$Path) }'; Expected = '[Parameter(Mandatory)]$Path' }
      @{ Code = "function Test-Something { param(`$Path = 'C:\src') }"; Expected = "`$Path = 'C:\src'" }
      @{ Code = 'function Test-Something { param([string]$Name, $Path) }'; Expected = '$Path' }
      @{ Code = 'function Test-Something { param($Value = [string]$null) }'; Expected = '$Value = [string]$null' }
      @{ Code = 'function Test-Something { param([AllowEmptyString()]$Name) }'; Expected = '[AllowEmptyString()]$Name' }
      @{ Code = 'filter Test-Something { param($Path) }'; Expected = '$Path' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-RequireParameterType -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected  $Expected
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports every untyped parameter in the script block' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something { param($FirstPath, [string]$Name, $SecondPath) }
'@

      $results = @(Measure-RequireParameterType -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Message | Should-BeString -Expected 'Specify a type for parameter `$FirstPath`.'
      $results[0].Extent.Text | Should-BeString -Expected '$FirstPath'
      $results[1].Message | Should-BeString -Expected 'Specify a type for parameter `$SecondPath`.'
      $results[1].Extent.Text | Should-BeString -Expected '$SecondPath'
    }
  }
  Context 'Edge cases' {
    It 'does not report typed parameters' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  param(
    [string]$Path,
    [switch]$Flag,
    [string[]]$Paths,
    [Parameter(Mandatory)][int]$Count,
    [AllowEmptyString()][string]$Name,
    [object]$Value,
    [Foo]$Unknown
  )
}
'@

      @(Measure-RequireParameterType -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a function without a parameter block or with an empty one' {
      $ast = ConvertTo-Ast -Code @'
function Test-First { }
function Test-Second { param() }
'@

      @(Measure-RequireParameterType -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report script and script block parameter blocks' {
      $ast = ConvertTo-Ast -Code @'
param($Path)
$scriptBlock = { param($Path) }
'@

      @(Measure-RequireParameterType -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a class method' {
      $ast = ConvertTo-Ast -Code @'
class TestClass {
  [void] Invoke($Path) { }
}
'@

      @(Measure-RequireParameterType -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report other code that mentions an untyped parameter' {
      $ast = ConvertTo-Ast -Code @'
Get-Command -Name 'function Test-Something { param($Path) }'
'@

      @(Measure-RequireParameterType -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-First { param($Path) }
$scriptBlock = { function Test-Second { param($Path) } }
'@

      $results = @(Measure-RequireParameterType -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected '$Path'
      $results[1].Extent.Text | Should-BeString -Expected '$Path'
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { param($Path) }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-RequireParameterType -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'function Test-Something { param($Path) }' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-RequireParameterType')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected '$Path'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
