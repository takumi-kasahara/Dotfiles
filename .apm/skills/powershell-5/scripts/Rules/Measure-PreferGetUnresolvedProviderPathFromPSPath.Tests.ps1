#Requires -Modules Pester
#Requires -Modules PSScriptAnalyzer
using module .\..\Rules.psd1
using module PSScriptAnalyzer

[CmdletBinding()]
param ()
Set-StrictMode -Version Latest

Describe 'Measure-PreferGetUnresolvedProviderPathFromPSPath' {
  BeforeAll {
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
  }
  Context 'Output' {
    It 'reports Convert-Path' {
      $ast = ConvertTo-Ast -Code 'Convert-Path -Path $path'

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-PreferGetUnresolvedProviderPathFromPSPath'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Message | Should-BeString -Expected 'Use `GetUnresolvedProviderPathFromPSPath` instead of `Convert-Path`.'
      $results[0].Extent.Text | Should-BeString -Expected 'Convert-Path -Path $path'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports Resolve-Path when a property is accessed on its result' {
      $ast = ConvertTo-Ast -Code '(Resolve-Path -LiteralPath $path).Path'

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-PreferGetUnresolvedProviderPathFromPSPath'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Message | Should-BeString -Expected 'Use `GetUnresolvedProviderPathFromPSPath` instead of accessing a property on the result of `Resolve-Path`.'
      $results[0].Extent.Text | Should-BeString -Expected 'Resolve-Path -LiteralPath $path'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports [System.IO.Path]::GetFullPath' {
      $ast = ConvertTo-Ast -Code '[System.IO.Path]::GetFullPath($path)'

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0] | Should-HaveType -Expected [Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord]
      $results[0].RuleName | Should-BeString -Expected 'Measure-PreferGetUnresolvedProviderPathFromPSPath'
      $results[0].Severity | Should-Be -Expected ([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticSeverity]::Warning)
      $results[0].Message | Should-BeString -Expected 'Use `GetUnresolvedProviderPathFromPSPath` instead of `[System.IO.Path]::GetFullPath`, which resolves relative paths against the process current directory rather than the PowerShell location.'
      $results[0].Extent.Text | Should-BeString -Expected '[System.IO.Path]::GetFullPath($path)'
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports <Code>' -ForEach @(
      @{ Code = 'Convert-Path -Path $path'; Expected = 'Convert-Path -Path $path' }
      @{ Code = 'Convert-Path -LiteralPath $path'; Expected = 'Convert-Path -LiteralPath $path' }
      @{ Code = 'Convert-Path $path'; Expected = 'Convert-Path $path' }
      @{ Code = 'Convert-Path @parameters'; Expected = 'Convert-Path @parameters' }
      @{ Code = 'Microsoft.PowerShell.Management\Convert-Path -Path $path'; Expected = 'Microsoft.PowerShell.Management\Convert-Path -Path $path' }
      @{ Code = 'convert-path -Path $path'; Expected = 'convert-path -Path $path' }
      @{ Code = '$path | Convert-Path'; Expected = 'Convert-Path' }
      @{ Code = '(Resolve-Path -Path $path).Path'; Expected = 'Resolve-Path -Path $path' }
      @{ Code = '(Resolve-Path -LiteralPath $path).Path'; Expected = 'Resolve-Path -LiteralPath $path' }
      @{ Code = '(Resolve-Path $path).Path'; Expected = 'Resolve-Path $path' }
      @{ Code = '(Microsoft.PowerShell.Management\Resolve-Path -LiteralPath $path).Path'; Expected = 'Microsoft.PowerShell.Management\Resolve-Path -LiteralPath $path' }
      @{ Code = '(resolve-path -LiteralPath $path).Path'; Expected = 'resolve-path -LiteralPath $path' }
      @{ Code = '(Resolve-Path -LiteralPath $path).ToString()'; Expected = 'Resolve-Path -LiteralPath $path' }
      @{ Code = '(Resolve-Path -LiteralPath $path)[0].Path'; Expected = 'Resolve-Path -LiteralPath $path' }
      @{ Code = '$resolvedPath = (Resolve-Path -LiteralPath $path).Path'; Expected = 'Resolve-Path -LiteralPath $path' }
      @{ Code = '[System.IO.Path]::GetFullPath($path)'; Expected = '[System.IO.Path]::GetFullPath($path)' }
      @{ Code = '[IO.Path]::GetFullPath($path)'; Expected = '[IO.Path]::GetFullPath($path)' }
      @{ Code = '[Path]::GetFullPath($path)'; Expected = '[Path]::GetFullPath($path)' }
      @{ Code = '[System.IO.Path]::getfullpath($path)'; Expected = '[System.IO.Path]::getfullpath($path)' }
    ) {
      $ast = ConvertTo-Ast -Code $Code

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected $Expected
      $results[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports the invocation extent of an assigned GetFullPath call' {
      $ast = ConvertTo-Ast -Code '$resolvedPath = [System.IO.Path]::GetFullPath($path)'

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected '[System.IO.Path]::GetFullPath($path)'
    }
    It 'reports every violation in the script block' {
      $ast = ConvertTo-Ast -Code @'
Convert-Path -Path $firstPath
$secondPath = (Resolve-Path -LiteralPath $secondPath).Path
$resolvedPath = [System.IO.Path]::GetFullPath($thirdPath)
'@

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 3
      $results[0].Message | Should-BeString -Expected 'Use `GetUnresolvedProviderPathFromPSPath` instead of `Convert-Path`.'
      $results[1].Message | Should-BeString -Expected 'Use `GetUnresolvedProviderPathFromPSPath` instead of accessing a property on the result of `Resolve-Path`.'
      $results[2].Message | Should-BeString -Expected 'Use `GetUnresolvedProviderPathFromPSPath` instead of `[System.IO.Path]::GetFullPath`, which resolves relative paths against the process current directory rather than the PowerShell location.'
      $results[2].Extent.Text | Should-BeString -Expected '[System.IO.Path]::GetFullPath($thirdPath)'
    }
  }
  Context 'Edge cases' {
    It 'does not report GetUnresolvedProviderPathFromPSPath' {
      $ast = ConvertTo-Ast -Code '$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)'

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report Resolve-Path with -Relative, including an abbreviation and the colon form' {
      $ast = ConvertTo-Ast -Code @'
Resolve-Path -LiteralPath $path -Relative
Resolve-Path -LiteralPath $path -Rel
Resolve-Path -LiteralPath $path -Relative:$true
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a splatted Resolve-Path call' {
      $ast = ConvertTo-Ast -Code 'Resolve-Path @parameters'

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report Resolve-Path assigned to a variable' {
      $ast = ConvertTo-Ast -Code @'
$pathInfo = Resolve-Path -LiteralPath $path
$pathInfos = @(Resolve-Path -LiteralPath $path)
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report Resolve-Path sent through a pipeline' {
      $ast = ConvertTo-Ast -Code @'
Resolve-Path -LiteralPath $path | Select-Object -ExpandProperty Path
$path | Resolve-Path | Select-Object -ExpandProperty Path
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report a bare Resolve-Path command' {
      $ast = ConvertTo-Ast -Code @'
Resolve-Path -LiteralPath $path
Resolve-Path -LiteralPath $path -Relative:$false
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'reports Resolve-Path with -Relative:$false when a property is accessed on its result' {
      $ast = ConvertTo-Ast -Code '(Resolve-Path -LiteralPath $path -Relative:$false).Path'

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'Resolve-Path -LiteralPath $path -Relative:$false'
    }
    It 'reports Resolve-Path when -Relative appears only as a string value' {
      $ast = ConvertTo-Ast -Code '(Resolve-Path -LiteralPath ''-Relative'').Path'

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 1
      $results[0].Extent.Text | Should-BeString -Expected 'Resolve-Path -LiteralPath ''-Relative'''
    }
    It 'does not report other System.IO.Path methods, instance calls, or other types' {
      $ast = ConvertTo-Ast -Code @'
[System.IO.Path]::GetDirectoryName($path)
[System.IO.Path]::Combine($firstPath, $secondPath)
$builder.GetFullPath($path)
[Foo.Path]::GetFullPath($path)
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report other commands or strings that mention the banned syntax' {
      $ast = ConvertTo-Ast -Code @'
Get-Command -Name Convert-Path
Get-Help -Name Resolve-Path
'[System.IO.Path]::GetFullPath($path)'
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'does not report Convert-Path when the path is a wildcard-containing literal bound to -Path' {
      $ast = ConvertTo-Ast -Code @'
Convert-Path -Path '*.ps1'
Convert-Path -Path 'dir[1]/*.txt'
Convert-Path -Path 'file?.ps1'
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'still reports Convert-Path when the path is a wildcard-containing literal bound to -LiteralPath' {
      $ast = ConvertTo-Ast -Code @'
Convert-Path -LiteralPath '*.ps1'
Convert-Path -LiteralPath 'dir[1]/*.txt'
'@

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected "Convert-Path -LiteralPath '*.ps1'"
      $results[1].Extent.Text | Should-BeString -Expected "Convert-Path -LiteralPath 'dir[1]/*.txt'"
    }
    It 'does not report Convert-Path when the path is a positional wildcard-containing literal' {
      $ast = ConvertTo-Ast -Code @'
Convert-Path '*.ps1'
Convert-Path 'dir[1]/*.txt'
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 0
    }
    It 'still reports Convert-Path when the path is a variable or splatted argument' {
      $ast = ConvertTo-Ast -Code @'
Convert-Path -Path $path
Convert-Path @parameters
'@

      $results = @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast)

      $results | Should-BeCollection -Count 2
      $results[0].Extent.Text | Should-BeString -Expected 'Convert-Path -Path $path'
      $results[1].Extent.Text | Should-BeString -Expected 'Convert-Path @parameters'
    }
    It 'reports a violation inside a nested script block once' {
      $ast = ConvertTo-Ast -Code @'
function Test-Something {
  Convert-Path -Path $path
}
$scriptBlock = { [System.IO.Path]::GetFullPath($path) }
'@

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $ast) | Should-BeCollection -Count 2
    }
    It 'skips nested script blocks that PSScriptAnalyzer passes separately' {
      $ast = ConvertTo-Ast -Code 'function Test-Something { Convert-Path -Path $path }'
      $nestedAst = $ast.FindAll(
        { param ($node) $node -is [System.Management.Automation.Language.ScriptBlockAst] -and $null -ne $node.Parent },
        $true
      ) | Select-Object -First 1

      @(Measure-PreferGetUnresolvedProviderPathFromPSPath -ScriptBlockAst $nestedAst) | Should-BeCollection -Count 0
    }
  }
  Context 'PSScriptAnalyzer integration' {
    It 'is discoverable through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition 'Convert-Path -Path $path' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-PreferGetUnresolvedProviderPathFromPSPath')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Convert-Path -Path $path'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a GetFullPath invocation through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition '[System.IO.Path]::GetFullPath($path)' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-PreferGetUnresolvedProviderPathFromPSPath')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected '[System.IO.Path]::GetFullPath($path)'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a Resolve-Path property access through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition '(Resolve-Path -LiteralPath $path).Path' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-PreferGetUnresolvedProviderPathFromPSPath')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Resolve-Path -LiteralPath $path'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
    It 'reports a Resolve-Path property access through the CustomRulePath parameter' {
      $rulePath = [WildcardPattern]::Escape($PSScriptRoot) | Split-Path -Parent | Join-Path -ChildPath 'Rules.psd1'

      $results = @(Invoke-CustomScriptAnalyzer -ScriptDefinition '(Resolve-Path -LiteralPath $path).Path' -CustomRulePath $rulePath)
      $ruleResults = @($results | Where-Object -Property RuleName -EQ 'rules\Measure-PreferGetUnresolvedProviderPathFromPSPath')

      $ruleResults | Should-BeCollection -Count 1
      $ruleResults[0].Extent.Text | Should-BeString -Expected 'Resolve-Path -LiteralPath $path'
      $ruleResults[0].SuggestedCorrections | Should-BeNull
    }
  }
}
