#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-AvoidUnescapedWildcardPipelineInput' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports a path that binds from the pipeline' {
      $ast = ConvertTo-Ast -Code '$path | Split-Path -Extension'

      $results = @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-AvoidUnescapedWildcardPipelineInput'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Extent.Text | Should-BeString -Expected 'Split-Path -Extension'
      $results[0].Message | Should-BeString -Expected 'Pipeline input binds to `-Path`, which reads `*`, `?` and `[` as wildcards. Escape the value with `[WildcardPattern]::Escape()` before piping it.'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a name that binds from the pipeline' {
      $ast = ConvertTo-Ast -Code '$name | Get-Command'

      $results = @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'Get-Command'
      $results[0].Message.Contains('-Name') | Should-BeTrue
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = '$path.FullName | Remove-Item' }
      @{ Code = '"$directory\file.txt" | Get-Item' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected $Code.Split(' | ')[-1]
    }
    It 'reports a module-qualified command' {
      $ast = ConvertTo-Ast -Code '$path | Microsoft.PowerShell.Management\Split-Path -Extension'

      $results = @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Message.Contains('-Path') | Should-BeTrue
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
$first = $path | Split-Path -Extension
$second = $name | Get-Command
'@

      $results = @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'Split-Path -Extension'
      $results[1].Extent.Text | Should-BeString -Expected 'Get-Command'
    }
  }
  Context 'Edge cases' {
    It 'does not report a value escaped with WildcardPattern' {
      $ast = ConvertTo-Ast -Code @'
[WildcardPattern]::Escape($path) | Split-Path -Extension
[System.Management.Automation.WildcardPattern]::Escape($path) | Remove-Item
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a string literal' {
      $ast = ConvertTo-Ast -Code @'
'C:\src\file.txt' | Get-Item
'C:\src\*.txt' | Get-ChildItem
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report the output of another command' {
      $ast = ConvertTo-Ast -Code @'
Get-ChildItem -Path C:\src | Remove-Item
(Get-Item -Path C:\src) | Remove-Item
@(Get-Item -Path C:\src) | Remove-Item
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports text output from Get-Content piped to a wildcard-accepting parameter' {
      $ast = ConvertTo-Ast -Code @'
Get-Content -Path .\paths.txt | Test-Path
Get-Content .\paths.txt | Split-Path -Extension
'@

      $results = @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast)
      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'Test-Path'
      $results[1].Extent.Text | Should-BeString -Expected 'Split-Path -Extension'
    }
    It 'does not report object output from Get-ChildItem piped to Remove-Item' {
      $ast = ConvertTo-Ast -Code 'Get-ChildItem -Path C:\src | Remove-Item'

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a parameter that does not accept pipeline input' {
      $ast = ConvertTo-Ast -Code @'
$path | Get-Content
$path | Select-String -Pattern 'target'
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a parameter that does not accept wildcards' {
      $ast = ConvertTo-Ast -Code @'
$item | Where-Object -FilterScript { $null -ne $_ }
$item | ForEach-Object -Process { $_ }
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a command that joins paths literally' {
      $ast = ConvertTo-Ast -Code '$directory | Join-Path -ChildPath "src"'

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a wildcard parameter that the command binds itself' {
      $ast = ConvertTo-Ast -Code @'
$path | Remove-Item -Path 'C:\src\file.txt'
$path | Remove-Item -Pa 'C:\src\file.txt'
$path | Remove-Item -Path:'C:\src\file.txt'
$path | Split-Path 'C:\src\file.txt'
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report splatted parameters' {
      $ast = ConvertTo-Ast -Code '$path | Remove-Item @parameters'

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a command outside the pipeline' {
      $ast = ConvertTo-Ast -Code @'
Split-Path -Path $path -Extension
Remove-Item $path
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a command that the analyzer host cannot resolve' {
      $ast = ConvertTo-Ast -Code @'
$path | Invoke-SomethingUndefined
$path | notepad.exe
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  $path | Split-Path -Extension
}
$scriptBlock = { $path | Remove-Item }
'@

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { $path | Split-Path -Extension }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-AvoidUnescapedWildcardPipelineInput -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition '$path | Split-Path -Extension' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-AvoidUnescapedWildcardPipelineInput')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Split-Path -Extension'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
