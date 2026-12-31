---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.pathintrinsics.getunresolvedproviderpathfrompspath?view=powershellsdk-7.6.0
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-PreferGetUnresolvedProviderPathFromPSPath
---

# Measure-PreferGetUnresolvedProviderPathFromPSPath

## SYNOPSIS

Prefer `GetUnresolvedProviderPathFromPSPath` over `Convert-Path`, `Resolve-Path`, and the one-argument `[System.IO.Path]::GetFullPath` overload.

## SYNTAX

### __AllParameterSets

```
Measure-PreferGetUnresolvedProviderPathFromPSPath [-ScriptBlockAst] <ScriptBlockAst>
 [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports every `Convert-Path` command, `Resolve-Path` commands that do not effectively specify `-Relative` and whose result has a property accessed, and the one-argument `[System.IO.Path]::GetFullPath` invocation.
Use `$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)` instead: it resolves a path against the current PowerShell location and does not throw when the target does not exist, unlike `Convert-Path` and `Resolve-Path` without `-Relative`.
The one-argument `[System.IO.Path]::GetFullPath` overload resolves a relative path against the process current directory rather than the PowerShell location, so it returns a different path after `Set-Location`.
The two-argument overload, `[System.IO.Path]::GetFullPath($path, $basePath)`, resolves against an explicit base path and is not reported.
For example, replace `Convert-Path -Path $path` and `[System.IO.Path]::GetFullPath($path)` with `$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)`.

`Resolve-Path` returns `System.Management.Automation.PathInfo` objects, so a command whose result is assigned to a variable, sent through a pipeline, or output directly is not reported; the `PathInfo` objects themselves may be what the caller needs.
Only direct property or method access on the result, such as `(Resolve-Path $path).Path`, is reported, because `GetUnresolvedProviderPathFromPSPath` returns that path string directly.
Access through a variable assigned from `Resolve-Path` is not tracked.

A `Resolve-Path` command that specifies `-Relative` is not reported, including an unambiguous abbreviation such as `-Rel` and the colon form `-Relative:$true`.

A splatted `Resolve-Path` call is not reported, because the splatted arguments cannot be inspected.
A `Convert-Path` call is not reported when its path argument is a string literal containing wildcard characters (`*`, `?`, `[`) bound to `-Path` or the positional `Path` parameter.
`Convert-Path` expands such a pattern into matching paths, while `GetUnresolvedProviderPathFromPSPath` leaves the wildcard characters unresolved, so the replacement would collapse a collection of paths into one literal pattern.
A `-LiteralPath` argument is still reported because the characters are taken literally; variable and splatted path arguments cannot be inspected and are reported by command name alone.
A splatted `Convert-Path` call is reported by command name alone.
The rule reports `[System.IO.Path]::GetFullPath` in the `[IO.Path]` and `[Path]` forms as well, and ignores instance calls and other `System.IO.Path` methods such as `GetDirectoryName`.

## EXAMPLES

### EXAMPLE 1

```powershell
Invoke-ScriptAnalyzer -Path .\scripts -CustomRulePath .\scripts\Rules.psm1
```

## PARAMETERS

### -ScriptBlockAst

{{ Fill ScriptBlockAst Description }}

```yaml
Type: System.Management.Automation.Language.ScriptBlockAst
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: (All)
    Position: 0
    IsRequired: true
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

### System.Management.Automation.Language.ScriptBlockAst

{{ Fill in the Description }}

## OUTPUTS

### Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]

{{ Fill in the Description }}

## NOTES

## RELATED LINKS

- [PathIntrinsics.GetUnresolvedProviderPathFromPSPath Method](https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.pathintrinsics.getunresolvedproviderpathfrompspath?view=powershellsdk-7.6.0)
- [Convert-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/convert-path?view=powershell-7.6)
- [Resolve-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/resolve-path?view=powershell-7.6)
