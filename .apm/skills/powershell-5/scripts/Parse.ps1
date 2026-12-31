<#
.SYNOPSIS
  Parses PowerShell files and reports syntax errors.

.DESCRIPTION
  Uses `System.Management.Automation.Language.Parser` to parse the specified file and outputs any parse errors as JSON.

.PARAMETER Path
  Path to the file or directory to parse.

.PARAMETER Include
  Specifies glob patterns to include. Only items matching at least one pattern are considered.

.PARAMETER Exclude
  Specifies glob patterns to exclude. Items matching any pattern are excluded.

.PARAMETER Recurse
  Searches the specified path recursively.

.PARAMETER OutputPath
  Path to the JSON file to write the parse errors. Defaults to errors.json in the current directory.

.LINK
  https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.language.parser.parsefile?view=powershellsdk-1.1.0
#>

#Requires -PSEdition Desktop
using namespace System.Management.Automation.Language

[CmdletBinding()]
[OutputType([System.Management.Automation.Language.ParseError[]])]
param (
  [Parameter(Mandatory, Position = 0)]
  [ValidateScript({ Test-Path -LiteralPath $_ })]
  [string]
  $Path,
  [string[]]
  $Include,
  [string[]]
  $Exclude,
  [switch]
  $Recurse,
  [string]
  $OutputPath = 'errors.json'
)
Set-StrictMode -Version Latest

$items = Get-Item -LiteralPath $Path -Force |
ForEach-Object {
  if ($_.PSIsContainer) {
    $arguments = @{
      LiteralPath = $_.FullName
      Recurse     = $Recurse.IsPresent
    }
    if ($Include) {
      $arguments['Include'] = $Include
    }
    if ($Exclude) {
      $arguments['Exclude'] = $Exclude
    }
    Get-ChildItem @arguments |
    Where-Object -Property Extension -In '.ps1', '.psm1', '.psd1'
  } elseif ($_.Extension -in '.ps1', '.psm1', '.psd1') {
    $_
  }
}
$results = $items |
ForEach-Object {
  $errors = $null
  [Parser]::ParseFile($_.FullName, [ref]$null, [ref]$errors) | Out-Null
  if ($errors -and $errors.Count -gt 0) {
    return $errors
  }
}
$OutputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
if ($results) {
  "$($results.Length) parse errors found." | Out-Host
  $results |
  ConvertTo-Json -Depth 100 |
  Out-File -LiteralPath $OutputPath -Encoding utf8
  $results
  exit 1
} else {
  ConvertTo-Json -InputObject @() -Compress |
  Out-File -LiteralPath $OutputPath -Encoding utf8
  '0 parse errors found.' | Out-Host
  exit 0
}
