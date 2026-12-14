#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-PreferOutFile' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports Set-Content' {
      $ast = ConvertTo-Ast -Code 'Set-Content -Path $path -Value $value -Encoding utf8'

      $results = @(Measure-PreferOutFile -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-PreferOutFile'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Message | Should-BeString -Expected 'Use `Out-File` instead of `Set-Content`.'
      $results[0].Extent.Text | Should-BeString -Expected 'Set-Content -Path $path -Value $value -Encoding utf8'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports Add-Content' {
      $ast = ConvertTo-Ast -Code 'Add-Content -Path $path -Value $value'

      $results = @(Measure-PreferOutFile -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Message | Should-BeString -Expected 'Use `Out-File -Append` instead of `Add-Content`.'
      $results[0].Extent.Text | Should-BeString -Expected 'Add-Content -Path $path -Value $value'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = 'Set-Content -LiteralPath $path -Value $value' }
      @{ Code = 'Add-Content -LiteralPath $path -Value $value' }
      @{ Code = 'Microsoft.PowerShell.Management\Add-Content -Path $path -Value $value' }
      @{ Code = 'Set-Content -LiteralPath $path -Value $value' }
      @{ Code = 'Set-Content $path $value' }
      @{ Code = 'set-content -Path $path -Value $value' }
      @{ Code = 'Set-Content @parameters' }
      @{ Code = 'Microsoft.PowerShell.Management\Set-Content -Path $path -Value $value' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-PreferOutFile -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected $Code
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a command that receives pipeline input' {
      $ast = ConvertTo-Ast -Code '$value | Add-Content -Path $path'

      $results = @(Measure-PreferOutFile -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'Add-Content -Path $path'
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
Set-Content -Path $firstPath -Value $firstValue
Add-Content -Path $secondPath -Value $secondValue
'@

      $results = @(Measure-PreferOutFile -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'Set-Content -Path $firstPath -Value $firstValue'
      $results[1].Extent.Text | Should-BeString -Expected 'Add-Content -Path $secondPath -Value $secondValue'
    }
  }
  Context 'Edge cases' {
    It 'does not report Out-File' {
      $ast = ConvertTo-Ast -Code @'
$value | Out-File -FilePath $path
$value | Out-File -FilePath $path -Append -NoClobber
Out-File -FilePath $path -InputObject $value
'@

      @(Measure-PreferOutFile -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report other commands that mention Set-Content or Add-Content' {
      $ast = ConvertTo-Ast -Code @'
Get-Command -Name Set-Content
Get-Help -Name Add-Content
'@

      @(Measure-PreferOutFile -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a call that names -Stream or -AsByteStream' {
      $ast = ConvertTo-Ast -Code @'
Set-Content -Path $path -Value $value -Stream $stream
Add-Content -Path $path -Value $value -Strea $stream
Set-Content -Path $path -Value $value -AsByteStream
Add-Content -Path $path -Value $value -AsByte $byteStream
'@

      @(Measure-PreferOutFile -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  Set-Content -Path $path -Value $value
}
$scriptBlock = { Add-Content -Path $path -Value $value }
'@

      @(Measure-PreferOutFile -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { Set-Content -Path $path -Value $value }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-PreferOutFile -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'Set-Content -Path $path -Value $value' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-PreferOutFile')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Set-Content -Path $path -Value $value'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
