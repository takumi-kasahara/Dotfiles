#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-AvoidStringConcatenation' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports a string literal concatenated with a variable' {
      $ast = ConvertTo-Ast -Code '"value: " + $value'

      $results = @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-AvoidStringConcatenation'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Extent.Text | Should-BeString -Expected '"value: " + $value'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
$first = "value: " + $value
$second = $value.ToString() + '!'
'@

      $results = @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected '"value: " + $value'
      $results[1].Extent.Text | Should-BeString -Expected '$value.ToString() + ''!'''
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = "'value: ' + `$value" }
      @{ Code = '"value: $value" + ''!''' }
      @{ Code = '[string]$value + $other' }
      @{ Code = '[System.String]$value + $other' }
      @{ Code = '$value.ToString() + ''!''' }
      @{ Code = '$value.tostring() + ''!''' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected $Code
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'does not report numeric addition when the left operand is a numeric literal' -ForEach @(
      @{ Code = "1 + '2'" }
      @{ Code = '1 + "2"' }
      @{ Code = "[int]5 + 'x'" }
      @{ Code = "[double]1.5 + '2.5'" }
      @{ Code = '[bool]$true + ''x''' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports string concatenation when the left operand is a string literal and the right is numeric' {
      $ast = ConvertTo-Ast -Code "'1' + 2"

      $results = @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected "'1' + 2"
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a concatenation chain once' {
      $ast = ConvertTo-Ast -Code '"a" + "b" + "c"'

      $results = @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '"a" + "b" + "c"'
    }
    It 'reports the outermost expression of a chain that starts with an unknown operand' {
      $ast = ConvertTo-Ast -Code '$value + ''a'' + ''b'''

      $results = @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '$value + ''a'' + ''b'''
    }
  }
  Context 'Edge cases' {
    It 'does not report string interpolation or the format operator' {
      $ast = ConvertTo-Ast -Code @'
$first = "value: $value"
$second = 'value: {0:0.0}' -f $value
'@

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report numeric addition' {
      $ast = ConvertTo-Ast -Code @'
$total = 1 + 2
$count += 1
'@

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report array addition or append' {
      $ast = ConvertTo-Ast -Code @'
$items += 'item'
$items = $items + $other
$items + @('item')
'@

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report operands whose type cannot be inferred' {
      $ast = ConvertTo-Ast -Code @'
$message = $prefix + $suffix
$length = $value.Length + $offset
$output = (Get-Item -Path '.') + $suffix
'@

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a [string[]] cast' {
      $ast = ConvertTo-Ast -Code '[string[]]$value + $other'

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report the unary plus operator' {
      $ast = ConvertTo-Ast -Code '+$value'

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report other binary operators' {
      $ast = ConvertTo-Ast -Code @'
$isEqual = $value -eq 'text'
$joined = $parts -join ','
$repeated = 'a' * 2
'@

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  "value: " + $value
}
$scriptBlock = { $value.ToString() + '!' }
'@

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { "value: " + $value }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-AvoidStringConcatenation -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition '"value: " + $value' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-AvoidStringConcatenation')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected '"value: " + $value'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
