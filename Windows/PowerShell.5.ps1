# https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_profiles?view=powershell-5.1
Set-PSReadLineOption -HistoryNoDuplicates -HistorySearchCursorMovesToEnd -ShowToolTips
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
    https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_prompts?view=powershell-5.1
  .ExternalHelp System.Management.Automation.dll-help.xml
  #>
  return "$env:USERNAME@$env:COMPUTERNAME $env:OS $($PWD -replace [regex]::Escape($env:USERPROFILE), '~')`n$('>' * ($nestedPromptLevel + 1)) "
}
# https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_aliases?view=powershell-5.1
Set-Alias -Name code -Value code-insiders.cmd
Set-Alias -Name g -Value git.exe
