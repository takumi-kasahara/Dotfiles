using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-RequireParameterType {
  <#
  .SYNOPSIS
    Specify a type for every function parameter.

  .DESCRIPTION
    Reports each function parameter that does not declare a type, such as `param($Path)` or `param([Parameter(Mandatory)]$Path)`.
    Specify the type explicitly, as in `param([string]$Path)`, so the intended type is visible at the declaration.
    An attribute such as `[Parameter(Mandatory)]`, or a default value, does not count as a type.

    A `filter` is a function definition as well, so the rule reports its parameters too.
    It intentionally ignores a workflow and a class method.
    It also ignores script and script block parameter blocks, which are not function definitions.
    It does not offer a correction, because the intended type cannot be inferred from the declaration.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parameters?view=powershell-5.1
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
    $messageTemplate = 'Specify a type for parameter `${0}`.'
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
      $Ast -is [FunctionDefinitionAst]
    }
    foreach ($functionDefinition in $ScriptBlockAst.FindAll($predicate, $true)) {
      # The parser nests a FunctionDefinitionAst in a FunctionMemberAst for a class method, whose parameters are not in this parameter block.
      if ($functionDefinition.Parent -is [FunctionMemberAst]) {
        continue
      }
      if ($functionDefinition.IsWorkflow) {
        continue
      }
      $parameterBlock = $functionDefinition.Body.ParamBlock
      if ($null -eq $parameterBlock) {
        continue
      }
      foreach ($parameter in $parameterBlock.Parameters) {
        if (Test-ParameterType -Parameter $parameter) {
          continue
        }
        $record = @{
          Message  = ($messageTemplate -f $parameter.Name.VariablePath.UserPath)
          Extent   = $parameter.Extent
          RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
          Severity = 'Warning'
        }
        [DiagnosticRecord]$record
      }
    }
  }
}
function Test-ParameterType {
  <#
  .SYNOPSIS
    Tests whether a parameter declares a type.

  .DESCRIPTION
    A parameter without a type has the static type `System.Object`, which an explicit `[object]` declaration shares, so the test looks for a type constraint in the syntax instead.
    It inspects only the parameter's own attributes, not any descendant, so a typed default expression such as `param($Value = [string]$null)` does not count as a declared type.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [ParameterAst]
    $Parameter
  )
  foreach ($attribute in $Parameter.Attributes) {
    if ($attribute -is [TypeConstraintAst]) {
      return $true
    }
  }
  return $false
}
