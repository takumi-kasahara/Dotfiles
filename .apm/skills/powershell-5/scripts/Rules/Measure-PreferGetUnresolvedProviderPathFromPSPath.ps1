using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-PreferGetUnresolvedProviderPathFromPSPath {
  <#
  .SYNOPSIS
    Prefer `GetUnresolvedProviderPathFromPSPath` over `Convert-Path`, `Resolve-Path`, and `[System.IO.Path]::GetFullPath`.

  .DESCRIPTION
    Reports every `Convert-Path` command, `Resolve-Path` commands that do not effectively specify `-Relative` and whose result has a property accessed, and `[System.IO.Path]::GetFullPath` invocations.
    Use `$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)` instead: it resolves a path against the current PowerShell location and does not throw when the target does not exist, unlike `Convert-Path` and `Resolve-Path` without `-Relative`.
    `[System.IO.Path]::GetFullPath` resolves a relative path against the process current directory rather than the PowerShell location, so it returns a different path after `Set-Location`.
    For example, replace `Convert-Path -Path $path` and `[System.IO.Path]::GetFullPath($path)` with `$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)`.

    `Resolve-Path` returns `System.Management.Automation.PathInfo` objects, so a command whose result is assigned to a variable, sent through a pipeline, or output directly is not reported; the `PathInfo` objects themselves may be what the caller needs.
    Only direct property or method access on the result, such as `(Resolve-Path $path).Path`, is reported, because `GetUnresolvedProviderPathFromPSPath` returns that path string directly.
    Access through a variable assigned from `Resolve-Path` is not tracked.

    A `Resolve-Path` command that specifies `-Relative` is not reported, including an unambiguous abbreviation such as `-Rel` and the colon form `-Relative:$true`.
    A splatted `Resolve-Path` call is not reported, because the splatted arguments cannot be inspected.
    A splatted `Convert-Path` call is reported by command name alone.
    The rule reports `[System.IO.Path]::GetFullPath` in the `[IO.Path]` and `[Path]` forms as well, and ignores instance calls and other `System.IO.Path` methods such as `GetDirectoryName`.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.pathintrinsics.getunresolvedproviderpathfrompspath?view=powershellsdk-1.1.0

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/convert-path?view=powershell-5.1

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/resolve-path?view=powershell-5.1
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
    $convertPathMessage = 'Use `GetUnresolvedProviderPathFromPSPath` instead of `Convert-Path`.'
    $resolvePathMessage = 'Use `GetUnresolvedProviderPathFromPSPath` instead of accessing a property on the result of `Resolve-Path`.'
    $getFullPathMessage = 'Use `GetUnresolvedProviderPathFromPSPath` instead of `[System.IO.Path]::GetFullPath`, which resolves relative paths against the process current directory rather than the PowerShell location.'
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
      if ($Ast -is [InvokeMemberExpressionAst]) {
        return ($Ast.Static -and $Ast.Member.Value -eq 'GetFullPath')
      }
      if ($Ast -isnot [CommandAst]) {
        return $false
      }
      $commandName = $Ast.GetCommandName()
      if ($null -eq $commandName) {
        return $false
      }
      $name = $commandName.Split('\')[-1]
      return ($name -eq 'Convert-Path' -or $name -eq 'Resolve-Path')
    }
    foreach ($node in $ScriptBlockAst.FindAll($predicate, $true)) {
      if ($node -is [CommandAst]) {
        $name = $node.GetCommandName().Split('\')[-1]
        if ($name -eq 'Resolve-Path') {
          if ((Test-RelativeParameter -Command $node) -or -not (Test-ResolvePathPropertyAccess -Command $node)) {
            continue
          }
          $message = $resolvePathMessage
        } else {
          # `Convert-Path` expands wildcards in its path argument, while
          # `GetUnresolvedProviderPathFromPSPath` leaves them unresolved. Do not
          # suggest the replacement when the path is a wildcard-containing string
          # literal bound to a wildcard-accepting path parameter, because the
          # replacement would collapse a collection of matching paths into one
          # literal pattern. A `-LiteralPath` argument is taken literally, so it
          # is still reported; variable and splatted paths cannot be inspected and
          # are reported by command name alone.
          if (Test-ConvertPathWildcardArgument -Command $node) {
            continue
          }
          $message = $convertPathMessage
        }
      } else {
        if (-not (Test-GetFullPathInvocation -Invocation $node)) {
          continue
        }
        $message = $getFullPathMessage
      }
      $record = @{
        Message  = $message
        Extent   = $node.Extent
        RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
        Severity = 'Warning'
      }
      [DiagnosticRecord]$record
    }
  }
}
function Test-RelativeParameter {
  <#
  .SYNOPSIS
    Tests whether a `Resolve-Path` command specifies the `-Relative` parameter.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  foreach ($element in $Command.CommandElements) {
    if ($element -is [VariableExpressionAst] -and $element.Splatted) {
      # The splatted arguments may specify `-Relative` and cannot be inspected.
      return $true
    }
    if ($element -isnot [CommandParameterAst]) {
      continue
    }
    $parameterName = $element.ParameterName
    if ($parameterName.Length -eq 0 -or -not 'Relative'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      continue
    }
    $argument = $element.Argument
    if ($argument -is [VariableExpressionAst] -and $argument.VariablePath.UserPath -eq 'false') {
      continue
    }
    return $true
  }
  return $false
}
function Test-ResolvePathPropertyAccess {
  <#
  .SYNOPSIS
    Tests whether a property or method is accessed on the result of a `Resolve-Path` command.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  # Unwrap the constructs that preserve the command result, such as parentheses, a pipeline, an array, and an index into the result.
  $node = $Command
  while ($null -ne $node.Parent) {
    $parent = $node.Parent
    if ($parent -is [MemberExpressionAst] -or $parent -is [InvokeMemberExpressionAst]) {
      return [object]::ReferenceEquals($node, $parent.Expression)
    }
    if ($parent -is [IndexExpressionAst] -and -not [object]::ReferenceEquals($node, $parent.Target)) {
      return $false
    }
    if ($parent -isnot [ParenExpressionAst] -and $parent -isnot [PipelineAst] -and $parent -isnot [StatementBlockAst] -and $parent -isnot [ArrayExpressionAst] -and $parent -isnot [SubExpressionAst] -and $parent -isnot [CommandExpressionAst] -and $parent -isnot [IndexExpressionAst]) {
      return $false
    }
    $node = $parent
  }
  return $false
}
function Test-ConvertPathWildcardArgument {
  <#.SYNOPSIS
    Tests whether a `Convert-Path` command passes a wildcard-containing string literal to a path parameter.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  # In `-Path '*.ps1'`, the parameter element and the value element are separate
  # command elements. `Path` is also position 0, so a bare `Convert-Path '*.ps1'`
  # passes the pattern positionally. Track the preceding path parameter (or the
  # command name for the positional case) and inspect the value element that
  # follows it.
  $previousParameterName = $null
  $commandNameSeen = $false
  foreach ($element in $Command.CommandElements) {
    if ($element -is [CommandParameterAst]) {
    $parameterName = $element.ParameterName
      if ($parameterName.Length -ne 0 -and @('Path', 'LiteralPath') -contains $parameterName) {
        $previousParameterName = $parameterName
      } else {
        $previousParameterName = $null
      }
      $commandNameSeen = $false
      continue
    }
    if ($null -eq $previousParameterName -and -not $commandNameSeen) {
      # The first element is the command name; remember it so the next element,
      # which binds positionally to `Path`, is treated as a path value.
      if (-not $commandNameSeen) {
        $commandNameSeen = $true
      }
      continue
    }
    # The value element of `-Path '*.ps1'` / `Convert-Path '*.ps1'` is a string
    # constant; an expression such as a variable cannot be inspected as a literal
    # pattern.
    $literalValue = $null
    if ($element -is [StringConstantExpressionAst]) {
      $literalValue = $element.Value
    } elseif ($element -is [CommandParameterAst] -and $element.Argument -is [StringConstantExpressionAst]) {
      $literalValue = $element.Argument.Value
    }
    if ($null -eq $literalValue) {
      $previousParameterName = $null
      $commandNameSeen = $false
      continue
    }
    if (-not [WildcardPattern]::ContainsWildcardCharacters($literalValue)) {
      $previousParameterName = $null
      $commandNameSeen = $false
      continue
    }
    if ('LiteralPath'.Equals($previousParameterName, [StringComparison]::OrdinalIgnoreCase)) {
      # `-LiteralPath` takes backticks literally, so the wildcard characters are
      # not interpreted as a pattern and the replacement is safe.
      $previousParameterName = $null
      $commandNameSeen = $false
      continue
    }
    return $true
  }
  return $false
}
function Test-GetFullPathInvocation {
  <#
  .SYNOPSIS
    Tests whether an invocation is a static `[System.IO.Path]::GetFullPath` call.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [InvokeMemberExpressionAst]
    $Invocation
  )
  if (-not $Invocation.Static -or $Invocation.Member.Value -ne 'GetFullPath') {
    return $false
  }
  if ($Invocation.Expression -isnot [TypeExpressionAst]) {
    return $false
  }
  return ($Invocation.Expression.TypeName.FullName -in 'System.IO.Path', 'IO.Path', 'Path')
}
