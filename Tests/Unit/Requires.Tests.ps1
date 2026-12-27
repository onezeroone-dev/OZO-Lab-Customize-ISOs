# Tests of the script's #Requires module prerequisites and exit codes, in a -File child of each edition (1.0.2), with the exact module versions the script requires since 1.2.1, taken from the module repositories' Git tags
# Parameters
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', 'Refusals', Justification = 'Set in BeforeDiscovery and used as the -ForEach data of the RQ3 test, in another script block, which the rule does not follow.')]
Param ()

BeforeDiscovery {
    # Get the module versions the tests expect the script to require; they are written out in Tests\Support\OZOTestPins.ps1, the one place to change when a pin moves, and never read from the script
    $Pin = & (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestPins.ps1")
    # Build the refusal cases: each module offered only at the release before the exact version, then only at a version just after it
    $Refusals = @(ForEach ($Kind in @("Older", "Newer")) { ForEach ($Name in $Pin.Keys) { @{ Name = $Name; Kind = $Kind.ToLowerInvariant(); Other = $Pin[$Name][$Kind]; Exact = $Pin[$Name].Exact } } })
}
BeforeAll {
    # Refuse to run elevated, so the child, which runs without its elevation line, can never reach anything an administrator could change
    If ((New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -eq $true) {
        throw "Run the unit tests in a session that isn't elevated."
    }
    # Extract and import the modules at the versions the script requires; the child loads the same extracted copies through #Requires, and every test file's session stays the same
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    # Get the module versions the tests expect the script to require (Tests\Support\OZOTestPins.ps1)
    $script:Pin = & (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestPins.ps1")
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1")).ProviderPath
    $script:Lines = [System.IO.File]::ReadAllLines($script:ScriptPath)
    $script:Root = Join-Path -Path $TestDrive -ChildPath "Child"
    $null = New-Item -ItemType Directory -Path $script:Root -Force

    # Write a fake module under Root\<Folder>\<Name>\<Version>; the fake OZOLogger's New-OZOLogger prints each message, and nothing runs while a fake loads (powershell-pitfalls.md: exit code 0 under #Requires)
    Function New-FakeModule {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes files under the Pester TestDrive only.')]
        [CmdletBinding()]
        Param ([String]$Folder, [String]$Name, [String]$Version, [String]$Guid, [String]$Body)
        $Base = Join-Path -Path $script:Root -ChildPath ($Folder + "\" + $Name + "\" + $Version)
        $null = New-Item -ItemType Directory -Path $Base -Force
        [System.IO.File]::WriteAllText((Join-Path -Path $Base -ChildPath ($Name + ".psm1")), $Body, [System.Text.Encoding]::ASCII)
        [System.IO.File]::WriteAllText((Join-Path -Path $Base -ChildPath ($Name + ".psd1")), ("@{ RootModule = '" + $Name + ".psm1'; ModuleVersion = '" + $Version + "'; GUID = '" + $Guid + "'; FunctionsToExport = '*' }"), [System.Text.Encoding]::ASCII)
        return (Join-Path -Path $script:Root -ChildPath $Folder)
    }
    $script:LoggerBody = 'Function New-OZOLogger { $Logger = [PSCustomObject]@{}; $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ([String]$Message, [String]$Level) [Console]::WriteLine("LOG " + $Level + ": " + $Message) }; $Logger }'
    # The fake OZOLogger has the version the script requires, so most tests can read the script's messages as LOG lines; the "real modules" tests use the real one
    $script:LoggerFolder = New-FakeModule -Folder "Logger" -Name "OZOLogger" -Version $script:Pin.OZOLogger.Exact -Guid "bfac40de-f4c1-4607-b0e6-ebd1ce8ca9a3" -Body $script:LoggerBody
    # Write a copy of an extracted module under Root\<Folder>\<Name>\<Version>, with only the version in its manifest changed, so the copy works exactly as the version the script requires and a script that accepted it would run to its end
    Function New-RenumberedModule {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes files under the Pester TestDrive only.')]
        [CmdletBinding()]
        Param ([String]$Folder, [String]$Name, [String]$Version)
        $Base = Join-Path -Path $script:Root -ChildPath ($Folder + "\" + $Name + "\" + $Version)
        $null = New-Item -ItemType Directory -Path $Base -Force
        Copy-Item -Path (Join-Path -Path $script:OZOPinnedModule[$Name].Base -ChildPath "*") -Destination $Base -Recurse
        $Manifest = Join-Path -Path $Base -ChildPath ($Name + ".psd1")
        $Text = [System.IO.File]::ReadAllText($Manifest)
        $Line = "ModuleVersion = '" + $script:OZOPinnedModule[$Name].Version + "'"
        # The manifest must hold the version line exactly once, or the copy would keep the version the script requires
        ([Regex]::Matches($Text, [Regex]::Escape($Line))).Count | Should -Be 1
        [System.IO.File]::WriteAllText($Manifest, $Text.Replace($Line, ("ModuleVersion = '" + $Version + "'")))
        [String](Import-PowerShellDataFile -LiteralPath $Manifest).ModuleVersion | Should -Be $Version
        return (Join-Path -Path $script:Root -ChildPath $Folder)
    }
    # Create the versions that the refusal tests offer in place of the exact one: the versions released just before (what an operator who installed before 1.2.1 has; fakes, because a script that accepted them is the 1.2.0 script, which the newer-version tests catch), and a version just after each, which a script that asked for a minimum would load and run
    $script:OtherFolder = @{
        "OZO older"       = New-FakeModule -Folder "OlderOZO" -Name "OZO" -Version $script:Pin.OZO.Older -Guid "c3ef00b7-bd75-482f-bbe1-9291799943b9" -Body 'Function Get-OZOFakeOld { "old" }'
        "OZOLogger older" = New-FakeModule -Folder "OlderLogger" -Name "OZOLogger" -Version $script:Pin.OZOLogger.Older -Guid "bfac40de-f4c1-4607-b0e6-ebd1ce8ca9a3" -Body $script:LoggerBody
        "OZOFiles older"  = New-FakeModule -Folder "OlderOZOFiles" -Name "OZOFiles" -Version $script:Pin.OZOFiles.Older -Guid "dbf0be63-db6e-44cd-bed5-57460b52b64f" -Body 'Function Test-OZOPath { $true }'
        "OZO newer"       = New-RenumberedModule -Folder "NewerOZO" -Name "OZO" -Version $script:Pin.OZO.Newer
        # The newer OZOLogger is a fake, not a renumbered copy: the real one writes to the Windows Event Log, and a script that accepted it would run
        "OZOLogger newer" = New-FakeModule -Folder "NewerLogger" -Name "OZOLogger" -Version $script:Pin.OZOLogger.Newer -Guid "bfac40de-f4c1-4607-b0e6-ebd1ce8ca9a3" -Body $script:LoggerBody
        "OZOFiles newer"  = New-RenumberedModule -Folder "NewerOZOFiles" -Name "OZOFiles" -Version $script:Pin.OZOFiles.Newer
    }
    $script:SystemModules = Join-Path -Path ([Environment]::SystemDirectory) -ChildPath "WindowsPowerShell\v1.0\Modules"

    # Write the child copy: the script without its elevation line, so it runs unelevated, with stubs before its main part; the CIM and event log stubs are global functions, which the modules' own calls find before the real cmdlets, and print a marker, so a passing run proves the stub answered and the real OZOLogger writes no event; every command that changes the computer throws
    $script:Lines[0] | Should -BeExactly "#Requires -Version 5.1"
    # The whole line, in the script's order (OZO, OZOLogger, OZOFiles), with the versions the tests expect
    $script:Lines[1] | Should -BeExactly ('#Requires -Modules @{ModuleName="OZO";RequiredVersion="' + $script:Pin.OZO.Exact + '"},@{ModuleName="OZOLogger";RequiredVersion="' + $script:Pin.OZOLogger.Exact + '"},@{ModuleName="OZOFiles";RequiredVersion="' + $script:Pin.OZOFiles.Exact + '"}')
    $script:Lines[2] | Should -BeExactly "#Requires -RunAsAdministrator"
    $Stub = [System.Collections.Generic.List[String]]::new()
    $Stub.Add('# --- TEST STUBS ---')
    $Stub.Add('Function global:Get-CimInstance { [CmdletBinding()] Param ([String]$ClassName, [String]$Filter) [Console]::WriteLine("STUB Get-CimInstance " + $ClassName) }')
    $Stub.Add('Function global:Invoke-CimMethod { [CmdletBinding()] Param ([Parameter(ValueFromRemainingArguments = $true)] $Rest) throw "STUB: unexpected Invoke-CimMethod" }')
    $Stub.Add('Function global:Get-WinEvent { [CmdletBinding()] Param ([String]$ListProvider) [Console]::WriteLine("STUB Get-WinEvent " + $ListProvider) }')
    $Stub.Add('Function global:New-WinEvent { [CmdletBinding()] Param ([String]$ProviderName, [Int32]$Id, [Object[]]$Payload) [Console]::WriteLine("STUB New-WinEvent " + $ProviderName + " " + $Id + ": " + $Payload[-1]) }')
    ForEach ($Name in @("Unblock-File", "Set-Acl", "Move-Item", "Copy-Item", "Start-Process", "Mount-DiskImage", "Dismount-DiskImage", "Export-WindowsImage", "Remove-Item")) { $Stub.Add('Function global:' + $Name + ' { [CmdletBinding()] Param ([Parameter(ValueFromRemainingArguments = $true)] $Rest) throw "STUB: unexpected ' + $Name + '" }') }
    $Stub.Add('ForEach ($StubModule in @(Get-Module -Name OZO, OZOFiles, OZOLogger)) { [Console]::WriteLine("STUB MODULE " + $StubModule.Name + " " + $StubModule.Version + " " + $StubModule.ModuleBase) }')
    $Stub.Add('# --- END TEST STUBS ---')
    $Copy = [System.Collections.Generic.List[String]]::new()
    For ($Index = 0; $Index -lt $script:Lines.Count; $Index++) {
        If ($Index -eq 2) { continue }
        If ($script:Lines[$Index] -ceq "# MAIN") { $Copy.AddRange($Stub) }
        $Copy.Add($script:Lines[$Index])
    }
    $Copy | Should -Contain "# --- END TEST STUBS ---"
    $script:Child = Join-Path -Path $script:Root -ChildPath "ozo-lab-customize-isos.ps1"
    [System.IO.File]::WriteAllText($script:Child, (($Copy -join "`r`n") + "`r`n"), [System.Text.Encoding]::ASCII)
    # The child's profile, with an empty Downloads folder, and a lab folder that doesn't exist; the desktop account is unknown (the CIM stub finds no File Explorer), so the child uses this profile
    $script:ChildProfile = Join-Path -Path $script:Root -ChildPath "Profile"
    $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:ChildProfile -ChildPath "Downloads") -Force
    $script:Lab = Join-Path -Path $script:Root -ChildPath "no-lab"

    # The hosts to run the child in: Windows PowerShell 5.1 always, and PowerShell 7 when it is installed
    $script:PowerShell51 = Join-Path -Path ([Environment]::SystemDirectory) -ChildPath "WindowsPowerShell\v1.0\powershell.exe"
    $script:PowerShell7 = @(Get-Command -Name pwsh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { $_.Source })

    # Run a PowerShell child with the given module folders and arguments; return its output lines and exit code
    Function Invoke-Child {
        Param ([String]$Exe, [String[]]$ModuleFolders, [String[]]$Arguments = @(), [String[]]$Command = @())
        $Variables = @{ PSModulePath = (($ModuleFolders + @($script:SystemModules)) -join ";"); USERPROFILE = $script:ChildProfile }
        $Saved = @{}
        ForEach ($Key in $Variables.Keys) { $Saved[$Key] = [Environment]::GetEnvironmentVariable($Key, "Process") }
        $global:LASTEXITCODE = -999
        Try {
            ForEach ($Key in $Variables.Keys) { [Environment]::SetEnvironmentVariable($Key, $Variables[$Key], "Process") }
            # Standard error is merged so a failure shows in the output; a 5.1 child's stderr can become an ErrorRecord, so keep the preference at Continue
            $ErrorActionPreference = "Continue"
            If ($Command.Count -gt 0) {
                $Lines = @(& $Exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command $Command 2>&1 | ForEach-Object { [String]$_ })
            } Else {
                $Lines = @(& $Exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $script:Child @Arguments 2>&1 | ForEach-Object { [String]$_ })
            }
            $Code = $LASTEXITCODE
        } Finally {
            ForEach ($Key in $Saved.Keys) { [Environment]::SetEnvironmentVariable($Key, $Saved[$Key], "Process") }
        }
        return [PSCustomObject]@{ Out = ($Lines -join "`n"); Lines = $Lines; Code = $Code }
    }
    # Return the folders, among those the child really searches, that hold exactly this version of the module, which would let the child pass a refusal test (powershell-pitfalls.md: ask the child for its PSModulePath); a 5.1 child always searches Program Files\WindowsPowerShell\Modules, so an all-users install of the exact version there can't be hidden from it
    Function Get-ExactCopy {
        Param ([String]$Exe, [String[]]$ModuleFolders, [String]$Name, [String]$Version)
        # Ask the child; each copy's folder follows a marker, so a warning or other output can't pass for a copy, and a failure stops the probe with a nonzero exit code
        $Probe = Invoke-Child -Exe $Exe -ModuleFolders $ModuleFolders -Command @(("`$ErrorActionPreference = 'Stop'; Get-Module -ListAvailable -Name " + $Name + " | Where-Object { `$_.Version -eq [Version]'" + $Version + "' } | ForEach-Object { 'EXACT-COPY ' + `$_.ModuleBase }; 'PROBE-DONE'"))
        # Determine if the probe failed or didn't finish; a failed probe must fail the test, never skip it
        If ($Probe.Code -ne 0 -or @($Probe.Lines | Where-Object { $_ -ceq "PROBE-DONE" }).Count -ne 1) {
            # Probe failed; throw with its output
            throw ("The module probe in the child exited with " + $Probe.Code + ": " + $Probe.Out)
        }
        # Return the folders from the marked lines only
        return @($Probe.Lines | Where-Object { $_ -clike "EXACT-COPY *" } | ForEach-Object { $_.Substring(11).Trim() })
    }
    # Return the pattern of the line the child prints for a module loaded from the copy extracted from its tag
    Function Get-PinnedLine {
        Param ([String]$Name)
        return ("(?m)^STUB MODULE " + $Name + " " + [Regex]::Escape([String]$script:OZOPinnedModule[$Name].Version) + " " + [Regex]::Escape($script:OZOPinnedModule[$Name].Base) + "\s*$")
    }
}

Describe "The versions the refusal tests offer (Tests\Support\OZOTestPins.ps1)" {
    # The three module names are written out, so a module missing from the pins file fails here; the versions are read when the test runs
    It "offers an Older <Name> below the Exact version and a Newer one above it, compared as versions" -ForEach @(
        @{ Name = "OZO" }
        @{ Name = "OZOLogger" }
        @{ Name = "OZOFiles" }
    ) {
        # Parse each as a version, which throws on a missing or malformed one; a cast would turn a missing one into $null, and a comparison with $null passes (powershell-pitfalls.md: vacuous assertions)
        $Exact = [Version]::Parse([String]$script:Pin[$Name].Exact)
        $Older = [Version]::Parse([String]$script:Pin[$Name].Older)
        $Newer = [Version]::Parse([String]$script:Pin[$Name].Newer)
        # An Older equal to Exact makes the refusal tests skip on their own fake, and a Newer at or below Exact can't tell RequiredVersion from a minimum
        $Older | Should -BeLessThan $Exact -Because ("the refusal tests offer " + $Name + " " + $Older + " as the release before " + $Exact)
        $Newer | Should -BeGreaterThan $Exact -Because ("the refusal tests offer " + $Name + " " + $Newer + " as a version after " + $Exact)
    }
}

Describe "Module prerequisites and exit codes under #Requires, in a -File child (1.0.2; exact versions since 1.2.1)" -ForEach @(
    @{ HostName = "Windows PowerShell 5.1"; Key = "51"; Pin = $Pin }
    @{ HostName = "PowerShell 7"; Key = "7"; Pin = $Pin }
) {
    BeforeAll {
        $script:Exe = $(If ($Key -eq "51") { $script:PowerShell51 } Else { [String]($script:PowerShell7 | Select-Object -First 1) })
        # The exact OZO and OZOFiles from their tags, with the fake OZOLogger of the exact version, or with the real one from its tag
        $script:GoodFolders = @($script:LoggerFolder, $script:OZOPinnedModule["OZO"].Folder, $script:OZOPinnedModule["OZOFiles"].Folder)
        $script:RealFolders = @($script:OZOPinnedModule["OZOLogger"].Folder, $script:OZOPinnedModule["OZO"].Folder, $script:OZOPinnedModule["OZOFiles"].Folder)
        $script:FakeLoggerLine = "(?m)^STUB MODULE OZOLogger " + [Regex]::Escape($script:Pin.OZOLogger.Exact) + " " + [Regex]::Escape((Join-Path -Path $script:LoggerFolder -ChildPath ("OZOLogger\" + $script:Pin.OZOLogger.Exact))) + "\s*$"
    }
    BeforeEach {
        If ([String]::IsNullOrEmpty($script:Exe) -eq $true) { Set-ItResult -Skipped -Because "PowerShell 7 isn't installed" }
    }
    It "takes the modules from the tags of the versions the script requires: OZO <Pin.OZO.Exact>, OZOLogger <Pin.OZOLogger.Exact> and OZOFiles <Pin.OZOFiles.Exact>" {
        # In import order (OZOLogger, OZO, OZOFiles), each with the tag of its version: the letter v, then the version
        @($script:OZOPinnedModule.Keys | ForEach-Object { $_ + " " + $script:OZOPinnedModule[$_].Version + " " + $script:OZOPinnedModule[$_].Tag }) | Should -Be @(@("OZOLogger", "OZO", "OZOFiles") | ForEach-Object { $_ + " " + $script:Pin[$_].Exact + " v" + $script:Pin[$_].Exact })
    }
    It "RQ1 <HostName>: loads exactly OZO <Pin.OZO.Exact> and OZOFiles <Pin.OZOFiles.Exact> from their tags through #Requires, never another copy, finds the desktop account through the stub, and exits 0 when -WhatIf builds nothing" {
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $script:GoodFolders -Arguments @("-AD", "-WhatIf", "-LabPath", $script:Lab)
        $Run.Out | Should -Match (Get-PinnedLine -Name "OZO")
        $Run.Out | Should -Match (Get-PinnedLine -Name "OZOFiles")
        $Run.Out | Should -Match $script:FakeLoggerLine
        @($Run.Lines | Where-Object { $_ -clike "STUB MODULE *" }).Count | Should -Be 3 -Because "one copy of each module is loaded"
        $Run.Out | Should -Match "(?m)^STUB Get-CimInstance Win32_Process\s*$"
        $Run.Out | Should -Match "(?m)^LOG Information: OZO-AD-Lab-Windows-Server results: not built, because -WhatIf was used"
        $Run.Out | Should -Match "(?m)^LOG Information: Process complete\.\s*$"
        $Run.Out | Should -Not -Match "STUB: unexpected"
        $Run.Code | Should -Be 0
    }
    It "RQ2 <HostName>: still exits 1 when the lab folder is refused, with OZO and OZOFiles loaded by #Requires" {
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $script:GoodFolders -Arguments @("-AD", "-LabPath", "\\localhost\OZOTestNoSuchShare")
        $Run.Out | Should -Match (Get-PinnedLine -Name "OZO")
        $Run.Out | Should -Match "(?m)^STUB Get-CimInstance Win32_Process\s*$"
        $Run.Out | Should -Match "(?m)^LOG Error: The lab folder '\\\\localhost\\OZOTestNoSuchShare', given with -LabPath, can't be used, because it must be on this computer"
        $Run.Out | Should -Not -Match "STUB: unexpected"
        $Run.Code | Should -Be 1
    }
    It "RQ3 <HostName>: refuses to run, exiting 1, with only the <Kind> <Name> <Other> instead of exactly <Exact>, where 1.2.0 would have run" -ForEach $Refusals {
        # The other two modules are the exact ones; this one is offered only at the other version, which the child must find, or the test would prove nothing
        $OtherFolder = $script:OtherFolder[($Name + " " + $Kind)]
        Join-Path -Path $OtherFolder -ChildPath ($Name + "\" + $Other + "\" + $Name + ".psd1") | Should -Exist
        $Folders = @($(If ($Name -eq "OZOLogger") { $OtherFolder } Else { $script:LoggerFolder }), $(If ($Name -eq "OZO") { $OtherFolder } Else { $script:OZOPinnedModule["OZO"].Folder }), $(If ($Name -eq "OZOFiles") { $OtherFolder } Else { $script:OZOPinnedModule["OZOFiles"].Folder }))
        # Skip only when exactly the required version is installed where this child finds it anyway, which no test can hide; any other installed version changes nothing
        $ExactCopy = @(Get-ExactCopy -Exe $script:Exe -ModuleFolders $Folders -Name $Name -Version $Exact)
        If ($ExactCopy.Count -gt 0) { Set-ItResult -Skipped -Because ("exactly " + $Name + " " + $Exact + " is installed where the child finds it: " + ($ExactCopy -join "; ")); return }
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $Folders -Arguments @("-AD", "-WhatIf", "-LabPath", $script:Lab)
        $Run.Out | Should -Not -Match "(?m)^(LOG|STUB)"
        # The refusal is #Requires' own, naming this module case-sensitively in each edition's words; compared without white space, because a child's error can wrap
        $Flat = $Run.Out -replace "\s", ""
        # Windows PowerShell 5.1 names only the module ("are missing: OZO."), even when a newer version is installed; PowerShell 7 names the module and the version
        $Missing = $(If ($Key -eq "51") { $Name + "\." } Else { "Themodule'" + $Name + "'cannotbefoundwithRequiredVersion'" + [Regex]::Escape($Exact) + "'\." })
        $Flat | Should -CMatch ('specifiedbythe"#requires"statementsofthescriptaremissing:' + $Missing)
        # Only Windows PowerShell 5.1 prints the error's identifier; PowerShell 7's concise view leaves it out
        If ($Key -eq "51") { $Flat | Should -Match "ScriptRequiresMissingModules" }
        $Run.Code | Should -Be 1
    }
    It "RQ4 <HostName>: with a newer version of each module also present, in folders searched first, loads exactly the required versions, one copy of each, and exits 0" {
        # A script that asked for minimums would load the newer OZO and OZOFiles; one that listed OZOFiles before OZOLogger would load two OZOLoggers, the newer one for OZOFiles' own minimum
        $Folders = @($script:OtherFolder["OZOLogger newer"], $script:OtherFolder["OZO newer"], $script:OtherFolder["OZOFiles newer"]) + $script:GoodFolders
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $Folders -Arguments @("-AD", "-WhatIf", "-LabPath", $script:Lab)
        $Run.Out | Should -Match (Get-PinnedLine -Name "OZO")
        $Run.Out | Should -Match (Get-PinnedLine -Name "OZOFiles")
        $Run.Out | Should -Match $script:FakeLoggerLine
        @($Run.Lines | Where-Object { $_ -clike "STUB MODULE *" }).Count | Should -Be 3 -Because "one copy of each module is loaded"
        $Run.Out | Should -Match "(?m)^LOG Information: Process complete\.\s*$"
        $Run.Code | Should -Be 0
    }
    It "RQ5 <HostName>: with the three real modules loaded by exact version, the real OZOLogger included, the script's exit code survives -File: <Code> <Case>" -ForEach @(
        @{ Code = 0; Case = "when -WhatIf builds nothing"; Arguments = @("-AD", "-WhatIf"); LabPath = ""; Logged = "Process complete\." }
        @{ Code = 1; Case = "when the lab folder is refused"; Arguments = @("-AD"); LabPath = "\\localhost\OZOTestNoSuchShare"; Logged = "The lab folder '\\\\localhost\\OZOTestNoSuchShare', given with -LabPath, can't be used" }
    ) {
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $script:RealFolders -Arguments ($Arguments + @("-LabPath", $(If ($LabPath -eq "") { $script:Lab } Else { $LabPath })))
        ForEach ($ModuleName in @("OZO", "OZOLogger", "OZOFiles")) { $Run.Out | Should -Match (Get-PinnedLine -Name $ModuleName) }
        @($Run.Lines | Where-Object { $_ -clike "STUB MODULE *" }).Count | Should -Be 3 -Because "one copy of each module is loaded"
        # The real OZOLogger ran, and its events went to the stubs, not to the Windows Event Log
        $Run.Out | Should -Match "(?m)^STUB Get-WinEvent One Zero One\s*$"
        $Run.Out | Should -Match ("(?m)^STUB New-WinEvent Microsoft-Windows-PowerShell 4100: " + $Logged)
        $Run.Out | Should -Not -Match "STUB: unexpected"
        $Run.Code | Should -Be $Code
    }
}
