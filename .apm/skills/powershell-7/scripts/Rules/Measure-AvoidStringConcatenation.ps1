using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-AvoidStringConcatenation {
  <#
  .SYNOPSIS
    Do not use `+` for string concatenation.

  .DESCRIPTION
    Reports `+` operations that concatenate strings, such as `"value: " + $value`.
    Prefer string interpolation (`"value: $value"`) or the format operator (`"value: {0}" -f $value`) instead.

    An operand is treated as a string when it is a string literal, an expandable string, a `[string]` cast, or a `ToString()` call.
    A `+` chain is reported once, at the outermost expression.

    The rule intentionally ignores `+=`, because the same operator appends elements to arrays, and operands whose type cannot be inferred from the syntax, such as variables, properties, and command output.

    A statically known numeric left operand is not reported: PowerShell coerces the right operand to the left operand's type, so `1 + '2'` performs numeric addition rather than string concatenation.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_quoting_rules?view=powershell-7.6

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_operators?view=powershell-7.6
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
    $message = 'Do not use `+` for string concatenation. Use string interpolation (`"value: $value"`) or the format operator (`"value: {0}" -f $value`) instead.'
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
      return ($Ast -is [BinaryExpressionAst] -and $Ast.Operator -eq [TokenKind]::Plus)
    }
    foreach ($binary in $ScriptBlockAst.FindAll($predicate, $true)) {
      if (-not (Test-StringConcatenation -Binary $binary)) {
        continue
      }
      if (Test-StringConcatenation -Binary $binary.Parent) {
        continue
      }
      $record = @{
        Message  = $message
        Extent   = $binary.Extent
        RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
        Severity = 'Warning'
      }
      [DiagnosticRecord]$record
    }
  }
}
function Test-StringConcatenation {
  <#
  .SYNOPSIS
    Tests whether an AST node is a `+` operation on a string operand.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [AllowNull()]
    [Ast]
    $Binary
  )
  if ($Binary -isnot [BinaryExpressionAst] -or $Binary.Operator -ne [TokenKind]::Plus) {
    return $false
  }
  # PowerShell coerces the right operand to the left operand's type for `+`,
  # so a statically known numeric left operand performs numeric addition even
  # when the right operand is a string literal (for example, `1 + '2'` yields 3).
  if (Test-NumericOperand -Ast $Binary.Left) {
    return $false
  }
  return ((Test-StringOperand -Ast $Binary.Left) -or (Test-StringOperand -Ast $Binary.Right))
}
function Test-NumericOperand {
  <#
  .SYNOPSIS
    Tests whether an AST node is statically known to produce a numeric value.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [Ast]
    $Ast
  )
  if ($Ast -is [ConstantExpressionAst]) {
    return ($Ast.Value -is [ValueType] -and $Ast.Value -isnot [string])
  }
  if ($Ast -is [ConvertExpressionAst]) {
    $typeName = $Ast.Type.TypeName.Name
    if ($typeName -eq 'string' -or $typeName -eq 'System.String') {
      return $false
    }
    $numericTypes = @(
      'bool'
      'byte'
      'sbyte'
      'short'
      'ushort'
      'int'
      'uint'
      'long'
      'ulong'
      'single'
      'double'
      'decimal'
      'Boolean'
      'Byte'
      'SByte'
      'Int16'
      'UInt16'
      'Int32'
      'UInt32'
      'Int64'
      'UInt64'
      'Single'
      'Double'
      'Decimal'
      'System.Byte'
      'System.SByte'
      'System.Int16'
      'System.UInt16'
      'System.Int32'
      'System.UInt32'
      'System.Int64'
      'System.UInt64'
      'System.Single'
      'System.Double'
      'System.Decimal'
    )
    return ($typeName -in $numericTypes)
  }
  return $false
}
function Test-StringOperand {
  <#
  .SYNOPSIS
    Tests whether an AST node is statically known to produce a string.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [Ast]
    $Ast
  )
  if ($Ast -is [StringConstantExpressionAst] -or $Ast -is [ExpandableStringExpressionAst]) {
    return $true
  }
  if ($Ast -is [ConvertExpressionAst]) {
    $typeName = $Ast.Type.TypeName.Name
    return ($typeName -eq 'string' -or $typeName -eq 'System.String')
  }
  if ($Ast -is [InvokeMemberExpressionAst] -and $Ast.Member -is [StringConstantExpressionAst]) {
    return ($Ast.Member.Value -eq 'ToString')
  }
  return $false
}
