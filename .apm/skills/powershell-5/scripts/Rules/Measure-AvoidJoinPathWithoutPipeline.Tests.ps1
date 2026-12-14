#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-AvoidJoinPathWithoutPipeline' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports a positional path argument' {
      $ast = ConvertTo-Ast -Code 'Join-Path $PSScriptRoot ''src\module.psm1'''

      $results = @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-AvoidJoinPathWithoutPipeline'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Extent.Text | Should-BeString -Expected 'Join-Path $PSScriptRoot ''src\module.psm1'''
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a named path argument' {
      $ast = ConvertTo-Ast -Code 'Join-Path -Path $PSScriptRoot -ChildPath ''src'''

      $results = @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'Join-Path -Path $PSScriptRoot -ChildPath ''src'''
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = 'Join-Path -Path:$value' }
      @{ Code = 'Join-Path -Pa $value -ChildPath ''src''' }
      @{ Code = 'Join-Path $value -ChildPath ''src''' }
      @{ Code = 'Join-Path -ChildPath ''src'' -Path $value' }
      @{ Code = 'Microsoft.PowerShell.Management\Join-Path $value ''src''' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected $Code
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a positional path argument that follows a switch' {
      $ast = ConvertTo-Ast -Code 'Join-Path -Resolve $PSScriptRoot ''src'''

      $results = @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'Join-Path -Resolve $PSScriptRoot ''src'''
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
$first = Join-Path $PSScriptRoot 'src'
$second = Join-Path -ChildPath 'module.psm1' -Path $first
'@

      $results = @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'Join-Path $PSScriptRoot ''src'''
      $results[1].Extent.Text | Should-BeString -Expected 'Join-Path -ChildPath ''module.psm1'' -Path $first'
    }
  }
  Context 'Edge cases' {
    It 'does not report a path supplied through the pipeline' {
      $ast = ConvertTo-Ast -Code @'
$PSScriptRoot | Join-Path -ChildPath 'src' | Join-Path -ChildPath 'module.psm1'
'@

      @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a command that only names ChildPath' {
      $ast = ConvertTo-Ast -Code @'
Join-Path -ChildPath 'src'
Join-Path -ChildPath 'src' -Resolve
Join-Path -ChildPath:'src'
'@

      @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report splatted or bare commands' {
      $ast = ConvertTo-Ast -Code @'
Join-Path @parameters
Join-Path
'@

      @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report other commands that mention Join-Path' {
      $ast = ConvertTo-Ast -Code @'
Get-Command -Name Join-Path
Get-Help -Name Join-Path
'@

      @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  Join-Path $PSScriptRoot 'src'
}
$scriptBlock = { Join-Path -Path $PSScriptRoot -ChildPath 'src' }
'@

      @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { Join-Path $PSScriptRoot ''src'' }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-AvoidJoinPathWithoutPipeline -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'Join-Path $PSScriptRoot ''src''' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-AvoidJoinPathWithoutPipeline')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Join-Path $PSScriptRoot ''src'''
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
