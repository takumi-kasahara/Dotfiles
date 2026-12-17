---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcards?view=powershell-7.6
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-AvoidUnescapedWildcardPipelineInput
---

# Measure-AvoidUnescapedWildcardPipelineInput

## SYNOPSIS

Escape pipeline input that binds to a parameter which accepts wildcards.

## SYNTAX

### __AllParameterSets

```
Measure-AvoidUnescapedWildcardPipelineInput [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports commands that receive pipeline input into a wildcard-accepting parameter, such as `Split-Path -Path` or `Get-Command -Name`, when the value is not escaped.
A `*`, `?` or `[` in the value is then read as a wildcard pattern, so `$path | Split-Path -Extension` can split a different path than the caller meant.

Escape the value with `[WildcardPattern]::Escape()` before piping it: `[WildcardPattern]::Escape($path) | Split-Path -Extension`.
Parameter metadata does not say whether a parameter reads its value as a wildcard pattern, so the rule keeps the cmdlets and parameters that PowerShell documents as wildcards and ignores commands that join their paths literally, such as `Join-Path`, and functions, whose parameter semantics the rule cannot know.
It intentionally ignores string literals, which carry no unknown wildcard characters; pipeline output from a command is usually objects rather than arbitrary strings, but commands documented to emit text (such as Get-Content) are not treated as safe: their text can contain wildcard characters that a downstream command interprets as a pattern.
It also ignores commands that bind a wildcard-accepting parameter themselves, through an argument or a splat, because pipeline input then binds elsewhere or the binding cannot be inferred from the syntax.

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

- [about_Wildcards](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcards?view=powershell-7.6)
