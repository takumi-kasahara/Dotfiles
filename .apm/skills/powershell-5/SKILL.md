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
  - The [RequireCmdletBinding](./scripts/Rules/Measure-RequireCmdletBinding.ps1) custom rule reports a function definition that does not declare the attribute.
    It also reports a `filter`, but it ignores a workflow and a class method, which cannot take the attribute.
- Use `Set-StrictMode -Version Latest` in every script.
- Specify a type for every function parameter, as in `param([string]$Path)`.
  - The [RequireParameterType](./scripts/Rules/Measure-RequireParameterType.ps1) custom rule reports each function parameter that does not declare a type, such as `param($Path)` or `param([Parameter(Mandatory)]$Path)`.
    It also reports a `filter`, but it ignores a workflow, a class method, and script or script block parameter blocks.
- For cmdlets, comment-based help, and Pester v6 tests, follow the corresponding sections below.

## Best Practices

### Error Handling

- Use `$PSCmdlet.ThrowTerminatingError()` for error handling.
- `$PSCmdlet.WriteError()` and `Write-Error` report a non-terminating error.
  - `catch` does not catch it.
  - The statements that follow still run.
- `$PSCmdlet.ThrowTerminatingError()` reports a terminating error.
  - `catch` catches it.
  - The statements that follow still run.
- `throw` raises a script-terminating error.
  - The statements that follow do not run.

#### Reference

- [about_Error_Handling](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_error_handling?view=powershell-5.1)
- [about_Throw](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_throw?view=powershell-5.1)
- [about_Trap](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_trap?view=powershell-5.1)
- [about_Try_Catch_Finally](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_try_catch_finally?view=powershell-5.1)
- [PowerShell Error Reporting](https://learn.microsoft.com/en-us/powershell/scripting/developer/cmdlet/windows-powershell-error-reporting?view=powershell-5.1)

### Null Handling and Type Conversion Caveats

- Use `$null -eq $value` or `$null -ne $value` for null comparisons to avoid potential parsing issues.
- For null checks, use `[string]::IsNullOrEmpty($value)` for strings.

#### References

- [Everything you wanted to know about $null](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-null?view=powershell-5.1)
- [PossibleIncorrectComparisonWithNull](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/rules/possibleincorrectcomparisonwithnull?view=ps-modules)

### Constructor

For .NET object construction, prefer using the `new` method of the class over `New-Object` cmdlet.

- Example:
  - OK: `[System.IO.FileInfo]::new('C:\folder\file.txt')`
  - NG: `New-Object -TypeName System.IO.FileInfo -ArgumentList 'C:\folder\file.txt'`
- The [AvoidNewObject](./scripts/Rules/Measure-AvoidNewObject.ps1) custom rule reports the `Net` parameter set of `New-Object`. The `-ComObject` parameter set is not reported.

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
- The [AvoidStringConcatenation](./scripts/Rules/Measure-AvoidStringConcatenation.ps1) custom rule reports `+` where either operand is statically known to be a string.
  It does not report `+=`, numeric or array addition, unary `+`, or operands whose type cannot be inferred.

#### References

- [Everything you wanted to know about variable substitution in strings](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-string-substitutions?view=powershell-5.1)

### Path Resolution

- Do not use `Convert-Path`.
  It throws an exception when the target path does not exist.
- Do not access a property on the result of `Resolve-Path` without `-Relative`, such as `(Resolve-Path $path).Path`.
  Without `-Relative`, `Resolve-Path` throws an exception when the target path does not exist, and `GetUnresolvedProviderPathFromPSPath` returns the path string directly.
  `Resolve-Path` without `-Relative` is allowed when the `System.Management.Automation.PathInfo` result itself is needed, for example when it is assigned to a variable or sent through a pipeline.
- Do not use `[System.IO.Path]::GetFullPath`.
  It resolves a relative path against the process current directory rather than the current PowerShell location, so it returns a different path after `Set-Location`.
- Prefer using `$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)`, which resolves against the PowerShell location and does not throw when the target does not exist.
- The [PreferGetUnresolvedProviderPathFromPSPath](./scripts/Rules/Measure-PreferGetUnresolvedProviderPathFromPSPath.ps1) custom rule reports every `Convert-Path` command, `Resolve-Path` commands that do not effectively specify `-Relative` and whose result has a property accessed, and `[System.IO.Path]::GetFullPath` invocations, including the `[IO.Path]` and `[Path]` forms.
  It does not report `Resolve-Path` with `-Relative`, a splatted `Resolve-Path` call whose arguments cannot be inspected, or a `Resolve-Path` whose `PathInfo` result is assigned, piped, or output directly.
  `Convert-Path` calls whose path argument is a wildcard-containing string literal (`*`, `?`, `[`) bound to `-Path` or the positional `Path` parameter are excluded from the report. `Convert-Path` expands such a pattern into matching paths while `GetUnresolvedProviderPathFromPSPath` leaves the wildcard characters unresolved, so the replacement would collapse a collection of paths into one literal pattern. The rule still flags `-LiteralPath`, variable, and splatted path arguments by command name alone.

#### Examples

- OK: `$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)`
- OK: `Resolve-Path -LiteralPath $existingPath -Relative`
- OK: `$pathInfo = Resolve-Path -LiteralPath $path`
- NG: `[System.IO.Path]::GetFullPath($path)`
- NG: `Convert-Path -Path $path`
- NG: `(Resolve-Path -LiteralPath $path).Path`

#### References

- [Convert-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/convert-path?view=powershell-5.1)
- [Resolve-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/resolve-path?view=powershell-5.1)
- [PathIntrinsics.GetUnresolvedProviderPathFromPSPath Method](https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.pathintrinsics.getunresolvedproviderpathfrompspath?view=powershellsdk-1.1.0)

### Path Joining

- When joining paths, prefer passing the path through the pipeline into `Join-Path -ChildPath`.
- This style is especially useful when concatenating multiple segments or chaining path construction.

#### Examples

- OK: `$PSScriptRoot | Join-Path -ChildPath 'src' | Join-Path -ChildPath 'module.psm1'`
- NG: `Join-Path $PSScriptRoot 'src\module.psm1'`
- NG: `Join-Path -Path $PSScriptRoot -ChildPath 'src\module.psm1'`
- The [AvoidJoinPathWithoutPipeline](./scripts/Rules/Measure-AvoidJoinPathWithoutPipeline.ps1) custom rule reports `Join-Path` commands that supply the path as an argument, whether named (`-Path`, including abbreviations) or positional.
  It does not report commands that only name `-ChildPath`, or splatted arguments whose binding cannot be inferred.

#### References

- [Join-Path](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/join-path?view=powershell-5.1)

### Wildcard Handling

- `Split-Path` accepts wildcard patterns through `-Path`, and passing an uncertain input via the pipeline can cause unexpected behavior.
- Escape path values with `[WildcardPattern]::Escape(String)` before calling `Split-Path`.
- A parameter that supports wildcards reads `*`, `?` and `[` in its value as a pattern instead of a literal path.
  - Brackets are legal in Windows file names, such as `foo[1].txt`, so a path that comes from a variable or from user input often carries them by accident.
  - `Split-Path -Resolve` returns the items that the path references, so an unescaped pattern can produce several items where the caller expected one.
- A value that arrives through the pipeline binds to the parameter that accepts pipeline input, so the call site has no `-LiteralPath` to switch to.
  - Escape the value and pass it to the wildcard-accepting parameter instead.
  - Pass the value to `-LiteralPath` when the call does not bind it through the pipeline, because `-LiteralPath` takes the backticks of an escaped value literally.
- The same holds for a name that you send to `Get-Command`, `Get-Alias` or `Get-Module`, and for a type name that you send to `Get-TypeData`.
- A string literal needs no escaping, because the pattern that you write out is intentional.

#### Examples

- OK: `[WildcardPattern]::Escape($path) | Split-Path -Extension`
- NG: `Split-Path -Path $path -Extension`
- The [AvoidUnescapedWildcardPipelineInput](./scripts/Rules/Measure-AvoidUnescapedWildcardPipelineInput.ps1) custom rule reports commands that bind pipeline input to a wildcard-accepting parameter, such as `Split-Path -Path` or `Get-Command -Name`.
  It does not report string literals, the output of another command, arguments that bind the parameter themselves, or commands outside the cmdlets that document wildcard support, such as `Join-Path`, which joins its `-Path` values literally.

#### References

- [about_Wildcards](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_wildcards?view=powershell-5.1)
- [WildcardPattern.Escape(String) Method](https://learn.microsoft.com/en-us/dotnet/api/system.management.automation.wildcardpattern.escape?view=powershellsdk-1.1.0)

### Positional Parameters

- Specify the parameter name of every argument in a command call.
- A positional argument hides the parameter it binds to, so a change to the parameter order silently changes the meaning of the call.

#### Examples

- OK: `Get-ChildItem -Path 'C:\src' -Recurse`
- OK: `Split-Path -Path $path -Extension`
- NG: `Get-ChildItem 'C:\src' -Recurse`
- NG: `Split-Path $path -Extension`
- The [AvoidPositionalParameters](./scripts/Rules/Measure-AvoidPositionalParameter.ps1) custom rule reports every argument that binds to a parameter by position.
  The built-in `PSAvoidUsingPositionalParameters` rule reports only commands that pass three or more positional arguments, so this rule covers the calls that the built-in rule leaves alone.
  It does not report an argument that follows a parameter name (such as the value of a `Where-Object` comparison switch), script blocks, splatted arguments, the dot-source operator, native and external commands, or Pester's own commands (`Describe`, `Context`, `It`, `Should-*`), whose positional form is the documented syntax.

#### References

- [about_CommonParameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_commonparameters?view=powershell-5.1)
- [about_Functions_Advanced_Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_functions_advanced_parameters?view=powershell-5.1)
- [about_Parameters](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_parameters?view=powershell-5.1)

### File Content Output

- Use `Out-File` instead of `Add-Content` or `Set-Content`.
  - It can both create new files and append (with `-Append`).
  - It supports `-NoClobber` to prevent overwriting existing files.
  - It does not take a read lock on the target file, avoiding sharing violations.
- The [PreferOutFile](./scripts/Rules/Measure-PreferOutFile.ps1) custom rule reports every `Add-Content` and `Set-Content` command, including module-qualified and splatted calls.
  It does not report a call that names `-Stream`, because `Out-File` cannot write to an alternate data stream.
  It also reports an `Out-File` command that does not name `-Encoding`, except a splatted call whose arguments cannot be inspected.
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
- The [RequireSelectObjectWait](./scripts/Rules/Measure-RequireSelectObjectWait.ps1) custom rule reports `Select-Object` commands that specify `-First` or `-Index` without `-Wait` when the pipeline element immediately before them is a native command.
  It does not report a call that also specifies `-SkipLast` or `-SkipIndex`, whose parameter sets have no `-Wait`.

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

- [Analyze.cmd](./scripts/Analyze.cmd) runs PSScriptAnalyzer with the custom rules that [Rules.psm1](./scripts/Rules.psm1) loads from [Rules/](./scripts/Rules/).
- [Parse.cmd](./scripts/Parse.cmd) parses PowerShell files.
- [Pester.cmd](./scripts/Pester.cmd) runs the repository test wrapper.

## References

- [Recommended `powershell.exe` Invocation Options](./references/cmd.md)
