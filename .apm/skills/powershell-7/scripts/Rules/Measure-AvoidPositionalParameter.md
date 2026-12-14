---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters?view=powershell-7.6
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-AvoidPositionalParameter
---

# Measure-AvoidPositionalParameter

## SYNOPSIS

Specify the parameter name of every argument in a command call.

## SYNTAX

### __AllParameterSets

```
Measure-AvoidPositionalParameter [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports each argument that binds to a parameter by position instead of by name.

A positional argument hides the parameter it binds to, so a change to the parameter order silently changes the meaning of the call: `Get-ChildItem 'C:\src'` reads a path only because `-Path` sits at position 0; name it instead: `Get-ChildItem -Path 'C:\src'`.
The built-in `PSAvoidUsingPositionalParameters` rule reports a command only when it passes three or more positional arguments, so this rule covers the calls that the built-in rule leaves alone.
It intentionally ignores an argument that directly follows a parameter name, which it reads as that parameter's value, so comparison syntax such as `Where-Object -Property Name -EQ 'x'` stays quiet.
It also ignores script blocks, whose parameter is evident from the block, splatted arguments, the dot-source operator, and native commands, which have no PowerShell parameters. Pester's v5 classic `Should` and the v6 `Should-*` assertions are not exempt: their positional arguments are subject to this rule like any other command.
A .ps1 script invoked by path is treated as a parameterized command, since its parameters bind invocation arguments by position.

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

- [about_Functions_Advanced_Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters?view=powershell-7.6)
