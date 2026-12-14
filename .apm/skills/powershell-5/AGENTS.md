# PowerShell 5.1 Coding Guidelines

## PSScriptAnalyzer custom rule development cycle

Custom rules enforce the Best Practices in [SKILL.md](./SKILL.md). They live in [scripts/rules](./scripts/rules) and are loaded automatically by [Analyze.ps1](./scripts/Analyze.ps1).

### 1. Check the built-in rules first

- Search the [PSScriptAnalyzer Rules](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/rules/readme?view=ps-modules) for a rule that already covers the guideline.
- Confirm against the installed module before writing anything:

  ```powershell
  Get-ScriptAnalyzerRule | Where-Object -Property Description -Like '*New-Object*'
  ```

- If a built-in rule covers the guideline, use it and link it from [SKILL.md](./SKILL.md) instead of creating a rule.
- Create a custom rule only when the guideline is broader than the built-in rule.

### 2. Create the rule module

Follow [Creating custom rules](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/create-custom-rule?view=ps-modules).

| Item        | Convention                                                                                                                 |
| ----------- | -------------------------------------------------------------------------------------------------------------------------- |
| File        | `scripts/Rules/<Guideline>.ps1`, one guideline per file                                                                    |
| Function    | `Measure-<Guideline>`, the only exported function                                                                          |
| Test file   | `scripts/Rules/<Guideline>.Tests.ps1`                                                                                      |
| Rule name   | `rules\Measure-<Guideline>` through [Rules.psm1](./scripts/Rules.psm1) and its [Rules.psd1](./scripts/Rules.psd1) manifest |
| Parameter   | One mandatory parameter whose name ends with `Ast` or `Token`                                                              |
| Output type | `[OutputType([Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.DiagnosticRecord[]])]`                                   |

Requirements from the documentation:

- Include comment-based help; the `.DESCRIPTION` becomes the rule description.
- Return objects with `Message`, `Extent`, `RuleName`, and `Severity`.
- Use `[CmdletBinding()]` and `Set-StrictMode -Version Latest` like any other module.

Conventions that the existing rules rely on:

- Inspect only the root script block. PSScriptAnalyzer calls the rule once per `ScriptBlockAst`, including nested ones, so guard with `if ($null -ne $ScriptBlockAst.Parent) { return }` to avoid duplicate reports.
- Set `RuleName = $PSCmdlet.MyInvocation.InvocationName -replace '^Measure-', [string]::Empty` so the rule reports its own name.
- Write the message as a single-quoted string so `$null` and `$value` stay literal.
- Add `SuggestedCorrections` only when the replacement is provably equivalent; `Analyze.ps1` runs with `-Fix` and would otherwise rewrite code with different behavior.
  - Cast the correction with `[Microsoft.Windows.PowerShell.ScriptAnalyzer.Generic.CorrectionExtent[]]@($correction)`; a plain array does not bind to `SuggestedCorrections`.
  - Use the 7-argument `CorrectionExtent` constructor to attach a description.
- Keep helper functions free of an `Ast`/`Token` parameter; PSScriptAnalyzer only treats functions that take one and return `DiagnosticRecord` as rules.
  - Name helpers with singular nouns, because PSScriptAnalyzer lints every function in the module (`PSUseSingularNouns`).
- Suppress `PSUseOutputTypeCorrectly` with a justification, since a rule declares `DiagnosticRecord[]` but emits one record per violation.
- Suppress `PSUseSingularNouns` on a rule whose guideline name is plural, such as `Measure-AvoidPositionalParameters`, with a justification.
  - The rule offers a rename correction, and `Analyze.ps1` runs with `-Fix`, so `Analyze.cmd` would otherwise rename the exported function and leave the module exporting nothing.

### 3. Create the tests

Write `scripts/Rules/<Guideline>.Tests.ps1` as described in [Pester v6 tests](./references/powershell-pester.md).

- Organize with one `Describe` per rule and `Context` blocks for `Output`, `Edge cases`, and `PSScriptAnalyzer integration`.
- Parse the code under test with [.ConvertToAst.ps1](./scripts/Rules/.ConvertToAst.ps1) and pass the root AST to the rule function.
  - Dot-source the helper in `BeforeAll` and call `ConvertTo-Ast -Code <code>`; it throws on a parse error, so a broken snippet never yields a partial AST.
  - `using namespace` has no effect inside Pester test scripts, so use fully qualified type names such as `[System.Management.Automation.Language.ScriptBlockAst]`.
- Assert the record shape, `RuleName`, `Severity`, `Extent.Text`, and the correction text.
- Cover the negative cases: the recommended syntax is not reported, other operators or parameter sets are not reported, a violation inside a nested script block is reported once, and a nested `ScriptBlockAst` passed directly yields nothing.
- For the integration case, dot-source [.InvokeCustomScriptAnalyzer.ps1](./scripts/Rules/.InvokeCustomScriptAnalyzer.ps1) in `BeforeAll` and call `Invoke-CustomScriptAnalyzer -ScriptDefinition <code> -CustomRulePath <path to Rules.psd1>`, then filter by the module-qualified rule name (`rules\Measure-<Guideline>`).
  - PSScriptAnalyzer keeps a single analyzer instance per process, so concurrent calls from parallel Pester runspaces corrupt each other. The helper serializes them with a named mutex. Never call `Invoke-ScriptAnalyzer -CustomRulePath` directly from a test.

### 4. Wire up and document

- No registration is needed: [Rules.psm1](./scripts/Rules.psm1) dot-sources every rule script in [rules](./scripts/rules), [Rules.psd1](./scripts/Rules.psd1) exports them, and `Analyze.ps1` passes the manifest to `-CustomRulePath` with `-IncludeDefaultRules`.
  - Add the rule function to `FunctionsToExport` in [Rules.psd1](./scripts/Rules.psd1), so the manifest keeps matching the folder.
- Reference the new rule from the matching section of [SKILL.md](./SKILL.md), including what it intentionally ignores.

Then confirm the fix end to end on a scratch file that violates the guideline, run `Analyze.cmd`, and check the file was rewritten as intended. Pester writes `coverage.xml` and `testResults.xml` to the current directory; delete them afterwards.

### PSScriptAnalyzer Invocation

Run PSScriptAnalyzer with [Analyze.cmd](./scripts/Analyze.cmd):

```bat
".apm\skills\powershell-5\scripts\Analyze.cmd" -Path ".\.apm\skills\powershell-5\scripts" -Recurse
```

```powershell
& '.\.apm\skills\powershell-5\scripts\Analyze.cmd' -Path '.\.apm\skills\powershell-5\scripts' -Recurse
```

#### Pester Invocation

Run Pester with [Pester.cmd](./scripts/Pester.cmd):

```bat
".apm\skills\powershell-5\scripts\Pester.cmd" -Path ".\.apm\skills\powershell-5\scripts\rules" -Parallel
```

```powershell
& '.\.apm\skills\powershell-5\scripts\Pester.cmd' -Path '.\.apm\skills\powershell-5\scripts\rules' -Parallel
```
