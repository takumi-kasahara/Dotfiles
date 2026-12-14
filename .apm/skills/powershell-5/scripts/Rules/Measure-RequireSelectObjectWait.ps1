using namespace Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic
using namespace System.Management.Automation.Language

Set-StrictMode -Version Latest

# Resolving a command name searches the session, so the rule caches every name it has already resolved.
$script:IsNativeCommandCache = @{}

function Measure-RequireSelectObjectWait {
  <#
  .SYNOPSIS
    Add `-Wait` to `Select-Object` after a native command.

  .DESCRIPTION
    Reports `Select-Object` commands that specify `-First` or `-Index` without `-Wait` when the pipeline element immediately before them is a native command, such as `git.exe log --oneline | Select-Object -First 1`.
    Without `-Wait`, `Select-Object` stops the upstream native process as soon as enough objects are produced, so that process is terminated early.
    Add `-Wait` to let it run to completion: `git.exe log --oneline | Select-Object -First 1 -Wait`.

    A call that also specifies `-SkipLast` or `-SkipIndex` is not reported, because `-Wait` is not available in those parameter sets.
    The rule does not report a call whose preceding pipeline element is a PowerShell cmdlet or expression, because only a native process is terminated early when the pipeline stops.

  .EXAMPLE
    ```powershell
    Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
    ```

  .INPUTS
    System.Management.Automation.Language.ScriptBlockAst

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/select-object?view=powershell-5.1

  .LINK
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables?view=powershell-5.1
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
    $message = 'Specify `-Wait` with `Select-Object -First`/`-Index` after a native command.'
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
      return ($commandName.Split('\')[-1] -eq 'Select-Object')
    }
    foreach ($command in $ScriptBlockAst.FindAll($predicate, $true)) {
      $hasFirstOrIndex = $false
      $hasWait = $false
      $hasSkipLastOrIndex = $false
      foreach ($element in $command.CommandElements) {
        if ($element -isnot [CommandParameterAst]) {
          continue
        }
        $resolvedName = Get-SelectObjectParameter -ParameterName $element.ParameterName
        if ($resolvedName -eq 'First' -or $resolvedName -eq 'Index') {
          $hasFirstOrIndex = $true
        } elseif ($resolvedName -eq 'Wait') {
          $hasWait = Test-SelectObjectWaitEnabled -Parameter $element
        } elseif ($resolvedName -eq 'SkipLast' -or $resolvedName -eq 'SkipIndex') {
          $hasSkipLastOrIndex = $true
        }
      }
      if (-not $hasFirstOrIndex -or $hasWait -or $hasSkipLastOrIndex) {
        continue
      }
      if (-not (Test-NativePipelineInput -Command $command)) {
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
function Test-SelectObjectWaitEnabled {
  <#.SYNOPSIS
    Tests whether an explicitly specified `-Wait` parameter enables `-Wait`.

    `-Wait` is a `SwitchParameter`. When present without an argument it is
    enabled (`-Wait`), and `-Wait:$true` also enables it. `-Wait:$false`
    explicitly disables it, leaving early pipeline termination enabled so the
    upstream native command is still terminated early.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandParameterAst]
    $Parameter
  )
  # A bare `-Wait` (no argument) enables `-Wait`.
  if ($null -eq $Parameter.Argument) {
    return $true
  }
  # `-Wait:$true` enables `-Wait`; `-Wait:$false` explicitly disables it.
  $variable = $Parameter.Argument -as [System.Management.Automation.Language.VariableExpressionAst]
  if ($variable -and $variable.VariablePath.UserPath -eq 'false') {
    return $false
  }
  return $true
}
function Get-SelectObjectParameter {
  <#
  .SYNOPSIS
    Resolves a `Select-Object` parameter name or unambiguous abbreviation to the full parameter name.
  #>
  [CmdletBinding()]
  [OutputType([string])]
  param (
    [Parameter(Mandatory)]
    [AllowEmptyString()]
    [string]
    $ParameterName
  )
  $names = @('First', 'Index', 'Last', 'PassThru', 'Property', 'Skip', 'SkipIndex', 'SkipLast', 'Unique', 'Wait')
  foreach ($name in $names) {
    if ($name.Equals($ParameterName, [StringComparison]::OrdinalIgnoreCase)) {
      return $name
    }
  }
  $candidates = @($names | Where-Object -FilterScript { $_.StartsWith($ParameterName, [StringComparison]::OrdinalIgnoreCase) })
  if ($candidates.Count -eq 1) {
    return $candidates[0]
  }
  return $null
}
function Test-NativePipelineInput {
  <#
  .SYNOPSIS
    Tests whether the pipeline element immediately before a command is a native command.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [CommandAst]
    $Command
  )
  $element = $Command
  $pipeline = $Command.Parent
  if ($pipeline -isnot [PipelineAst]) {
    $element = $Command.Parent
    $pipeline = $element.Parent
  }
  if ($pipeline -isnot [PipelineAst]) {
    return $false
  }
  $position = [Array]::IndexOf($pipeline.PipelineElements, $element)
  if ($position -le 0) {
    return $false
  }
  $upstream = $pipeline.PipelineElements[$position - 1]
  $upstreamCommand = $upstream
  if ($upstream -is [CommandExpressionAst]) {
    $upstreamCommand = $upstream.Expression
  }
  if ($upstreamCommand -isnot [CommandAst]) {
    return $false
  }
  $upstreamName = $upstreamCommand.GetCommandName()
  if ([string]::IsNullOrEmpty($upstreamName)) {
    return $false
  }
  return (Test-IsNativeCommand -CommandName $upstreamName)
}
function Test-IsNativeCommand {
  <#
  .SYNOPSIS
    Tests whether a command name refers to a native or external command.

  .DESCRIPTION
    A native or external command has no PowerShell parameters, so the pipeline termination that `Select-Object` performs when it stops early is what ends the process.
  #>
  [CmdletBinding()]
  [OutputType([bool])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $CommandName
  )
  if ($script:IsNativeCommandCache.ContainsKey($CommandName)) {
    return $script:IsNativeCommandCache[$CommandName]
  }
  if ($CommandName -match '\.[A-Za-z0-9]+$') {
    # A name with a file extension, such as git.exe or .\build.ps1, is never a PowerShell command that receives pipeline objects normally.
    $script:IsNativeCommandCache[$CommandName] = $true
    return $true
  }
  $isNative = $false
  foreach ($resolvedCommand in @(Get-Command -Name $CommandName -ErrorAction Ignore)) {
    if ($resolvedCommand.CommandType -eq 'Application' -or $resolvedCommand.CommandType -eq 'ExternalScript') {
      $isNative = $true
      break
    }
  }
  $script:IsNativeCommandCache[$CommandName] = $isNative
  return $isNative
}
