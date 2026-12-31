function ConvertTo-Ast {
  <#
  .SYNOPSIS
    Parses PowerShell code into an AST for the rule tests.

  .DESCRIPTION
    The rule tests dot-source this helper instead of repeating the parser boilerplate.
    A parse error stops the test with the parser message, so a broken snippet never produces a partial AST.

  .EXAMPLE
    ```powershell
    . ($PSScriptRoot | Join-Path -ChildPath '.ConvertToAst.ps1')
    $ast = ConvertTo-Ast -Code '"value: " + $value'
    ```

  .INPUTS
    None

  .OUTPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .LINK
    https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/create-custom-rule?view=ps-modules
  #>
  [CmdletBinding()]
  [OutputType([System.Management.Automation.Language.ScriptBlockAst])]
  param (
    [Parameter(Mandatory)]
    [string]
    $Code
  )
  $tokens = $null
  $errors = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseInput($Code, [ref]$tokens, [ref]$errors)
  if ($null -ne $errors -and $errors.Count -gt 0) {
    throw "Failed to parse the test code: $($errors[0].Message)"
  }
  return $ast
}
