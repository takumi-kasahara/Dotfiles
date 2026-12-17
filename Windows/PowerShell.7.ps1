# https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_profiles?view=powershell-7.6
Set-PSReadLineOption -HistoryNoDuplicates -HistorySearchCursorMovesToEnd -ShowToolTips -TerminateOrphanedConsoleApps
Register-EngineEvent -SourceIdentifier PowerShell.Exiting -SupportEvent -Action {
  Clear-History
  Clear-Content -LiteralPath (Get-PSReadLineOption).HistorySavePath
} | Out-Null
if ($null -ne $env:ChocolateyInstall) {
  $chocolateyProfile = "$env:ChocolateyInstall\helpers\chocolateyProfile.psm1"
  if (Test-Path -LiteralPath $chocolateyProfile) {
    Import-Module -Name $chocolateyProfile
  }
}
if ((Get-Command -Name gh.exe -ErrorAction SilentlyContinue)) {
  $ghCompletion = $env:USERPROFILE | Join-Path -ChildPath 'completion.ps1'
  if (Test-Path -LiteralPath $ghCompletion) {
    . $ghCompletion
  }
}
function prompt {
  [CmdletBinding()]
  [OutputType([string])]
  param()
  <#
  .Link
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_prompts?view=powershell-7.6
  .ExternalHelp System.Management.Automation.dll-help.xml
  #>
  return "`e[1;32m$env:USERNAME@$env:COMPUTERNAME`e[00m `e[1;35m$env:OS`e[00m `e[1;33m$($PWD -replace [regex]::Escape($env:USERPROFILE), '~')`e[00m`n$('>' * ($nestedPromptLevel + 1)) "
}
# https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_aliases?view=powershell-7.6
Set-Alias -Name code -Value code-insiders.cmd
Set-Alias -Name g -Value git.exe
