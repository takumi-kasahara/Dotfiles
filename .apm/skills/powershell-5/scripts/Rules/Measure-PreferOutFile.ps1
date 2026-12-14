using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-PreferOutFile {
  <#
  .SYNOPSIS
    Prefer `Out-File` over `Add-Content` and `Set-Content`.

  .DESCRIPTION
    Reports `Add-Content` and `Set-Content` commands, including module-qualified names such as `Microsoft.PowerShell.Management\Set-Content`.
    Use `Out-File` instead: it creates a new file, appends to an existing one with `-Append` (the `Add-Content` equivalent), and supports `-NoClobber` to prevent overwriting an existing file.
    It also does not take a read lock on the target file, avoiding sharing violations.
    For example, replace `Add-Content -Path $path -Value $value` with `$value | Out-File -FilePath $path -Append`.

    A call that names `-Stream` is not reported, because `Out-File` cannot write to an alternate data stream.
    The rule reports the command name alone, so it also reports a splatted `Add-Content`/`Set-Content` call whose arguments cannot be inspected.
    It also reports `Out-File` commands that do not name `-Encoding`, including an unambiguous abbreviation such as `-Enc`.
    Windows PowerShell 5.1 defaults `-Encoding` to `unicode` (UTF-16 LE), so specify `-Encoding utf8` explicitly.
    A splatted `Out-File` call is not reported for `-Encoding`, because the splatted arguments cannot be inspected.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/out-file?view=powershell-5.1

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/add-content?view=powershell-5.1

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/set-content?view=powershell-5.1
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
      $name = $commandName.Split('\')[-1]
      return ($name -eq 'Add-Content' -or $name -eq 'Set-Content' -or $name -eq 'Out-File')
    }
    foreach ($command in $ScriptBlockAst.FindAll($predicate, $true)) {
      $name = $command.GetCommandName().Split('\')[-1]
      if ($name -eq 'Out-File') {
        if ((Test-EncodingParameter -Command $command) -or (Test-SplattedArgument -Command $command)) {
          continue
        }
        $message = 'Specify `-Encoding utf8` explicitly instead of relying on the default `unicode` encoding.'
      } else {
        if (Test-StreamParameter -Command $command) {
          continue
        }
        $message = 'Use `Out-File` instead of `Set-Content`.'
        if ($name -eq 'Add-Content') {
          $message = 'Use `Out-File -Append` instead of `Add-Content`.'
        }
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
function Test-StreamParameter {
  <#
  .SYNOPSIS
    Tests whether a `Set-Content` or `Add-Content` command names the `-Stream` parameter.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  foreach ($element in $Command.CommandElements) {
    if ($element -isnot [CommandParameterAst]) {
      continue
    }
    # `Stream` is the only `Add-Content`/`Set-Content` parameter that starts with `S`, so any unambiguous abbreviation binds to it.
    if ('Stream'.StartsWith($element.ParameterName, [StringComparison]::OrdinalIgnoreCase)) {
      return $true
    }
  }
  return $false
}
function Test-EncodingParameter {
  <#
  .SYNOPSIS
    Tests whether an `Out-File` command names the `-Encoding` parameter.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  foreach ($element in $Command.CommandElements) {
    if ($element -isnot [CommandParameterAst]) {
      continue
    }
    $parameterName = $element.ParameterName
    if ($parameterName.Length -gt 0 -and 'Encoding'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      return $true
    }
  }
  return $false
}
function Test-SplattedArgument {
  <#
  .SYNOPSIS
    Tests whether a command splats any of its arguments.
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
      return $true
    }
  }
  return $false
}
