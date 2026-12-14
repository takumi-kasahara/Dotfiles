---
document type: cmdlet
external help file: Rules-Help.xml
HelpUri: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/out-file?view=powershell-5.1
Locale: ja-JP
Module Name: Rules
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Measure-PreferOutFile
---

# Measure-PreferOutFile

## SYNOPSIS

Prefer `Out-File` over `Add-Content` and `Set-Content`.

## SYNTAX

### __AllParameterSets

```
Measure-PreferOutFile [-ScriptBlockAst] <ScriptBlockAst> [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Reports `Add-Content` and `Set-Content` commands, including module-qualified names such as `Microsoft.PowerShell.Management\Set-Content`.
Use `Out-File` instead: it creates a new file, appends to an existing one with `-Append` (the `Add-Content` equivalent), and supports `-NoClobber` to prevent overwriting an existing file.
It also does not take a read lock on the target file, avoiding sharing violations.
For example, replace `Add-Content -Path $path -Value $value` with `$value | Out-File -FilePath $path -Append`.

A call that names `-Stream` is not reported, because `Out-File` cannot write to an alternate data stream.
The rule reports the command name alone, so it also reports a splatted `Add-Content`/`Set-Content` call whose arguments cannot be inspected.
It also reports `Out-File` commands that do not name `-Encoding`, including an unambiguous abbreviation such as `-Enc`.
Windows PowerShell 5.1 defaults `-Encoding` to `unicode` (UTF-16 LE), so specify `-Encoding utf8` explicitly.
A splatted `Out-File` call is not reported for `-Encoding`, because the splatted arguments cannot be inspected.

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

- [Out-File](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/out-file?view=powershell-5.1)
- [Add-Content](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/add-content?view=powershell-5.1)
- [Set-Content](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/set-content?view=powershell-5.1)
