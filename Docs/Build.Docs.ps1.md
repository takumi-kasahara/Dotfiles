---
document type: cmdlet
external help file: Build.Docs.ps1-Help.xml
HelpUri: ''
Locale: ja-JP
Module Name: ''
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Build.Docs.ps1
---

# Build.Docs.ps1

## SYNOPSIS

Generates Markdown command documentation for the repository PowerShell scripts.

## SYNTAX

### __AllParameterSets

```
Build.Docs.ps1 [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Generates or refreshes Markdown help files using PlatyPS for all `*.ps1` scripts found in the repository root and in selected skill script folders, and for the PSScriptAnalyzer rule modules in the skill rules folders, where one Markdown file is created per exported rule.

## EXAMPLES

### Example 1

{{ Add example description here }}

## PARAMETERS

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES

Requires the PlatyPS command to be available.
Requires PSScriptAnalyzer for the rule modules, because their `[OutputType]` declares PSScriptAnalyzer types.

## RELATED LINKS

{{ Fill in the related links here }}
