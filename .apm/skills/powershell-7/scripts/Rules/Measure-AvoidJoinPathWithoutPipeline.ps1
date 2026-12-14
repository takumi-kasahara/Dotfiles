using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-AvoidJoinPathWithoutPipeline {
  <#
  .SYNOPSIS
    Pass the path through the pipeline into `Join-Path -ChildPath`.

  .DESCRIPTION
    Reports `Join-Path` commands that supply the path as an argument, such as `Join-Path $PSScriptRoot 'src\module.psm1'` or `Join-Path -Path $PSScriptRoot -ChildPath 'src'`.
    Pass the path through the pipeline instead: `$PSScriptRoot | Join-Path -ChildPath 'src\module.psm1'`.
    The path is reported when `-Path` is named, including an unambiguous abbreviation, or when the first positional argument binds to it.
    The rule intentionally ignores commands that only name `-ChildPath`, because the path then has to come from the pipeline, and splatted arguments whose binding cannot be inferred from the syntax.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/join-path?view=powershell-7.6
  #>
  [CmdletBinding()]
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseOutputTypeCorrectly', '', Justification = 'Custom rules declare DiagnosticRecord[] but emit one record per violation.')]
  [OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [ScriptBlockAst]
    $ScriptBlockAst
  )
  begin {
    $message = 'Pass the path through the pipeline into `Join-Path -ChildPath` instead of supplying the path as an argument.'
  }
  process {
    # PSScriptAnalyzer calls the rule once per ScriptBlockAst, including nested script blocks.
    if ($null -ne $ScriptBlockAst.Parent) {
      return
    }
    $predicate = {
      param (
        [Ast]
        $Ast
      )
      if ($Ast -isnot [CommandAst]) {
        return $false
      }
      $commandName = $Ast.GetCommandName()
      if ($null -eq $commandName) {
        return $false
      }
      return ($commandName.Split('\')[-1] -eq 'Join-Path')
    }
    foreach ($command in $ScriptBlockAst.FindAll($predicate, $true)) {
      if (-not (Test-PathArgument -Command $command)) {
        continue
      }
      $record = @{
        Message  = $message
        Extent   = $command.Extent
        RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
        Severity = 'Warning'
      }
      [DiagnosticRecord]$record
    }
  }
}
function Test-PathArgument {
  <#
  .SYNOPSIS
    Tests whether a `Join-Path` command supplies the path as an argument instead of through the pipeline.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  # Join-Path switches; every other parameter consumes the next element as its argument.
  $switchParameterNames = @('Resolve', 'Verbose', 'Debug')
  $elements = $Command.CommandElements
  for ($index = 1; $index -lt $elements.Count; $index++) {
    $element = $elements[$index]
    if ($element -is [VariableExpressionAst] -and $element.Splatted) {
      return $false
    }
    if ($element -isnot [CommandParameterAst]) {
      # Path is the only parameter in position 0, so the first positional argument binds to it.
      return $true
    }
    $parameterName = $element.ParameterName
    if ($parameterName.Length -ge 2 -and 'Path'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      return $true
    }
    if ($null -ne $element.Argument) {
      continue
    }
    $isSwitch = $false
    foreach ($switchParameterName in $switchParameterNames) {
      if ($switchParameterName.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
        $isSwitch = $true
        break
      }
    }
    if (-not $isSwitch -and $index + 1 -lt $elements.Count) {
      $index++
    }
  }
  return $false
}
