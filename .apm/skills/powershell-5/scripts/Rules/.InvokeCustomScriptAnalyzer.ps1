using namespace System.Diagnostics.CodeAnalysis
using namespace System.Threading

function Invoke-CustomScriptAnalyzer {
  <#
  .SYNOPSIS
    Invokes PSScriptAnalyzer with a custom rule path while holding a process-wide lock.

  .DESCRIPTION
    The rule tests invoke this helper instead of `Invoke-ScriptAnalyzer`.
    PSScriptAnalyzer keeps a single analyzer instance shared across runspaces in the process, so parallel Pester runspaces that analyze at the same time load each other's custom rules and fail intermittently.
    A named mutex serializes the calls within the session.

  .EXAMPLE
    ```powershell
    . ($PSScriptRoot | Join-Path -ChildPath '.InvokeCustomScriptAnalyzer.ps1')
    Invoke-CustomScriptAnalyzer -ScriptDefinition '"value: " + $value' -CustomRulePath $rulePath
    ```

  .INPUTS
    None

  .OUTPUTS
    Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

  .LINK
    https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/create-custom-rule?view=ps-modules
  #>
  [CmdletBinding()]
  [SuppressMessage('PSUseOutputTypeCorrectly', '', Justification = 'Invoke-ScriptAnalyzer emits the results as a single pipeline array.')]
  [OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]
  param (
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]
    $ScriptDefinition,
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -LiteralPath $_ })]
    [string]
    $CustomRulePath
  )
  $mutex = [Mutex]::new($false, 'Local\PSScriptAnalyzer.AnalyzerLock')
  try {
    try {
      if (-not $mutex.WaitOne([TimeSpan]::FromSeconds(120))) {
        throw 'Timed out waiting for the PSScriptAnalyzer lock.'
      }
    } catch [AbandonedMutexException] {
      # The previous owner exited without releasing the mutex, but this process now holds it.
      Write-Verbose -Message 'Acquired an abandoned PSScriptAnalyzer lock.'
    }
    return @(Invoke-ScriptAnalyzer -ScriptDefinition $ScriptDefinition -CustomRulePath $CustomRulePath)
  } finally {
    $mutex.ReleaseMutex()
    $mutex.Dispose()
  }
}
