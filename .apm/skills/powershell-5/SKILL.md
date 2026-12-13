---
name: powershell-5
description: Guidelines for PowerShell 5.1 coding, cmdlet, comment-based help, and Pester v6 testing.
argument-hint: Describe the PowerShell 5.1 script or function and its expected behavior
---

# PowerShell 5.1 Coding Guidelines

Guidelines for writing and editing PowerShell 5.1 scripts and modules in this repository.

- [Documentation](https://learn.microsoft.com/en-us/powershell/)
- [PowerShell Module Browser](https://learn.microsoft.com/en-us/powershell/module/)
- [PowerShell Gallery](https://www.powershellgallery.com/)

## When to use this skill

- Writing or editing any `*.ps1` or `*.psm1` file
- Creating a new function or cmdlet
- Adding or updating comment-based help
- Handling errors, null checks, string formatting, or path operations
- Constructing .NET objects
- Escaping wildcards before path cmdlets

## Critical Rules

- Use `[CmdletBinding()]` for every function.
- Use `Set-StrictMode -Version Latest` in every script.
- For cmdlets, comment-based help, and Pester v6 tests, follow the corresponding sections below.

## Best Practices

### Error Handling

- Do not use `Write-Error` for error handling. It writes to the error stream but does not stop execution.
- Use `$PSCmdlet.ThrowTerminatingError()` for error handling.

### Null Handling and Type Conversion Caveats

- Use `$null -eq $value` or `$null -ne $value` for null comparisons to avoid potential parsing issues.
- For null checks, use `[string]::IsNullOrEmpty($value)` for strings.

#### References

- [Everything you wanted to know about $null](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-null?view=powershell-5.1)

### Constructor

For .NET object construction, prefer using the `new` method of the class over `New-Object` cmdlet.

- Example:
  - OK: `[System.IO.FileInfo]::new('C:\folder\file.txt')`
  - NG: `New-Object -TypeName System.IO.FileInfo -ArgumentList 'C:\folder\file.txt'`

#### References

- [about_Object_Creation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_object_creation?view=powershell-5.1)

### String Formatting

For simple string formatting, prefer string interpolation (expansion) syntax.
Do not use `+` for string concatenation.

- Example:
  - OK: `"value: $value"`
  - OK: `"value: {0:0.0}" -f $value`
  - NG: `"value: {0}" -f $value`
  - NG: `"value: " + $value`

### Path Resolution

- For paths that may not exist at runtime, prefer `System.IO.Path` methods.
- `Convert-Path` and `Resolve-Path` throw exceptions when the target path does not exist.
- Use these cmdlets only when the path is guaranteed to exist.

#### Examples

- OK: `if (Test-Path -LiteralPath $existingPath) { Convert-Path -Path $existingPath }`
- OK: `$item = Get-Item -LiteralPath $existingPath; Resolve-Path -LiteralPath $item.FullName`
- OK: `[Path]::GetFullPath($mayNotExistPath)`
- NG: `Convert-Path -Path $mayNotExistPath`
- NG: `Resolve-Path -Path $mayNotExistPath`

#### References

- [Convert-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/convert-path?view=powershell-5.1)
- [Resolve-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/resolve-path?view=powershell-5.1)

### Path Joining

- When joining paths, prefer passing the path through the pipeline into `Join-Path -ChildPath`.
- This style is especially useful when concatenating multiple segments or chaining path construction.

#### Examples

- OK: `$PSScriptRoot | Join-Path -ChildPath 'src' | Join-Path -ChildPath 'module.psm1'`
- NG: `Join-Path $PSScriptRoot 'src\module.psm1'`
- NG: `Join-Path -Path $PSScriptRoot -ChildPath 'src\module.psm1'`

#### References

- [Join-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/join-path?view=powershell-5.1)

### Wildcard Handling

- `Split-Path` accepts wildcard patterns through `-Path`, and passing an uncertain input via the pipeline can cause unexpected behavior.
- Escape path values with `[WildcardPattern]::Escape(String)` before calling `Split-Path`.

#### Examples

- OK: `[WildcardPattern]::Escape($path) | Split-Path -Extension`
- NG: `Split-Path -Path $path -Extension`

#### References

- [Split-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/split-path?view=powershell-5.1)
- [WildcardPattern.Escape(String) Method](https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.wildcardpattern.escape?view=powershellsdk-1.1.0)

### File Content Output

- Use `Out-File` instead of `Set-Content` or `Add-Content`.
  - It can both create new files and append (with `-Append`).
  - It supports `-NoClobber` to prevent overwriting existing files.
  - It does not take a read lock on the target file, avoiding sharing violations.
- The default value for the `-Encoding` parameter is `unicode` (UTF-16 LE).
  - Always specify `-Encoding utf8`.

#### References

- [Out-File](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/out-file?view=powershell-5.1)
- [about_Character_Encoding](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding?view=powershell-5.1)

### Command Pipeline

- `Select-Object` with `-First` or `-Index` stops the upstream command as soon as the requested number of objects is produced.
  - When the upstream command is a native executable, it is terminated early, so `$LASTEXITCODE` may not reflect the command's actual exit code.
  - Add `-Wait` to turn off this optimization and let the upstream command run to completion.
- `-Wait` is only needed when the upstream command writes objects one at a time.
  - Commands that buffer all output before writing, such as `Sort-Object`, are unaffected.
- `-Wait` is available only in the parameter sets that include `-First` or `-Index`.
  - It cannot be combined with `-SkipLast`.

#### Examples

- OK: `git.exe log --oneline | Select-Object -First 1 -Wait`
- NG: `git.exe log --oneline | Select-Object -First 1`

#### References

- [Select-Object](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/select-object?view=powershell-5.1#-wait)
- [about_Automatic_Variables](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables?view=powershell-5.1#lastexitcode)

## Cmdlet Guidelines

Follow the [cmdlet guidelines](./references/powershell-cmdlet.md) when creating or updating cmdlets.

## Comment-Based Help

Follow the [comment-based help guidelines](./references/comment-based-help.md) when creating or updating function help.

## Pester v6 Tests

Follow the [Pester v6 test guidelines](./references/powershell-pester.md) when creating or updating tests.

## C\#

Follow the [C# guidelines](./references/csharp.md) when creating or updating C# code.

## Scripts

- [analyze.cmd](./scripts/analyze.cmd) runs PSScriptAnalyzer.
- [parse.cmd](./scripts/parse.cmd) parses PowerShell files.
- [pester.cmd](./scripts/pester.cmd) runs the repository test wrapper.

## References

- [Recommended `powershell.exe` Invocation Options](./references/cmd.md)
