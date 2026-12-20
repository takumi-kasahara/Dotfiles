---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_quoting_rules?view=powershell-5.1
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-AvoidStringConcatenation
---

# Measure-AvoidStringConcatenation

## SYNOPSIS

Do not use `+` for string concatenation.

## SYNTAX

### __AllParameterSets

```
Measure-AvoidStringConcatenation [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports `+` operations that concatenate strings, such as `"value: " + $value`.
Prefer string interpolation (`"value: $value"`) or the format operator (`"value: {0}" -f $value`) instead.

An operand is treated as a string when it is a string literal, an expandable string, a `[string]` cast, or a `ToString()` call.
A `+` chain is reported once, at the outermost expression.

The rule intentionally ignores `+=`, because the same operator appends elements to arrays, and operands whose type cannot be inferred from the syntax, such as variables, properties, and command output.

A statically known numeric left operand is not reported: PowerShell coerces the right operand to the left operand's type, so `1 + '2'` performs numeric addition rather than string concatenation.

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

- [about_Quoting_Rules](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_quoting_rules?view=powershell-5.1)
- [about_Operators](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_operators?view=powershell-5.1)
