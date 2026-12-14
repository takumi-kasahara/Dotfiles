using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

# The dot-source operator takes a script path instead of a parameter, and Pester passes the test name and the test body positionally as its documented syntax, so the rule keeps those commands quiet.
$script:ExemptCommand = @(
  '.'
  'AfterAll'
  'AfterEach'
  'BeforeAll'
  'BeforeDiscovery'
  'BeforeEach'
  'Context'
  'Describe'
  'It'
)
# Resolving a command name searches the session, so the rule caches every name it has already resolved.
$script:IsNativeCommand = @{}
# Whether a parameter of a resolved command is a switch that consumes no argument, cached by command and parameter name.
$script:SwitchParameter = @{}

function Measure-AvoidPositionalParameters {
  <#
  .SYNOPSIS
    Specify the parameter name of every argument in a command call.

  .DESCRIPTION
    Reports each argument that binds to a parameter by position instead of by name.
    A positional argument hides the parameter it binds to, so a change to the parameter order silently changes the meaning of the call: `Get-ChildItem 'C:\src'` reads a path only because `-Path` sits at position 0; name it instead: `Get-ChildItem -Path 'C:\src'`.
    The built-in `PSAvoidUsingPositionalParameters` rule reports a command only when it passes three or more positional arguments, so this rule covers the calls that the built-in rule leaves alone.
    It intentionally ignores an argument that directly follows a parameter name, which it reads as that parameter's value, so comparison syntax such as `Where-Object -Property Name -EQ 'x'` stays quiet.
    It also ignores script blocks, whose parameter is evident from the block, splatted arguments, the dot-source operator, native commands, which have no PowerShell parameters, and Pester's own commands, whose positional form is the documented syntax. A .ps1 script invoked by path is treated as a parameterized command, since its parameters bind invocation arguments by position.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters?view=powershell-5.1
  #>
  [CmdletBinding()]
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'The rule name mirrors the guideline name and the built-in PSAvoidUsingPositionalParameters rule.')]
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseOutputTypeCorrectly', '', Justification = 'Custom rules declare DiagnosticRecord[] but emit one record per violation.')]
  [OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [ScriptBlockAst]
    $ScriptBlockAst
  )
  begin {
    $messageTemplate = 'The argument `{0}` binds to a parameter by position. Use the parameter name instead.'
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
      $Ast -is [CommandAst]
    }
    foreach ($command in $ScriptBlockAst.FindAll($predicate, $true)) {
      $commandName = $command.GetCommandName()
      if ([string]::IsNullOrEmpty($commandName)) {
        continue
      }
      if (Test-ExemptCommand -CommandName $commandName) {
        continue
      }
      if (Test-NativeCommand -CommandName $commandName) {
        continue
      }
      $elements = $command.CommandElements
      for ($index = 1; $index -lt $elements.Count; $index++) {
        $element = $elements[$index]
        if ($element -is [CommandParameterAst]) {
          continue
        }
        if ($elements[$index - 1] -is [CommandParameterAst]) {
          $precedingParameter = $elements[$index - 1]
          # A script block following a parameter reads from that parameter's ScriptBlock value, so it stays quiet.
          if ($element -is [ScriptBlockExpressionAst]) {
            continue
          }
          # A comparison operator such as -EQ takes a value operand, so the following argument is not positional.
          if (Test-ComparisonOperator -ParameterName $precedingParameter.ParameterName) {
            continue
          }
          # A genuine switch such as -Recurse consumes no argument, so the following argument is positional.
          if (Test-SwitchParameter -CommandName $commandName -ParameterName $precedingParameter.ParameterName) {
            # The argument binds positionally; fall through to report it.
          } else {
            # The argument is the value of the parameter that precedes it.
            continue
          }
        }
        if ($element -is [ScriptBlockExpressionAst]) {
          continue
        }
        if ($element -is [VariableExpressionAst] -and $element.Splatted) {
          continue
        }
        $record = @{
          Message  = ($messageTemplate -f $element.Extent.Text)
          Extent   = $element.Extent
          RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty
          Severity = 'Warning'
        }
        [DiagnosticRecord]$record
      }
    }
  }
}
function Test-ExemptCommand {
  <#
  .SYNOPSIS
    Tests whether a command takes its arguments positionally by design.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $CommandName
  )
  $name = $CommandName
  $separator = $name.LastIndexOf('\')
  if ($separator -ge 0) {
    # Drop the module qualification of a command such as Pester\It.
    $name = $name.Substring($separator + 1)
  }
  if ($name.StartsWith('Should-', [StringComparison]::OrdinalIgnoreCase)) {
    return $true
  }
  foreach ($exempt in $script:ExemptCommand) {
    if ($name.Equals($exempt, [StringComparison]::OrdinalIgnoreCase)) {
      return $true
    }
  }
  return $false
}
function Test-ComparisonOperator {
  <#PSScriptAnalyzer
  .SYNOPSIS
    Tests whether a command parameter is a comparison operator that takes a value operand.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $ParameterName
  )
  # Where-Object comparison operators consume the following argument as their value operand, so that argument is not positional.
  $comparisonOperators = @(
    'eq', 'ne', 'gt', 'lt', 'ge', 'le', 'like', 'notlike', 'match', 'notmatch', 'contains', 'notcontains', 'in', 'notin', 'is', 'isnot'
  )
  foreach ($op in $comparisonOperators) {
    if ($ParameterName.Equals($op, [StringComparison]::OrdinalIgnoreCase) -or
      $ParameterName.Equals(("C$op"), [StringComparison]::OrdinalIgnoreCase)) {
      return $true
    }
  }
  return $false
}

function Test-SwitchParameter {
  <#PSScriptAnalyzer
  .SYNOPSIS
    Tests whether a command parameter is a switch that consumes no argument.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $CommandName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $ParameterName
  )
  $key = "$CommandName\$ParameterName"
  if ($script:SwitchParameter.ContainsKey($key)) {
    return $script:SwitchParameter[$key]
  }
  $isSwitch = $false
  foreach ($command in @(Get-Command -Name $CommandName -ErrorAction Ignore)) {
    if ($command.CommandType -eq 'Cmdlet' -or $command.CommandType -eq 'Function' -or $command.CommandType -eq 'Alias') {
      if ($command.Parameters.ContainsKey($ParameterName)) {
        $isSwitch = $command.Parameters[$ParameterName].ParameterType -eq [System.Management.Automation.SwitchParameter]
      }
      break
    }
  }
  $script:SwitchParameter[$key] = $isSwitch
  return $isSwitch
}

function Test-NativeCommand {
  <#
  .SYNOPSIS
    Tests whether a command name refers to a native or external command.

  .DESCRIPTION
    A native application or an external script invoked through its Extension
    path has no PowerShell parameters, so every argument of the call belongs to
    the program instead of to a parameter. An ExternalScript invoked by its
    command name is still a parameterized PowerShell script whose parameters
    bind invocation arguments by position.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $CommandName
  )
  if ($script:IsNativeCommand.ContainsKey($CommandName)) {
    return $script:IsNativeCommand[$CommandName]
  }
  if ($CommandName -match '\.[A-Za-z0-9]+$') {
    # A native executable name such as notepad.exe or cmd.exe is never a PowerShell command
    # with parameters, but a .ps1 script invoked by path still declares parameters that bind
    # arguments by position, so only native executable extensions count as native here.
    if ($CommandName -match '\.(bat|cmd|com|exe)$') {
      $script:IsNativeCommand[$CommandName] = $true
      return $true
    }
    $script:IsNativeCommand[$CommandName] = $false
    return $false
  }
  $isNative = $false
  foreach ($command in @(Get-Command -Name $CommandName -ErrorAction Ignore)) {
    # A native application or an external script invoked through its command name has no PowerShell
    # parameters, so every argument of the call belongs to the program instead of to a parameter.
    if ($command.CommandType -eq 'Application' -or $command.CommandType -eq 'ExternalScript') {
      $isNative = $true
      break
    }
  }
  $script:IsNativeCommand[$CommandName] = $isNative
  return $isNative
}
