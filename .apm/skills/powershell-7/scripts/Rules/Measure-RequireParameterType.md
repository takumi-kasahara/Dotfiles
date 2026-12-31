---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parameters?view=powershell-7.6
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-RequireParameterType
---

# Measure-RequireParameterType

## SYNOPSIS

Specify a type for every function parameter.

## SYNTAX

### __AllParameterSets

```
Measure-RequireParameterType [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports each function parameter that does not declare a type, such as `param($Path)` or `param([Parameter(Mandatory)]$Path)`.
Specify the type explicitly, as in `param([string]$Path)`, so the intended type is visible at the declaration.
An attribute such as `[Parameter(Mandatory)]`, or a default value, does not count as a type.

A `filter` is a function definition as well, so the rule reports its parameters too.
It intentionally ignores a workflow and a class method.
It also ignores script and script block parameter blocks, which are not function definitions.
It does not offer a correction, because the intended type cannot be inferred from the declaration.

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

- [about_Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parameters?view=powershell-7.6)
