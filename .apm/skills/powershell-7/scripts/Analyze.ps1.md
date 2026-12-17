---
document type: cmdlet
external help file: Analyze.ps1-Help.xml
HelpUri: ''
Locale: ja-JP
Module Name: ''
ms.date: 01/01/2027
PlatyPS schema version: 2024-05-01
title: Analyze.ps1
---

# Analyze.ps1

## SYNOPSIS

Runs PSScriptAnalyzer on the specified path.

## SYNTAX

### IncludeSuppressed (Default)

```
Analyze.ps1 [-Path] <string> [-IncludeSuppressed] [-Recurse] [-Fix] [-Settings <string>]
 [-OutputPath <string>]
```

### SuppressedOnly

```
Analyze.ps1 [-Path] <string> [-Recurse] [-SuppressedOnly] [-Fix] [-Settings <string>]
 [-OutputPath <string>]
```

## ALIASES

This cmdlet has the following aliases,
{{Insert list of aliases}}

## DESCRIPTION

Installs and imports PSScriptAnalyzer if needed, analyzes the given path using the specified settings file, and outputs results as objects and writes JSON to the specified output path.

## EXAMPLES

### Example 1

{{ Add example description here }}

## PARAMETERS

### -Fix

{{ Fill Fix Description }}

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: (All)
    Position: Named
    IsRequired: false
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -IncludeSuppressed

{{ Fill IncludeSuppressed Description }}

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: IncludeSuppressed
    Position: Named
    IsRequired: false
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -OutputPath

Path to the JSON file to write the analysis results.
Defaults to violations.json.

```yaml
Type: System.String
DefaultValue: violations.json
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: (All)
    Position: Named
    IsRequired: false
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Path

Path to analyze.
Wildcard characters are treated as literals and are not expanded.

```yaml
Type: System.String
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

### -Recurse

Analyzes all files under the specified path recursively.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: (All)
    Position: Named
    IsRequired: false
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Settings

Path to the PSScriptAnalyzer settings file.
Defaults to PSScriptAnalyzerSettings.psd1.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: (All)
    Position: Named
    IsRequired: false
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SuppressedOnly

{{ Fill SuppressedOnly Description }}

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
  - Name: SuppressedOnly
    Position: Named
    IsRequired: false
    ValueFromPipeline: false
    ValueFromPipelineByPropertyName: false
    ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

## INPUTS

## OUTPUTS

### Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord

{{ Fill in the Description }}

### Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.SuppressedRecord

{{ Fill in the Description }}

## NOTES

{{ Fill in the Notes }}

## RELATED LINKS

- [PSScriptAnalyzer module](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/overview?view=ps-modules)
- [Invoke-ScriptAnalyzer](https://learn.microsoft.com/en-us/powershell/module/psscriptanalyzer/invoke-scriptanalyzer?view=ps-modules)
