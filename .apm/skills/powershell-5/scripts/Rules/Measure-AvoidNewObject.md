---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_object_creation?view=powershell-5.1
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-AvoidNewObject
---

# Measure-AvoidNewObject

## SYNOPSIS

Prefer the `new()` method over `New-Object`.

## SYNTAX

### __AllParameterSets

```
Measure-AvoidNewObject [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports `New-Object` commands that use the Net parameter set, such as `New-Object -TypeName System.IO.FileInfo -ArgumentList $path`.
Prefer the type's `new()` method instead: `[System.IO.FileInfo]::new($path)`.
The ComObject parameter set (`New-Object -ComObject`) has no constructor equivalent and is not reported.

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

- [about_Object_Creation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_object_creation?view=powershell-5.1)
- [New-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/new-object?view=powershell-5.1)
