using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

function Measure-RequireCmdletBinding {
  <#
  .SYNOPSIS
    Use `[CmdletBinding()]` for every function.

  .DESCRIPTION
    Reports each function definition that does not declare the `CmdletBinding` attribute.
    An advanced function binds and validates its parameters the way a cmdlet does and gains the common parameters, which a simple function does not have.
    Declare the attribute with the parameter block: `function Test-Something { [CmdletBinding()] param () }`.
    A `filter` is a function definition as well, so the rule reports it too.
    It intentionally ignores a workflow and a class method, whose syntax does not take the attribute.
    It does not offer a correction, because adding the attribute changes how the function binds its parameters instead of only formatting the code.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_cmdletbindingattribute?view=powershell-5.1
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
    $messageTemplate = 'The function `{0}` does not declare the `[CmdletBinding()]` attribute. Add it before the parameter block.'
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
      # The parser nests a FunctionDefinitionAst in a FunctionMemberAst for a class method, where the attribute is not valid.
      if ($functionDefinition.Parent -is [FunctionMemberAst]) {
        continue
      }
      if ($functionDefinition.IsWorkflow) {
        continue
      }
      if (Test-CmdletBindingAttribute -ParameterBlock $functionDefinition.Body.ParamBlock) {
        continue
      }
      $record = @{
        Message  = ($messageTemplate -f $functionDefinition.Name)
        Extent   = $functionDefinition.Extent
        RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
        Severity = 'Warning'
      }
      [DiagnosticRecord]$record
    }
  }
}
function Test-CmdletBindingAttribute {
  <#
  .SYNOPSIS
    Tests whether a parameter block declares the CmdletBinding attribute.

  .DESCRIPTION
    A function definition without a parameter block cannot declare the attribute, so the test answers `$false` for a `$null` block.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [AllowNull()]
    [ParamBlockAst]
    $ParameterBlock
  )
  if ($null -eq $ParameterBlock) {
    return $false
  }
  # The parser keeps the attribute name as the author wrote it, either qualified or not.
  $attributeName = @(
    'CmdletBinding'
    'CmdletBindingAttribute'
    'System.Management.Automation.CmdletBindingAttribute'
  )
  foreach ($attribute in $ParameterBlock.Attributes) {
    if ($attribute.TypeName.Name -in $attributeName) {
      return $true
    }
  }
  return $false
}
