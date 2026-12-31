<#
.SYNOPSIS
  Generates Markdown command documentation for the repository PowerShell scripts.

.DESCRIPTION
  Generates or refreshes Markdown help files using PlatyPS for all `*.ps1` scripts found in the repository root and in selected skill script folders, and for the PSScriptAnalyzer rule modules in the skill rules folders, where one Markdown file is created per exported rule.

.NOTES
  Requires the PlatyPS command to be available.
  Requires PSScriptAnalyzer for the rule modules, because their `[OutputType]` declares PSScriptAnalyzer types.
#>

#Requires -Modules Microsoft.PowerShell.PlatyPS
#Requires -Modules PSScriptAnalyzer

[CmdletBinding()]
param ()
# Set-StrictMode -Version Latest
Set-Location -LiteralPath $PSScriptRoot

$docs = '.\Docs'
Get-ChildItem -Filter '*.ps1' |
ForEach-Object { Get-Command -Name $_ } |
ForEach-Object { New-MarkdownCommandHelp -CommandInfo $_ -OutputFolder $docs -Force }
npx.cmd prettier --write "$docs\**\*.md"
npx.cmd markdownlint-cli2 --fix "$docs\**\*.md"

@(
  '.\.apm\skills\autohotkey\scripts'
  '.\.apm\skills\powershell-5\scripts'
  '.\.apm\skills\powershell-7\scripts'

) |
ForEach-Object {
  $root = $_
  Get-ChildItem -Path ([WildcardPattern]::Escape($_) | Join-Path -ChildPath '*.ps1') -File |
  ForEach-Object { Get-Command -Name $_ } |
  ForEach-Object { New-MarkdownCommandHelp -CommandInfo $_ -OutputFolder $root -Force }
  npx.cmd prettier --write "$root\*.md"
  npx.cmd markdownlint-cli2 --fix "$root\*.md"
}

@(
  Get-Item -LiteralPath '.\.apm\skills\powershell-5\scripts\Rules.psd1'
  Get-Item -LiteralPath '.\.apm\skills\powershell-7\scripts\Rules.psd1'
) |
ForEach-Object {
  $root = [WildcardPattern]::Escape($_) | Split-Path -Parent
  Import-Module -Name $_.FullName -Force
  New-MarkdownCommandHelp -ModuleInfo (Get-Module -Name $_.BaseName) -OutputFolder $root -Force
  npx.cmd prettier --write "$root\**\*.md"
  npx.cmd markdownlint-cli2 --fix "$root\**\*.md"
}
