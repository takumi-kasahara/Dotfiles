using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Collections.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-AvoidNewObject {
  <#
  .SYNOPSIS
    Prefer the `new()` method over `New-Object`.

  .DESCRIPTION
    Reports `New-Object` commands that use the Net parameter set, such as `New-Object -TypeName System.IO.FileInfo -ArgumentList $path`.
    Prefer the type's `new()` method instead: `[System.IO.FileInfo]::new($path)`.
    The ComObject parameter set (`New-Object -ComObject`) has no constructor equivalent and is not reported.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_object_creation?view=powershell-5.1

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/new-object?view=powershell-5.1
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
    $message = 'Use the `new()` method of the type instead of New-Object (for example, `[System.IO.FileInfo]::new($path)`).'
    $correctionDescription = 'Replace `New-Object` with the `new()` method of the type.'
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
      return ($commandName.Split('\')[-1] -eq 'New-Object')
    }
    foreach ($command in $ScriptBlockAst.FindAll($predicate, $true)) {
      $details = Get-NewObjectDetail -Command $command
      if (-not $details.IsNetParameterSet) {
        continue
      }
      $record = @{
        Message  = $message
        Extent   = $command.Extent
        RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
        Severity = 'Warning'
      }
      if (-not $details.HasProperty) {
        $replacement = Get-ConstructorExpression -Details $details
        if ($null -ne $replacement) {
          $correction = [CorrectionExtent]::new(
            $command.Extent.StartLineNumber,
            $command.Extent.EndLineNumber,
            $command.Extent.StartColumnNumber,
            $command.Extent.EndColumnNumber,
            $replacement,
            $command.Extent.File,
            $correctionDescription
          )
          $record.SuggestedCorrections = [CorrectionExtent[]]@($correction)
        }
      }
      [DiagnosticRecord]$record
    }
  }
}
function Get-NewObjectDetail {
  [CmdletBinding()]
  [OutputType([pscustomobject])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  $typeArgument = $null
  $argumentListArgument = $null
  $hasProperty = $false
  $isComParameterSet = $false
  $positionalArguments = [List[Ast]]::new()
  $elements = $Command.CommandElements
  for ($index = 1; $index -lt $elements.Count; $index++) {
    $element = $elements[$index]
    if ($element -isnot [CommandParameterAst]) {
      $positionalArguments.Add($element)
      continue
    }
    $argument = $element.Argument
    if ($null -eq $argument -and $index + 1 -lt $elements.Count -and $elements[$index + 1] -isnot [CommandParameterAst]) {
      $argument = $elements[$index + 1]
      $index++
    }
    $parameterName = $element.ParameterName
    if ($parameterName.Length -ge 3 -and 'ComObject'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      $isComParameterSet = $true
    } elseif ('Strict'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      $isComParameterSet = $true
    } elseif ('TypeName'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      $typeArgument = $argument
    } elseif ('ArgumentList'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      $argumentListArgument = $argument
    } elseif ('Property'.StartsWith($parameterName, [StringComparison]::OrdinalIgnoreCase)) {
      $hasProperty = $true
    }
  }
  $firstPositional = $null
  if ($positionalArguments.Count -gt 0) {
    $firstPositional = $positionalArguments[0]
  }
  $isSplat = $null -ne $firstPositional -and $firstPositional -is [VariableExpressionAst] -and $firstPositional.Splatted
  $hasNetArgument = $null -ne $typeArgument -or $null -ne $argumentListArgument -or $hasProperty -or ($positionalArguments.Count -gt 0 -and -not $isSplat)
  [pscustomobject]@{
    IsNetParameterSet    = (-not $isComParameterSet -and $hasNetArgument)
    TypeArgument         = $typeArgument
    ArgumentListArgument = $argumentListArgument
    HasProperty          = $hasProperty
    PositionalArguments  = $positionalArguments.ToArray()
  }
}
function Get-ConstructorExpression {
  [CmdletBinding()]
  [OutputType([string])]
  param (
    [Parameter(Mandatory)]
    [pscustomobject]
    $Details
  )
  $type = $Details.TypeArgument
  $arguments = $Details.ArgumentListArgument
  $positionals = $Details.PositionalArguments
  if ($null -ne $type) {
    if ($null -ne $arguments) {
      if ($positionals.Count -gt 0) {
        return $null
      }
    } elseif ($positionals.Count -gt 1) {
      return $null
    } elseif ($positionals.Count -eq 1) {
      $arguments = $positionals[0]
    }
  } else {
    if ($positionals.Count -eq 0 -or $positionals.Count -gt 2) {
      return $null
    }
    $type = $positionals[0]
    if ($null -eq $arguments) {
      if ($positionals.Count -eq 2) {
        $arguments = $positionals[1]
      }
    } elseif ($positionals.Count -ne 1) {
      return $null
    }
  }
  if ($type -isnot [StringConstantExpressionAst]) {
    return $null
  }
  $argumentsText = Get-ConstructorArgumentsText -Argument $arguments
  if ($null -eq $argumentsText) {
    return $null
  }
  return "[$($type.Value)]::new($argumentsText)"
}
function Get-ConstructorArgumentsText {
  [CmdletBinding()]
  [OutputType([string])]
  param (
    [AllowNull()]
    [Ast]
    $Argument
  )
  if ($null -eq $Argument) {
    return ''
  }
  if ($Argument -is [VariableExpressionAst] -and $Argument.Splatted) {
    return $null
  }
  if ($Argument -is [ParenExpressionAst]) {
    $elements = $Argument.Pipeline.PipelineElements
    if ($elements.Count -ne 1 -or $elements[0] -isnot [CommandExpressionAst]) {
      return $null
    }
    return (Get-ConstructorArgumentsText -Argument $elements[0].Expression)
  }
  if ($Argument -is [ArrayExpressionAst]) {
    $texts = [List[string]]::new()
    foreach ($statement in $Argument.SubExpression.Statements) {
      if ($statement -isnot [PipelineAst] -or $statement.PipelineElements.Count -ne 1 -or $statement.PipelineElements[0] -isnot [CommandExpressionAst]) {
        return $null
      }
      $text = Get-ConstructorArgumentsText -Argument $statement.PipelineElements[0].Expression
      if ($null -eq $text) {
        return $null
      }
      $texts.Add($text)
    }
    return ($texts -join ', ')
  }
  if ($Argument -is [ArrayLiteralAst]) {
    $texts = [List[string]]::new()
    foreach ($element in $Argument.Elements) {
      $text = Get-ConstructorArgumentsText -Argument $element
      if ($null -eq $text) {
        return $null
      }
      $texts.Add($text)
    }
    return ($texts -join ', ')
  }
  if ($Argument -is [StringConstantExpressionAst]) {
    if ($Argument.StringConstantType -eq [StringConstantType]::BareWord) {
      return "'$($Argument.Value.Replace("'", "''"))'"
    }
    return $Argument.Extent.Text
  }
  if ($Argument -is [ExpandableStringExpressionAst] -or $Argument -is [ConstantExpressionAst] -or $Argument -is [UnaryExpressionAst]) {
    return $Argument.Extent.Text
  }
  return $null
}
