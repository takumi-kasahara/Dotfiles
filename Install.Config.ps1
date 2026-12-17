#Requires -RunAsAdministrator
using namespace System.IO
<#
.SYNOPSIS
  Installs personal configuration files and application settings.

.DESCRIPTION
  Copies or creates symbolic links for personal configuration files, such as editor settings, browser profiles, and tool configurations, into their respective application data directories.
  Supports skipping identical files and creating symlinks when -SymLink is specified.

.NOTES
  Some destinations require the target application to be installed first.
  Creating symbolic links may require elevated privileges or Developer Mode.
#>
[CmdletBinding()]
param (
  [switch]
  $SymLink,
  [switch]
  $Force
)
Set-StrictMode -Version Latest
Set-Location -LiteralPath $PSScriptRoot

$shell = New-Object -ComObject 'Shell.Application'
class Installer {
  hidden [hashtable[]] $Sources = @()
  hidden [string[]] $Destinations = @()
  [Installer] Source([string]$path, [string]$name) {
    $this.Sources += @{
      Path = $path
      Name = $name
    }
    return $this
  }
  [Installer] Source([string]$path) {
    return $this.Source($path, $null)
  }
  [Installer] Destination([string]$path) {
    $this.Destinations += $path
    return $this
  }
  [void] Install() {
    foreach ($dest in $this.Destinations.GetEnumerator() | Sort-Object -Property Name) {
      if (-not (Test-Path -LiteralPath $dest)) {
        Write-Warning -Message "$dest not found."
        continue
      }
      foreach ($src in $this.Sources.GetEnumerator() | Sort-Object -Property Name) {
        if (-not (Test-Path -Path $src.Path)) {
          Write-Warning -Message "$($src.Path) not found."
          continue
        }
        Get-Item -Path $src.Path |
        ForEach-Object {
          $relative = $_.FullName.StartsWith($PSScriptRoot) ? (Resolve-Path -LiteralPath $_ -Relative) : ($_.FullName -replace [regex]::Escape($env:USERPROFILE), '~')
          $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($_)
          $name = $src.Name
          if (-not $name) {
            $name = Split-Path -Path $resolved -Leaf
          }
          $target = $dest | Join-Path -ChildPath $name
          $isLink = (Test-Path -LiteralPath $target) -and ($null -ne (Get-Item -LiteralPath $target -Force).LinkType)
          try {
            if ($SymLink -or -not $resolved.StartsWith($PSScriptRoot)) {
              if ((Test-Path -LiteralPath $target) -and (Get-Item -LiteralPath $target -Force).LinkTarget -ieq $resolved) {
                "Skiped: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
                return
              }
              $arguments = @{
                Path  = $dest
                Value = $resolved
                Name  = $name
              }
              if (Test-Path -LiteralPath $target) {
                "Replace: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
                Remove-Item -LiteralPath $target -Recurse -Force:$Force
              } else {
                "Create: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
              }
              New-Item @arguments -ItemType SymbolicLink -Force:$Force
            } else {
              if (Test-Path -LiteralPath $target) {
                $srcItem = Get-Item -LiteralPath $target -Force
                $destItem = Get-Item -LiteralPath $resolved -Force
                if (-not $isLink) {
                  if ($srcItem.PSIsContainer -and $destItem.PSIsContainer) {
                    $srcFiles = Get-ChildItem -LiteralPath $target -Recurse -File |
                    ForEach-Object {
                      @{
                        Path = $_.FullName.Substring($srcItem.FullName.Length).TrimStart('\')
                        Hash = (Get-FileHash -LiteralPath $_.FullName).Hash
                      }
                    }
                    $destFiles = Get-ChildItem -LiteralPath $resolved -Recurse -File |
                    ForEach-Object {
                      @{
                        Path = $_.FullName.Substring($destItem.FullName.Length).TrimStart('\')
                        Hash = (Get-FileHash -LiteralPath $_.FullName).Hash
                      }
                    }
                    if (@(Compare-Object -ReferenceObject $srcFiles -DifferenceObject $destFiles -Property Path, Hash).Count -eq 0) {
                      "Skiped: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
                      return
                    }
                  }
                  if (-not $srcItem.PSIsContainer -and -not $destItem.PSIsContainer) {
                    if ((Get-FileHash -LiteralPath $target).Hash -eq (Get-FileHash -LiteralPath $resolved).Hash) {
                      "Skiped: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
                      return
                    }
                  }
                }
                "Replace: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
                Remove-Item -LiteralPath $target -Recurse -Force:$Force
              }
              if (-not (Test-Path -LiteralPath $target)) {
                "Create: $relative -> $($target -replace [regex]::Escape($env:USERPROFILE), '~')" | Out-Host
              }
              Copy-Item -LiteralPath $resolved -Destination $target -Recurse -Force:$Force -PassThru
            }
          } catch [UnauthorizedAccessException] {
            Write-Error -ErrorRecord $_
          } catch {
            Write-Warning -Message $_.Exception.Message
          }
        }
      }
    }
  }
}

#region Local
[Installer]::new().
Source($shell.NameSpace('shell:SavedPictures').Self.Path).
Destination($shell.NameSpace('shell:Downloads').Self.Path).
Install()
#endregion

#region Application
# Firefox
[Installer]::new().
Source('.\Firefox\user.js').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Packages\Mozilla.MozillaFirefoxNightly_jag0gd4e3s9p2\LocalCache\Roaming\Mozilla\Firefox\Profiles\Default')).
Install()

# Tor Browser
# winget install --id TorProject.TorBrowser --exact --location %LOCALAPPDATA%\Programs
[Installer]::new().
Source('.\Firefox\user.tor.js', 'user.js').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Programs\Browser\TorBrowser\Data\Browser\profile.default')).
Install()

# Thunderbird
[Installer]::new().
Source('.\Thunderbird\user.js').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Packages\MozillaThunderbird.MozillaThunderbird_jag0gd4e3s9p2\LocalCache\Roaming\Thunderbird\Profiles\Default')).
Install()

# Visual Studio Code
[Installer]::new().
Source(($env:USERPROFILE | Join-Path -ChildPath '.vscode'), '.vscode-insiders').
Destination($env:USERPROFILE).
Install()
[Installer]::new().
Source(($env:APPDATA | Join-Path -ChildPath 'Code'), 'Code - Insiders').
Destination($env:APPDATA).
Install()
# https://code.visualstudio.com/docs/agent-customization/prompt-files#_prompt-file-locations
[Installer]::new().
Source('.\Code\*.json').
Source('.\Code\snippets').
Destination(($env:APPDATA | Join-Path -ChildPath 'Code\User')).
Install()
# https://learn.microsoft.com/en-us/visualstudio/ide/mcp-servers?view=visualstudio
[Installer]::new().
Source('.\Code\mcp.json', '.mcp.json').
Destination($env:USERPROFILE).
Install()

# ILSpy
[Installer]::new().
Source('.\ICSharpCode\ILSpy.xml').
Destination(($env:APPDATA | Join-Path -ChildPath 'ICSharpCode')).
Install()

# LINQPad
[Installer]::new().
Source('.\LINQPad\*.xml').
Destination(($shell.NameSpace('shell:Personal').Self.Path | Join-Path -ChildPath 'LINQPad Settings')).
Install()

# Rubberduck
[Installer]::new().
Source('.\Rubberduck\rubberduck.config').
Destination(($env:APPDATA | Join-Path -ChildPath 'Rubberduck')).
Install()

# Notepad++
[Installer]::new().
Source('.\Notepad++\*.xml').
Destination(($env:APPDATA | Join-Path -ChildPath 'Notepad++')).
Install()

# WinMerge
[Installer]::new().
Source('.\WinMerge\MergePlugins').
Destination(($env:APPDATA | Join-Path -ChildPath 'WinMerge')).
Install()
[Installer]::new().
Source('.\WinMerge\Filters').
Destination(($shell.NameSpace('shell:Personal').Self.Path | Join-Path -ChildPath 'WinMerge')).
Install()

# RStudio
[Installer]::new().
Source('.\RStudio\rstudio-prefs.json').
Destination(($env:APPDATA | Join-Path -ChildPath 'RStudio')).
Install()

# Sumatra PDF
[Installer]::new().
Source('.\SumatraPDF\SumatraPDF-settings.txt').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'SumatraPDF')).
Install()
#endregion

#region Development
# Git
$edit = Get-Command -Name edit.exe -ErrorAction SilentlyContinue
if ($edit) {
  git.exe config --global core.editor $edit.Source.Replace([Path]::DirectorySeparatorChar, [Path]::AltDirectorySeparatorChar)
  setx.exe EDITOR "`"$($edit.Source)`""
} else {
  git.exe config --global --unset core.editor
}
$gpg = Get-Command -Name gpg.exe -ErrorAction SilentlyContinue
if ($gpg) {
  [Installer]::new().
  Source('GnuPG\gpg-agent.conf').
  Destination(($env:APPDATA | Join-Path -ChildPath 'gnupg')).
  Install()
  git.exe config set --global gpg.program $gpg.Source.Replace([Path]::DirectorySeparatorChar, [Path]::AltDirectorySeparatorChar)
} else {
  git.exe config unset --global gpg.program
}
$ssh = Get-Command -Name ssh.exe -ErrorAction SilentlyContinue
if ($ssh) {
  git.exe config set --global core.sshCommand $ssh.Source.Replace([Path]::DirectorySeparatorChar, [Path]::AltDirectorySeparatorChar)
} else {
  git.exe config unset --global core.sshCommand
}
$ssh_keygen = Get-Command -Name ssh-keygen.exe -ErrorAction SilentlyContinue
if ($ssh_keygen) {
  git.exe config set --global gpg.ssh.program $ssh_keygen.Source.Replace([Path]::DirectorySeparatorChar, [Path]::AltDirectorySeparatorChar)
} else {
  git.exe config unset --global gpg.ssh.program
}
Copy-Item -LiteralPath ($PSScriptRoot | Join-Path -ChildPath 'Git\.gitignore') -Destination ($env:USERPROFILE | Join-Path -ChildPath '.config\git\ignore') -Force:$Force -PassThru
[Installer]::new().
Source('.\Git\gitconfig').
Destination(($env:ProgramFiles | Join-Path -ChildPath 'Git\etc')).
Install()
[Installer]::new().
Source('.\Git\.profile').
Source('.\Git\.bashrc').
Source('.\Git\.bash_aliases').
Source('.\Git\.bash_logout').
Source('.\Git\.gitconfig').
Source('.\Git\.gitmessage').
Source('.\Git\.inputrc').
Source('.\Git\.minttyrc').
Source('.\Git\.vimrc').
Destination($env:USERPROFILE).
Install()
[Installer]::new().
Source('.\Git\*.sh').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Programs')).
Install()

# GitHub Copilot
# https://code.visualstudio.com/docs/agent-customization/agent-skills#_create-a-skill
# https://code.visualstudio.com/docs/agent-customization/custom-agents#_custom-agent-file-locations
# https://code.visualstudio.com/docs/agent-customization/custom-instructions#_instructions-file-locations
[Installer]::new().
Source('.\.agents\skills').
Destination(($env:USERPROFILE | Join-Path -ChildPath '.agents')).
Install()
[Installer]::new().
Source('.\.github\agents').
Source('.\.github\instructions').
Destination(($env:USERPROFILE | Join-Path -ChildPath '.copilot')).
Install()
Copy-Item -Path ([WildcardPattern]::Escape($PSScriptRoot) | Join-Path -ChildPath '.copilot\*.json') -Destination ($env:USERPROFILE | Join-Path -ChildPath '.copilot') -Force:$Force -PassThru

# Microsoft 365 Copilot
# https://support.microsoft.com/en-us/microsoft-365-copilot/create-edit-skills-copilot
$copilot = $shell.NameSpace('shell:Personal').Self.Path | Join-Path -ChildPath 'Copilot'
# https://support.microsoft.com/en-us/excel/copilot/copilot-in-excel-skills
$xlsx = $copilot | Join-Path -ChildPath 'Microsoft Excel'
if (-not (Test-Path -LiteralPath $xlsx)) {
  New-Item -Path $xlsx -ItemType Directory -Force | Out-Null
}
$source = '.agents\skills\xlsx'
if (Test-Path -LiteralPath $source) {
  Copy-Item -LiteralPath $source -Destination ($xlsx | Join-Path -ChildPath 'skills') -Recurse -Force:$Force -PassThru
}
# https://support.microsoft.com/en-us/powerpoint/copilot/copilot-in-powerpoint-skills
$pptx = $copilot | Join-Path -ChildPath 'Microsoft PowerPoint'
if (-not (Test-Path -LiteralPath $pptx)) {
  New-Item -Path $pptx -ItemType Directory -Force | Out-Null
}
$source = '.agents\skills\pptx'
if (Test-Path -LiteralPath $source) {
  Copy-Item -LiteralPath $source -Destination ($pptx | Join-Path -ChildPath 'skills') -Recurse -Force:$Force -PassThru
}
# https://support.microsoft.com/en-us/word/copilot/draft-and-add-content-with-copilot-in-word
$docx = $copilot | Join-Path -ChildPath 'Microsoft Word'
if (-not (Test-Path -LiteralPath $docx)) {
  New-Item -Path $docx -ItemType Directory -Force | Out-Null
}
$source = '.agents\skills\docx'
if (Test-Path -LiteralPath $source) {
  Copy-Item -LiteralPath $source -Destination ($docx | Join-Path -ChildPath 'skills') -Recurse -Force:$Force -PassThru
}

# apm
# https://microsoft.github.io/apm/reference/cli/experimental/
apm.exe experimental list --json |
ConvertFrom-Json |
Where-Object { -not $_.enabled } |
ForEach-Object { apm.exe experimental enable $_.name }
[Installer]::new().
Source('.\.apm\*.json').
Source('.\.apm\*.yml').
Destination(($env:USERPROFILE | Join-Path -ChildPath '.apm')).
Install()
apm.exe install --global

# Subversion
[Installer]::new().
Source('.\Subversion\config').
Source('.\Subversion\servers').
Destination(($env:APPDATA | Join-Path -ChildPath 'Subversion')).
Install()
[Installer]::new().
Source('.\Subversion\*.cmd').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Programs')).
Install()

# npm
[Installer]::new().
Source('.\npm\.npmrc').
Destination($env:USERPROFILE).
Install()

# Dev Drive
# https://learn.microsoft.com/en-us/windows/dev-drive/
$devDrive = Get-Volume |
Where-Object -Property FileSystem -EQ 'ReFS' |
Select-Object -ExpandProperty DriveLetter -First 1
if ($devDrive) {
  $cache = "$($devDrive):\.cache"
  setx.exe XDG_CACHE_HOME "$cache"
  if ((Get-Command -Name npm.cmd -ErrorAction SilentlyContinue)) {
    $npm = "$($devDrive):\npm-cache"
    npm.cmd config set --global cache="$npm"
    setx.exe NPM_CONFIG_CACHE "$npm"
  }
  if ((Get-Command -Name nuget.exe -ErrorAction SilentlyContinue)) {
    $nuget = "$($devDrive):\.nuget\packages"
    nuget.exe config -set globalPackagesFolder="$nuget"
    setx.exe NUGET_PACKAGES "$nuget"
  }
  if ((Get-Command -Name pip.exe -ErrorAction SilentlyContinue)) {
    $pip = "$($devDrive):\pip\cache"
    pip.exe config set global.cache-dir "$pip"
    setx.exe PIP_CACHE_DIR "$pip"
  }
  if ((Get-Command -Name lms.exe -ErrorAction SilentlyContinue)) {
    $models = "$($devDrive):\.lmstudio\models"
    if (-not (Test-Path -LiteralPath $models)) {
      New-Item -Path $models -ItemType Directory -Force | Out-Null
    }
  }
  if ((Get-Command -Name ollama.exe -ErrorAction SilentlyContinue)) {
    $models = "$($devDrive):\.ollama\models"
    if (-not (Test-Path -LiteralPath $models)) {
      New-Item -Path $models -ItemType Directory -Force | Out-Null
    }
    setx.exe OLLAMA_NOHISTORY 1
    # https://docs.ollama.com/faq#how-do-i-set-them-to-a-different-location
    setx.exe OLLAMA_MODELS "$models"
    # https://docs.ollama.com/faq#how-do-i-configure-ollama-server
    setx.exe OLLAMA_FLASH_ATTENTION 1
    setx.exe OLLAMA_IGPU_ENABLE 1
    setx.exe OLLAMA_KV_CACHE_TYPE q4_0
  }
}

# Chocolatey
cmd.exe /D /E:ON /V:OFF /S /C call '.\Chocolatey\choco.feature.cmd'

# WinGet
[Installer]::new().
Source('.\WinGet\settings.json').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\LocalState')).
Install()

# Windows Terminal
[Installer]::new().
Source('.\wt\settings.json').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState')).
Install()
[Installer]::new().
Source('.\wt\settings.preview.json', 'settings.json').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState')).
Install()
[Installer]::new().
Source('.\wtai\settings.json').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Packages\Microsoft.IntelligentTerminal_8wekyb3d8bbwe\LocalState')).
Install()

# Command Prompt
[Installer]::new().
Source('.\Windows\autoexec.bat').
Destination($env:USERPROFILE).
Install()
reg.exe add 'HKCU\Software\Microsoft\Command Processor' /v AutoRun /t REG_EXPAND_SZ /d 'call "%USERPROFILE%\autoexec.bat"' /f

# PowerShell
$ps5 = [WildcardPattern]::Escape((powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command '$PROFILE.CurrentUserAllHosts')) | Split-Path -Parent
[Installer]::new().
Source('.\Windows\PowerShell.5.ps1', 'profile.ps1').
Destination($ps5).
Install()
$ps7 = [WildcardPattern]::Escape((pwsh.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command '$PROFILE.CurrentUserAllHosts')) | Split-Path -Parent
[Installer]::new().
Source('.\Windows\PowerShell.7.ps1', 'profile.ps1').
Destination($ps7).
Install()
if ((Get-Command -Name gh.exe -ErrorAction SilentlyContinue)) {
  gh.exe completion --shell powershell | Out-File -LiteralPath ($env:USERPROFILE | Join-Path -ChildPath 'completion.ps1')
  gh.exe completion --shell bash | Out-File -LiteralPath ($env:USERPROFILE | Join-Path -ChildPath 'completion.bash')
}
if ($PSEdition -eq 'Core') {
  Get-ExperimentalFeature |
  Where-Object -Property Enabled -Not |
  Enable-ExperimentalFeature
}

# Event Viewer
[Installer]::new().
Source('.\Windows\Events\*.xml').
Destination(($env:LOCALAPPDATA | Join-Path -ChildPath 'Microsoft\Event Viewer\Views')).
Install()

# Windows Subsystem for Linux
if ((Get-Command -Name wsl.exe -ErrorAction SilentlyContinue)) {
  try {
    wsl.exe --status >$null 2>&1
  } catch {
    wsl.exe --install
  }
  [Installer]::new().
  Source('.\Linux\.wslconfig').
  Destination($env:USERPROFILE).
  Install()
  # https://learn.microsoft.com/en-us/windows/wsl/filesystems#share-environment-variables-between-windows-and-wsl-with-wslenv
  'Config: WSLENV' | Out-Host
  setx.exe WSLENV USERPROFILE/up >$null

  $config = Import-PowerShellDataFile -LiteralPath 'Linux.psd1'
  @(wsl.exe --list --all --quiet) |
  ForEach-Object { $_ -replace '\0', [string]::Empty } |
  Where-Object -Property Length -GT 0 -PipelineVariable distro |
  ForEach-Object {
    "Distro: $distro" | Out-Host
    return $config.GetEnumerator() | Where-Object { $_.Name -eq $distro }
  } |
  ForEach-Object {
    $sh = "Linux/$($_.Value.Folder)/$($_.Value.Group).sh"
    if (-not (Test-Path -LiteralPath $sh)) {
      Write-Warning -Message "$sh not found."
      return
    }
    wsl.exe --distribution $distro sh -c "for u in \`$(cut -d: -f1 /etc/passwd); do id -nG `"\`$u`" | grep -qw `"$($_.Value.Group)`" && echo `"\`$u`"; done" |
    ForEach-Object {
      "Config: $($_)@$distro" | Out-Host
      wsl.exe --distribution $distro --user $_ $sh $SymLink $Force
    }
  }
  wsl.exe --shutdown
} else {
  Write-Warning -Message 'WSL not available.'
}
#endregion
