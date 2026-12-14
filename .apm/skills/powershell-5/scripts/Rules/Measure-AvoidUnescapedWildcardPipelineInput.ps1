using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

# Parameter metadata does not say whether a parameter reads its value as a wildcard pattern, so the rule keeps the pipeline-bound parameters that PowerShell documents as wildcards.
$script:WildcardPipelineParameter = @{
  'Copy-Item'       = 'Path'
  'Get-Alias'       = 'Name'
  'Get-ChildItem'   = 'Path'
  'Get-Command'     = 'Name'
  'Get-Item'        = 'Path'
  'Get-Module'      = 'Name'
  'Get-TypeData'    = 'TypeName'
  'Move-Item'       = 'Path'
  'Remove-Item'     = 'Path'
  'Remove-TypeData' = 'TypeName'
  'Rename-Item'     = 'Path'
  'Resolve-Path'    = 'Path'
  'Split-Path'      = 'Path'
  'Test-Path'       = 'Path'
  'Update-TypeData' = 'TypeName'
}

# Commands whose output is text rather than objects. Piping such output into a
# wildcard-accepting parameter can let wildcard characters in the text match
# unintended paths, so the output is not treated as wildcard-safe.
$script:TextOutputCommand = @{
  'Get-Content' = $true
}

function Measure-AvoidUnescapedWildcardPipelineInput {
  <#
  .SYNOPSIS
    Escape pipeline input that binds to a parameter which accepts wildcards.

  .DESCRIPTION
    Reports commands that receive pipeline input into a wildcard-accepting parameter, such as `Split-Path -Path` or `Get-Command -Name`, when the value is not escaped.

    A `*`, `?` or `[` in the value is then read as a wildcard pattern, so `$path | Split-Path -Extension` can split a different path than the caller meant.
    Escape the value with `[WildcardPattern]::Escape()` before piping it: `[WildcardPattern]::Escape($path) | Split-Path -Extension`.
    Parameter metadata does not say whether a parameter reads its value as a wildcard pattern, so the rule keeps the cmdlets and parameters that PowerShell documents as wildcards and ignores commands that join their paths literally, such as `Join-Path`, and functions, whose parameter semantics the rule cannot know.
    It intentionally ignores string literals, which carry no unknown wildcard characters; pipeline output from a command is usually objects rather than arbitrary strings, but commands documented to emit text (such as Get-Content) are not treated as safe: their text can contain wildcard characters that a downstream command interprets as a pattern.
    It also ignores commands that bind a wildcard-accepting parameter themselves, through an argument or a splat, because pipeline input then binds elsewhere or the binding cannot be inferred from the syntax.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcards?view=powershell-5.1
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
    $messageTemplate = 'Pipeline input binds to `-{0}`, which reads `*`, `?` and `[` as wildcards. Escape the value with `[WildcardPattern]::Escape()` before piping it.'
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
      $Ast -is [PipelineAst]
    }
    foreach ($pipeline in $ScriptBlockAst.FindAll($predicate, $true)) {
      $elements = $pipeline.PipelineElements
      for ($index = 1; $index -lt $elements.Count; $index++) {
        $command = $elements[$index] -as [CommandAst]
        if ($null -eq $command) {
          continue
        }
        $commandName = $command.GetCommandName()
        if ($null -eq $commandName) {
          continue
        }
        $parameterName = Get-WildcardPipelineParameter -CommandName $commandName
        if ($null -eq $parameterName) {
          continue
        }
        if (Test-WildcardParameterArgument -Command $command -ParameterName $parameterName) {
          continue
        }
        if (Test-SafeWildcardValue -CommandBase $elements[$index - 1]) {
          continue
        }
        $record = @{
          Message  = ($messageTemplate -f $parameterName)
          Extent   = $command.Extent
          RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
          Severity = 'Warning'
        }
        [DiagnosticRecord]$record
      }
    }
  }
}
function Get-WildcardPipelineParameter {
  <#
  .SYNOPSIS
    Gets the parameter of a command that reads pipeline input as a wildcard pattern.
  #>
  [CmdletBinding()]
  [OutputType([string])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $CommandName
  )
  $name = $CommandName
  $separator = $name.LastIndexOf('\')
  if ($separator -ge 0) {
    # Drop the module qualification of a command such as Microsoft.PowerShell.Management\Split-Path.
    $name = $name.Substring($separator + 1)
  }
  if ($script:WildcardPipelineParameter.ContainsKey($name)) {
    return $script:WildcardPipelineParameter[$name]
  }
  return $null
}
function Test-WildcardParameterArgument {
  <#
  .SYNOPSIS
    Tests whether a command binds its wildcard-accepting parameter itself instead of receiving the value from the pipeline.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command,
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $ParameterName
  )
  $elements = $Command.CommandElements
  for ($index = 1; $index -lt $elements.Count; $index++) {
    $element = $elements[$index]
    if ($element -is [VariableExpressionAst] -and $element.Splatted) {
      # The splatted parameters cannot be inferred from the syntax.
      return $true
    }
    if ($element -isnot [CommandParameterAst]) {
      # A positional argument may bind the wildcard-accepting parameter.
      return $true
    }
    if ($ParameterName.StartsWith($element.ParameterName, [StringComparison]::OrdinalIgnoreCase)) {
      return $true
    }
    if ($null -eq $element.Argument -and $index + 1 -lt $elements.Count) {
      # Skip the argument of a named parameter so that it is not mistaken for a positional argument.
      $index++
    }
  }
  return $false
}
function Test-SafeWildcardValue {
  <#
  .SYNOPSIS
    Tests whether a piped value cannot be affected by wildcard interpretation.

  .DESCRIPTION
    A value is safe when `[WildcardPattern]::Escape()` already escaped it, when it is a string literal, or when the pipeline element invokes a command, because the element then carries objects instead of an arbitrary string.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandBaseAst]
    $CommandBase
  )
  if ($CommandBase -is [CommandExpressionAst]) {
    # A variable, literal, subexpression, or member access carries an unknown
    # value, so it cannot be assumed safe here; fall through to the checks below.
  } elseif ($CommandBase -is [CommandAst]) {
    # Pipeline elements that invoke a command carry objects rather than
    # arbitrary strings, unless the command is known to emit text. Text output
    # may contain wildcard characters that a downstream wildcard-accepting
    # parameter interprets as a pattern, so such output is not wildcard-safe.
    if ($script:TextOutputCommand.ContainsKey($CommandBase.GetCommandName())) {
      return $false
    }
    return $true
  } else {
    return $true
  }
  $expression = $CommandBase.Expression
  if ($expression -is [StringConstantExpressionAst]) {
    return $true
  }
  if ($expression -is [InvokeMemberExpressionAst]) {
    $member = $expression.Member.Extent.Text
    $typeName = $expression.Expression.Extent.Text
    if ($expression.Static -and $member -eq 'Escape' -and $typeName -match '^\[(?:[A-Za-z0-9_.]+\.)?WildcardPattern\]$') {
      return $true
    }
  }
  $predicate = {
    param (
      [Ast]
      $Ast
    )
    $Ast -is [CommandAst]
  }
  foreach ($ast in $expression.Find($predicate, $false)) {
    if ($ast -is [CommandAst]) {
      return $true
    }
  }
  return $false
}
