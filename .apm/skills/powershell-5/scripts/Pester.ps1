<#
.SYNOPSIS
  Runs Pester tests for a specified script or module.

.DESCRIPTION
  The script validates the provided path, locates the corresponding module and test files, configures Pester settings, and invokes Pester.

.PARAMETER Path
  The path to the script, module, or test file to run tests for. This parameter is required and must be a valid path.

.PARAMETER LineNumber
  The line number in the test file to filter tests to. Only applicable when a single test file is specified. Default is 0 (no line filter).

.PARAMETER TagFilter
  One or more tags to filter tests by. Only tests with at least one matching tag are run. Default is no tag filter.

.PARAMETER ExcludeTagFilter
  One or more tags to exclude tests by. Tests with at least one matching tag are skipped. Default is no tag exclusion.

.PARAMETER PassThru
  If specified, returns the Pester run result object instead of suppressing output. Default is no pass-through.

.PARAMETER Parallel
  Run tests in parallel.

.LINK
   https://pester.dev
#>

#Requires -PSEdition Desktop
using namespace System.IO

[CmdletBinding()]
param (
  [Parameter(Mandatory, Position = 0)]
  [ValidateScript({ Test-Path -LiteralPath $_ })]
  [string]
  $Path,
  [string[]]
  $TagFilter = @(),
  [string[]]
  $ExcludeTagFilter = @(),
  [int]
  $LineNumber = 0,
  [switch]
  $PassThru,
  [switch]
  $Parallel
)
Set-StrictMode -Version Latest

$ext = [Path]::GetExtension($Path)
if (Test-Path -LiteralPath $Path -PathType Container) {
  $module = Get-ChildItem -Path "$([WildcardPattern]::Escape($Path))\*" -File -Include '*.ps1', '*.psm1' |
  Where-Object { $_.Name -notlike '*.Tests.ps1' }
  $test = Get-ChildItem -LiteralPath $Path -File -Filter '*.Tests.ps1' | Select-Object -ExpandProperty FullName
} elseif ($ext -eq '.ps1') {
  $parent = [WildcardPattern]::Escape($Path) | Split-Path -Parent
  $base = [Path]::GetFileNameWithoutExtension($Path) -replace '\.Tests$', [string]::Empty
  $module = $parent | Join-Path -ChildPath "$base.ps1"
  if (-not (Test-Path -LiteralPath $module)) {
    $module = $parent | Join-Path -ChildPath "$base.psm1"
  }
  $test = $parent | Join-Path -ChildPath "$base.Tests.ps1"
} elseif ($ext -eq '.psm1') {
  $parent = [WildcardPattern]::Escape($Path) | Split-Path -Parent
  $base = [Path]::GetFileNameWithoutExtension($Path)
  $module = $Path
  $test = $parent | Join-Path -ChildPath "$base.Tests.ps1"
} else {
  throw "Unsupported file type: $ext"
}
if (-not (Test-Path -LiteralPath $module)) {
  throw "Module not found: $module"
}
if (-not (Test-Path -LiteralPath $test)) {
  throw "Test not found: $test"
}
$testPaths = @($test | ForEach-Object { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath([string] $_) })
$modulePaths = @($module | ForEach-Object { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath([string] $_) })
$config = New-PesterConfiguration
$config.Run.Exit = $true
$config.Run.Parallel = $Parallel.IsPresent
$config.Run.Path = $testPaths
$config.Run.PassThru = $PassThru.IsPresent
if ($TagFilter.Count -gt 0) {
  $config.Filter.Tag = $TagFilter
}
if ($ExcludeTagFilter.Count -gt 0) {
  $config.Filter.ExcludeTag = $ExcludeTagFilter
}
if ($LineNumber -gt 0 -and $testPaths.Count -eq 1) {
  $config.Filter.Line = "$($testPaths[0]):$($LineNumber)"
}
$config.CodeCoverage.Path = $modulePaths
$config.TestResult.Enabled = $true
Invoke-Pester -Configuration $config
