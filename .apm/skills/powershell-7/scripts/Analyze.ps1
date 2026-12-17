#Requires -Modules PSScriptAnalyzer
#Requires -PSEdition Core
using module PSScriptAnalyzer
<#
.SYNOPSIS
  Runs PSScriptAnalyzer on the specified path.

.DESCRIPTION
  Installs and imports PSScriptAnalyzer if needed, analyzes the given path using the specified settings file, and outputs results as objects and writes JSON to the specified output path.

.PARAMETER Path
  Path to analyze. Wildcard characters are treated as literals and are not expanded.

.PARAMETER Settings
  Path to the PSScriptAnalyzer settings file. Defaults to PSScriptAnalyzerSettings.psd1.

.PARAMETER IncludeSuppressed
  Includes suppressed violations in the output.

.PARAMETER Recurse
  Analyzes all files under the specified path recursively.

.PARAMETER SuppressedOnly
  Only returns suppressed violations.

.PARAMETER Fix
  Automatically fixes violations when possible.

.PARAMETER OutputPath
  Path to the JSON file to write the analysis results. Defaults to violations.json.

.LINK
  https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/overview?view=ps-modules

.LINK
  https://learn.microsoft.com/en-us/powershell/module/psscriptanalyzer/invoke-scriptanalyzer?view=ps-modules
#>
[CmdletBinding(DefaultParameterSetName = 'IncludeSuppressed')]
[OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord], ParameterSetName = 'IncludeSuppressed')]
[OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.SuppressedRecord], ParameterSetName = 'SuppressedOnly')]
param(
  [Parameter(Mandatory, Position = 0)]
  [ValidateScript({ Test-Path -LiteralPath $_ })]
  [string]
  $Path,
  [Parameter(ParameterSetName = 'IncludeSuppressed')]
  [switch]
  $IncludeSuppressed,
  [switch]
  $Recurse,
  [Parameter(ParameterSetName = 'SuppressedOnly')]
  [switch]
  $SuppressedOnly,
  [switch]
  $Fix,
  [string]
  $Settings = 'PSScriptAnalyzerSettings.psd1',
  [string]
  $OutputPath = 'violations.json'
)
Set-StrictMode -Version Latest

$Settings = if ([string]::IsNullOrEmpty($Settings)) {
  $null
} else {
  $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Settings)
}
if (-not (Test-Path -LiteralPath $Settings)) {
  $Settings = $null
}
$invokeScriptAnalyzerParameters = @{
  Path           = [WildcardPattern]::Escape($Path)
  Recurse        = $Recurse
  Fix            = $Fix
  EnableExit     = $true
  ReportSummary  = $true
}
if (-not [string]::IsNullOrEmpty($Settings)) {
  $invokeScriptAnalyzerParameters.Settings = $Settings
}
$rulesPath = $PSScriptRoot | Join-Path -ChildPath 'Rules.psd1'
if (Test-Path -LiteralPath $rulesPath) {
  $invokeScriptAnalyzerParameters.CustomRulePath = $rulesPath
  $invokeScriptAnalyzerParameters.IncludeDefaultRules = $true
}
if ($PSCmdlet.ParameterSetName -eq 'IncludeSuppressed') {
  $invokeScriptAnalyzerParameters.IncludeSuppressed = $IncludeSuppressed
}
if ($PSCmdlet.ParameterSetName -eq 'SuppressedOnly') {
  $invokeScriptAnalyzerParameters.SuppressedOnly = $SuppressedOnly
}
$results = Invoke-ScriptAnalyzer @invokeScriptAnalyzerParameters
$OutputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
if ($results) {
  $results |
  ConvertTo-Json -Depth 100 |
  Out-File -LiteralPath $OutputPath -Encoding utf8
  $results
} else {
  ConvertTo-Json -InputObject @() -Compress |
  Out-File -LiteralPath $OutputPath -Encoding utf8
}
