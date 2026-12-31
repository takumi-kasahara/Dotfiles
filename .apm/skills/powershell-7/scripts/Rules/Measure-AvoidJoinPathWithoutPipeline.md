---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/join-path?view=powershell-7.6
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-AvoidJoinPathWithoutPipeline
---

# Measure-AvoidJoinPathWithoutPipeline

## SYNOPSIS

Pass the path through the pipeline into `Join-Path -ChildPath`.

## SYNTAX

### __AllParameterSets

```
Measure-AvoidJoinPathWithoutPipeline [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports `Join-Path` commands that supply the path as an argument, such as `Join-Path $PSScriptRoot 'src\module.psm1'` or `Join-Path -Path $PSScriptRoot -ChildPath 'src'`.
Pass the path through the pipeline instead: `$PSScriptRoot | Join-Path -ChildPath 'src\module.psm1'`.
The path is reported when `-Path` is named, including an unambiguous abbreviation, or when the first positional argument binds to it.
The rule intentionally ignores commands that only name `-ChildPath`, because the path then has to come from the pipeline, and splatted arguments whose binding cannot be inferred from the syntax.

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

- [Join-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/join-path?view=powershell-7.6)
