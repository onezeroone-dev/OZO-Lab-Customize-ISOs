<#
    .SYNOPSIS
    Imports the OZOLogger, OZO and OZOFiles modules, at the exact versions the script requires, for the OZO-Lab-Customize-ISOs tests.
    .DESCRIPTION
    Dot-source this script in a BeforeAll block, before the script under test is run or dot-sourced. The script requires exact versions of the OZO, OZOLogger and OZOFiles modules, so this file reads those versions from the script's own #Requires line and takes each module from its repository's Git tag of that version (v1.11.0 for OZO 1.11.0), never from the repository's working tree, a copy installed on this computer or the PowerShell Gallery. The module repositories are cloned beside this repo; they are only read (git rev-parse and git archive), never checked out or changed. It throws, rather than skip or load another copy, if Git, a repository or a tag is missing, if a tag doesn't hold the version it names, or if another copy of a module is already loaded.

    The modules are extracted once per PowerShell session into a new folder in the temporary folder, OZO.Test.CustomizeISOs.<random>; Invoke-UnitTests.ps1 removes it after the run, and a session started another way leaves it for a later session to remove, once it is a day old (a PowerShell.Exiting event doesn't run after a -File script). If a module can't be extracted, the folder is removed at once, before the error is thrown again. Every test file in the session uses the same copies, because importing a module with classes twice can hide mocks from them in Windows PowerShell 5.1. They are imported in the script's own order: OZOLogger, OZO, then OZOFiles, whose own minimum for OZOLogger is then met by the exact one. OZOLogger is the real module; every test mocks or replaces New-OZOLogger.

    $script:OZOPinnedModule holds, for each module, its Version, Tag, Folder (the folder to put in a child process's PSModulePath), Base (the module's own folder) and Manifest. $script:OZODevModule is the same table under its earlier name, which Characterization.Tests.ps1 reads.
#>

# Parameters
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'The extracted modules are shared by every test file in the session, each of which dot-sources this file in its own scope; the global holds only their paths.')]
Param ()

# Extract one module's folder from a Git tag of its repository into a new folder, and return that folder; the repository is only read
Function Export-OZOTestModuleFromTag {
    [CmdletBinding()]
    [OutputType([String])]
    Param (
        [Parameter(Mandatory = $true)][String]$Repository,
        [Parameter(Mandatory = $true)][String]$Tag,
        [Parameter(Mandatory = $true)][String]$Name,
        [Parameter(Mandatory = $true)][String]$Destination
    )
    # Determine if Git is missing
    If (@(Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue).Count -eq 0) {
        # Git is missing; throw
        throw "The tests need Git on the PATH, to take the modules the script requires from their repositories' tags."
    }
    # Determine if the repository is missing
    If ((Test-Path -LiteralPath (Join-Path -Path $Repository -ChildPath ".git")) -eq $false) {
        # Repository is missing; throw
        throw ("The tests need the " + $Name + " module's repository at " + $Repository + "; clone it beside this repo.")
    }
    # A child's standard error can become an ErrorRecord in Windows PowerShell 5.1, so keep the preference at Continue around Git
    $ErrorActionPreference = "Continue"
    # Determine if the tag is missing; a missing tag fails the tests, it never skips them
    $null = & git -C $Repository rev-parse --verify --quiet ("refs/tags/" + $Tag + "^{commit}") 2>&1
    If ($LASTEXITCODE -ne 0) {
        # Tag is missing; throw
        throw ("The repository " + $Repository + " has no tag " + $Tag + ", which holds the " + $Name + " version the script requires; run: git -C """ + $Repository + """ fetch --tags")
    }
    # Tag exists; create the destination and archive the module's folder at the tag into it
    $null = New-Item -ItemType Directory -Path $Destination -Force
    $Archive = Join-Path -Path $Destination -ChildPath ($Name + ".zip")
    $GitOutput = @(& git -C $Repository archive --format=zip ("--output=" + $Archive) $Tag -- $Name 2>&1 | ForEach-Object { [String]$_ })
    # Determine if the archive failed
    If ($LASTEXITCODE -ne 0 -or (Test-Path -LiteralPath $Archive -PathType Leaf) -eq $false) {
        # Archive failed; throw with Git's output
        throw ("git archive of " + $Name + " at " + $Tag + " in " + $Repository + " failed: " + ($GitOutput -join " "))
    }
    # Git is done; set the preference back to Stop
    $ErrorActionPreference = "Stop"
    # Extract the archive into the destination and remove it
    Expand-Archive -LiteralPath $Archive -DestinationPath $Destination -Force
    Remove-Item -LiteralPath $Archive -Force
    # Return
    return $Destination
}

# Determine if this session hasn't extracted the modules yet, or its folder is gone
If ($null -eq (Get-Variable -Name OZOTestPinnedModule -Scope Global -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $global:OZOTestPinnedModule.Root -PathType Container) -eq $false) {
    # Not extracted; read the exact versions from the script's #Requires line
    $PinnedScript = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1"))
    $PinnedRequired = @([System.Management.Automation.Language.Parser]::ParseFile($PinnedScript, [ref]$null, [ref]$null).ScriptRequirements.RequiredModules)
    # Set this session's new folder in the temporary folder, and an empty table for the modules
    $PinnedRoot = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ("OZO.Test.CustomizeISOs." + [Guid]::NewGuid().ToString("N"))
    $PinnedTable = [Ordered]@{}
    # Try to extract every module; the folder is recorded for the session only once all three are in it
    Try {
        # Iterate over the modules in import order; each module's repository is cloned beside this repo
        ForEach ($Pinned in @(
            @{ Name = "OZOLogger"; Repository = "OZOLogger-PowerShell-Module" }
            @{ Name = "OZO"; Repository = "OZO-PowerShell-Module" }
            @{ Name = "OZOFiles"; Repository = "OZOFiles-PowerShell-Module" }
        )) {
            # Get this module's entry from the script's #Requires line
            $PinnedEntry = @($PinnedRequired | Where-Object { $_.Name -eq $Pinned.Name })
            # Determine if the script doesn't require this module by exact version
            If ($PinnedEntry.Count -ne 1 -or $null -eq $PinnedEntry[0].RequiredVersion) {
                # No exact version; throw, because the tests can't tell which tag to take
                throw ("The script's #Requires doesn't name " + $Pinned.Name + " once with RequiredVersion, so the tests can't tell which version to test with.")
            }
            # Set the version and its tag, and extract the module from that tag
            $PinnedVersion = [Version]$PinnedEntry[0].RequiredVersion
            $PinnedTag = "v" + $PinnedVersion
            $PinnedFolder = Export-OZOTestModuleFromTag -Repository ([System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath ("..\..\..\" + $Pinned.Repository)))) -Tag $PinnedTag -Name $Pinned.Name -Destination (Join-Path -Path $PinnedRoot -ChildPath ($Pinned.Name + "-" + $PinnedTag))
            $PinnedManifest = Join-Path -Path $PinnedFolder -ChildPath ($Pinned.Name + "\" + $Pinned.Name + ".psd1")
            # Determine if the tag doesn't hold the version it names
            If ((Test-Path -LiteralPath $PinnedManifest -PathType Leaf) -eq $false -or [Version](Import-PowerShellDataFile -LiteralPath $PinnedManifest).ModuleVersion -ne $PinnedVersion) {
                # Wrong or missing manifest; throw
                throw ("The tag " + $PinnedTag + " of " + $Pinned.Repository + " doesn't hold " + $Pinned.Name + " " + $PinnedVersion + " at " + $Pinned.Name + "\" + $Pinned.Name + ".psd1.")
            }
            # Add the module to the table
            $PinnedTable[$Pinned.Name] = [PSCustomObject]@{ Version = $PinnedVersion; Tag = $PinnedTag; Folder = $PinnedFolder; Base = (Split-Path -Path $PinnedManifest -Parent); Manifest = $PinnedManifest }
        }
    } Catch {
        # Extraction failed part-way; nothing records this session's folder yet, so Invoke-UnitTests.ps1 couldn't remove it, and each test file would leave another
        # Determine if the folder was created
        If ((Test-Path -LiteralPath $PinnedRoot -PathType Container) -eq $true) {
            # Folder was created; remove it, and only it
            Remove-Item -LiteralPath $PinnedRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
        # Throw the original error again, so the tests still fail with its message
        throw
    }
    # Keep the folder and the table for every test file in this session
    $global:OZOTestPinnedModule = [PSCustomObject]@{ Root = $PinnedRoot; Module = $PinnedTable }
    # Remove the folders that sessions started without Invoke-UnitTests.ps1 left more than a day ago; a younger one may belong to a run in progress
    Get-ChildItem -LiteralPath ([System.IO.Path]::GetTempPath()) -Directory -Filter "OZO.Test.CustomizeISOs.*" -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^OZO\.Test\.CustomizeISOs\.[0-9a-f]{32}$' -and $_.CreationTimeUtc -lt [DateTime]::UtcNow.AddDays(-1) } | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
}
# Set the table for this test file, and under its earlier name
$script:OZOPinnedModule = $global:OZOTestPinnedModule.Module
$script:OZODevModule = $script:OZOPinnedModule
# Iterate over the modules to import each one, once per session; importing a module with classes again can hide mocks from them on 5.1
ForEach ($ModuleName in $script:OZOPinnedModule.Keys) {
    # Get the module's entry and the copies of it that are loaded
    $PinnedModule = $script:OZOPinnedModule[$ModuleName]
    $LoadedModule = @(Get-Module -Name $ModuleName)
    # Determine if the module isn't loaded yet
    If ($LoadedModule.Count -eq 0) {
        # Module isn't loaded; import the extracted copy
        Import-Module -Name $PinnedModule.Manifest -ErrorAction Stop
    # ElseIf determine if another copy is loaded
    } ElseIf ($LoadedModule.Count -gt 1 -or [String]::Equals($LoadedModule[0].ModuleBase.TrimEnd("\"), $PinnedModule.Base.TrimEnd("\"), [System.StringComparison]::OrdinalIgnoreCase) -eq $false) {
        # Another copy is loaded; throw, because the tests must run against the version the script requires
        throw ("Another copy of " + $ModuleName + " is loaded (" + (@($LoadedModule | ForEach-Object { $_.ModuleBase }) -join "; ") + "). Run the tests in a new session.")
    }
}
