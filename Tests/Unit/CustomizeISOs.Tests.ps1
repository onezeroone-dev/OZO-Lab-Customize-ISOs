# Parameters
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'The mocks run inside the script under test, where $script: is that script''s scope; the globals hold the fake log and exit code and are removed in AfterAll.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', 'Pin', Justification = 'Set in BeforeDiscovery and used in the -ForEach data of two tests in "Script file", in other script blocks, which the rule does not follow.')]
Param ()

BeforeDiscovery {
    # Get the module versions the tests expect the script to require, for the test names; they are written out in Tests\Support\OZOTestPins.ps1, the one place to change when a pin moves, and never read from the script
    $Pin = & (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestPins.ps1")
}
BeforeAll {
    # Refuse to run elevated, so a mock that failed to load can never mount or build an ISO
    If ((New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -eq $true) {
        throw "Run the unit tests in a session that isn't elevated."
    }
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestISO.ps1")
    # Import the OZOLogger, OZO and OZOFiles modules at the exact versions the script requires, from their repositories' tags; the script calls their functions, and the CIM commands they use are mocked in the OZO module's scope below
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    # Build the lines that make a child process import the same three modules, in dependency order, without asking or printing "What if" under -Confirm or -WhatIf (powershell-pitfalls.md)
    $script:ChildImports = "& { `$WhatIfPreference = `$false; `$ConfirmPreference = 'None'; " + ((@((Join-Path -Path (Get-Module -Name OZOLogger).ModuleBase -ChildPath "OZOLogger.psd1"), $script:OZOPinnedModule["OZO"].Manifest, $script:OZOPinnedModule["OZOFiles"].Manifest) | ForEach-Object { "Import-Module -Name '" + $_.Replace("'", "''") + "' -Global -ErrorAction Stop" }) -join "; ") + " }"
    # Parse the script and write a copy without its #Requires lines, so it runs unelevated with the modules imported above
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1")).ProviderPath
    $script:ParseErrors = $null
    $script:Ast = [System.Management.Automation.Language.Parser]::ParseFile($script:ScriptPath, [ref]$null, [ref]$script:ParseErrors)
    $script:Text = Get-Content -LiteralPath $script:ScriptPath -Raw
    $Folder = Join-Path -Path $TestDrive -ChildPath "ScriptUnderTest"
    $null = New-Item -ItemType Directory -Path $Folder -Force
    $script:ScriptUnderTest = Join-Path -Path $Folder -ChildPath "ozo-lab-customize-isos.ps1"
    # Record the ACL that the staging folder is created with, and create it with one the unelevated test account can use; an unelevated account can't write into an admin-only folder, and the real creation method still runs
    $Create = 'New-OZODirectoryWithSecurity -LiteralPath $StagingDir -Security (New-OZOAdminOnlyDirectorySecurity)'
    If ($script:Text.IndexOf($Create) -lt 0) { throw "The script no longer creates its staging folder as the tests expect; update the test copy." }
    # Replace the table of Linux ISOs with one of the tiny test ISOs, whose hashes the tests know
    $Table = 'ForEach ($Definition in [OzoLinuxISO]::GetDefinitions()) {'
    If ($script:Text.IndexOf($Table) -lt 0) { throw "The script no longer reads its table of Linux ISOs as the tests expect; update the test copy." }
    # Move ISOs with Move-Item, which the tests mock; the real moves are tested in LinuxClasses.Tests.ps1
    $script:TestText = $script:Text
    ForEach ($Move in @('$PartialPath,$CustomISOOutputPath', '$CustomISOOutputPath,$CustomISOMovePath')) {
        $Real = '[System.IO.File]::Move(' + $Move + ')'
        If ($script:Text.IndexOf($Real) -lt 0) { throw "The script no longer moves its ISOs as the tests expect; update the test copy." }
        $script:TestText = $script:TestText.Replace($Real, ('Move-Item -LiteralPath ' + $Move.Replace(',', ' -Destination ') + ' -ErrorAction Stop'))
    }
    # Make every copy stop before it uses a Downloads folder outside the TestDrive, so no test, and no mutant of the script, can reach a real one; child processes inherit the variable, and without it the copy always stops
    $Env:OZOTestRoot = [String]$TestDrive
    $Anchor = '        # Determine if the lab folder was given; resolve it to a full path first'
    If ($script:TestText.IndexOf($Anchor) -lt 0) { throw "The script no longer chooses its Downloads folder as the tests expect; update the test copy." }
    $script:TestText = $script:TestText.Replace($Anchor, ('        If ([String]::IsNullOrEmpty($Env:OZOTestRoot) -eq $true -Or $this.downloadsDirectory.StartsWith(($Env:OZOTestRoot + "\"),[System.StringComparison]::OrdinalIgnoreCase) -eq $false) { throw ("OZO TEST GUARD: refused the Downloads folder " + $this.downloadsDirectory) }' + "`r`n" + $Anchor))
    $null = New-Item -Path "Function:\global:Get-OZOTestLinuxTable" -Force -Value { $global:OZOTestLinuxTable }
    Set-Content -LiteralPath $script:ScriptUnderTest -Value (($script:TestText.Replace($Table, 'ForEach ($Definition in (Get-OZOTestLinuxTable)) {') -replace '(?m)^#Requires .*\r?$', '').Replace($Create, 'New-OZODirectoryWithSecurity -LiteralPath $StagingDir -Security (Get-OZOTestStagingSecurity -Path $StagingDir -Requested (New-OZOAdminOnlyDirectorySecurity))')) -Encoding Ascii
    # Keep a second copy for the tests that dot-source it; dot-sourcing the copy that other tests run would define its classes again and mix the two sets
    $script:ClassesUnderTest = Join-Path -Path $Folder -ChildPath "classes.ps1"
    Copy-Item -LiteralPath $script:ScriptUnderTest -Destination $script:ClassesUnderTest
    # Keep a third copy that takes the computer's own drives for network drives, which can't be faked
    $script:NetworkUnderTest = Join-Path -Path $Folder -ChildPath "network.ps1"
    If ($script:Text.IndexOf("[System.IO.DriveType]::Network") -lt 0) { throw "The script no longer looks for network drives as the tests expect; update the test copy." }
    Set-Content -LiteralPath $script:NetworkUnderTest -Value ((Get-Content -LiteralPath $script:ScriptUnderTest -Raw).Replace("[System.IO.DriveType]::Network", "[System.IO.DriveType]::Fixed")) -Encoding Ascii
    # Get-OZOTestStagingSecurity function; records the requested ACL and returns one owned by, and giving full control to, the test account
    $global:OZOTestStaging = [System.Collections.Generic.List[PSCustomObject]]::new()
    $null = New-Item -Path "Function:\global:Get-OZOTestStagingSecurity" -Force -Value {
        Param ([String]$Path, [System.Security.AccessControl.DirectorySecurity]$Requested)
        $Identities = @($Requested.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)
        $global:OZOTestStaging.Add([PSCustomObject]@{ Path = $Path; Owner = $Requested.GetOwner([System.Security.Principal.SecurityIdentifier]).Value; AdminOnly = ($Requested.AreAccessRulesProtected -eq $true -and ($Identities -join ",") -eq "S-1-5-18,S-1-5-32-544") })
        $User = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
        $Security.SetAccessRuleProtection($true, $false)
        $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList $User, "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"))
        $Security
    }
    # Define stubs for commands that aren't installed, so they can be mocked
    $global:OZOTestStubNames = [System.Collections.Generic.List[String]]::new()
    ForEach ($Name in @("New-OZOLogger", "Mount-DiskImage", "Get-DiskImage", "Get-Volume", "Dismount-DiskImage", "Export-WindowsImage", "Get-VM", "Get-VMDvdDrive")) {
        # Determine if the command is unavailable
        If ($null -eq (Get-Command -Name $Name -ErrorAction SilentlyContinue)) {
            $null = New-Item -Path ("Function:\global:" + $Name) -Value ([ScriptBlock]::Create('[CmdletBinding()] Param ($ImagePath, $SourceImagePath, $SourceIndex, $DestinationImagePath, [Switch]$NoDriveLetter, [Parameter(ValueFromPipeline = $true)]$DiskImage) Process { throw "Stub" }')) -Force
            $global:OZOTestStubNames.Add($Name)
        }
    }
    # Make every command that changes the host fail closed unless a test mocks it
    ForEach ($Name in @("Mount-DiskImage", "Dismount-DiskImage", "Export-WindowsImage", "Start-Process", "Move-Item", "Copy-Item", "Unblock-File", "Set-Acl")) {
        Mock -CommandName $Name -MockWith { throw "Unmocked command; the unit tests must never change the host." }
    }
    # The first mock of a command fixes its parameter types, so remove InputObject's type here, or the fake explorer.exe object wouldn't bind in later mocks
    Mock -CommandName Invoke-CimMethod -RemoveParameterType InputObject -MockWith { throw "Unmocked command; the unit tests must never change the host." }
    Mock -CommandName Invoke-CimMethod -ModuleName OZO -RemoveParameterType InputObject -MockWith { throw "Unmocked command; the unit tests must never change the host." }
    # Save the environment variables that the tests point at the TestDrive
    $script:RealEnvironment = @{ USERPROFILE = $Env:USERPROFILE; SystemDrive = $Env:SystemDrive; ProgramFilesX86 = ${Env:ProgramFiles(x86)} }
    # New-TestHost function; creates a fake system drive, user profile, ADK and lab folder under the TestDrive and points the environment at them
    Function New-TestHost {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive and changes process environment variables that AfterEach restores.')]
        [CmdletBinding()]
        Param ([String]$LabFolder = "ozo-lab", [Boolean]$WithOscdimg = $true, [String]$RootSuffix = "")
        # Use a root with a space, so the oscdimg quoting is exercised; append RootSuffix, such as " [1]", to exercise wildcard characters
        $Root = Join-Path -Path $TestDrive -ChildPath ("host " + [Guid]::NewGuid().Guid.Substring(0, 8) + $RootSuffix)
        $Env:SystemDrive = $Root
        $Env:USERPROFILE = Join-Path -Path $Root -ChildPath "Users\tester"
        ${Env:ProgramFiles(x86)} = Join-Path -Path $Root -ChildPath "Program Files (x86)"
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $Env:USERPROFILE -ChildPath "Downloads") -Force
        # Determine if oscdimg should exist
        If ($WithOscdimg -eq $true) {
            $null = New-Item -ItemType File -Path (Join-Path -Path ${Env:ProgramFiles(x86)} -ChildPath "Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe") -Force
        }
        # Determine if a lab folder should exist
        If ([String]::IsNullOrEmpty($LabFolder) -eq $false) {
            $Lab = Join-Path -Path $Root -ChildPath $LabFolder
            ForEach ($Item in @("Builds\Windows Client", "Builds\Windows Server", "WIM\Windows Client", "WIM\Windows Server", "Mount", "ISO")) { $null = New-Item -ItemType Directory -Path (Join-Path -Path $Lab -ChildPath $Item) -Force }
            $null = New-Item -ItemType File -Path (Join-Path -Path $Lab -ChildPath "ISO\microsoft-windows-client-evaluation.iso"), (Join-Path -Path $Lab -ChildPath "ISO\microsoft-windows-server-evaluation.iso") -Force
        }
        return $Root
    }
    # Add-FakeExplorer function; adds a fake File Explorer process; Windows reports its path as "C:\WINDOWS\Explorer.EXE", so the default has the same capitals
    Function Add-FakeExplorer {
        Param ([String]$Sid, $Path = (Join-Path -Path $Env:SystemRoot -ChildPath "Explorer.EXE"), [Int32]$ReturnValue = 0, [Switch]$Throws)
        $global:OZOTestExplorers.Add([PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $Path; OwnerSid = $Sid; ReturnValue = $ReturnValue; Throws = $Throws.IsPresent })
    }
    # Add-FakeProfile function; gives accounts a fake profile folder in a test host, and returns the path of its Downloads folder, which it creates
    Function Add-FakeProfile {
        Param ([String]$Root, [String[]]$Sid)
        $OperatorProfile = Join-Path -Path $Root -ChildPath "Users\operator"
        $OperatorDownloads = Join-Path -Path $OperatorProfile -ChildPath "Downloads"
        $null = [System.IO.Directory]::CreateDirectory($OperatorDownloads)
        ForEach ($Owner in $Sid) { $global:OZOTestProfiles[$Owner] = $OperatorProfile }
        return $OperatorDownloads
    }
    # Get-LogText function; returns every logged message as one string
    Function Get-LogText {
        ($global:OZOTestLog | ForEach-Object { $_.Message }) -join "`n"
    }
    # Get-RuleText function; returns each access rule of a security object as "SID:type:mask:inheritance:propagation", sorted, so a test compares the exact entries
    Function Get-RuleText {
        Param ($Security)
        return [String[]]@($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value + ":" + $_.AccessControlType + ":0x" + ([Int32]$_.FileSystemRights).ToString("X8") + ":" + $_.InheritanceFlags + ":" + $_.PropagationFlags } | Sort-Object)
    }
    # Set the SIDs that SecureISO gives read only: Hyper-V's VMs and Hyper-V's capability SID (D26)
    $script:VMReadSids = @("S-1-5-83-0", "S-1-15-3-1024-2268835264-3721307629-241982045-173645152-1490879176-104643441-2915960892-1612460704")
    # Get-ExpectedRuleText function; returns the exact rules SecureISO gives an ISO for an operator, in Get-RuleText's form: full control (0x001F01FF) for the operator, Administrators and SYSTEM, and read only (0x00120089, FR) for VMReadSids, none inherited or inheritable
    Function Get-ExpectedRuleText {
        Param ([String]$OperatorSid)
        return [String[]]@(@(@($OperatorSid, "S-1-5-32-544", "S-1-5-18") | ForEach-Object { $_ + ":Allow:0x001F01FF:None:None" }) + @($script:VMReadSids | ForEach-Object { $_ + ":Allow:0x00120089:None:None" }) | Sort-Object)
    }
}

AfterAll {
    # Restore the environment and remove the stubs and globals
    $Env:USERPROFILE = $script:RealEnvironment.USERPROFILE
    $Env:SystemDrive = $script:RealEnvironment.SystemDrive
    ${Env:ProgramFiles(x86)} = $script:RealEnvironment.ProgramFilesX86
    Remove-Item -Path "Env:\OZOTestRoot" -ErrorAction SilentlyContinue
    ForEach ($Name in $global:OZOTestStubNames) { Remove-Item -Path ("Function:\global:" + $Name) -ErrorAction SilentlyContinue }
    Remove-Item -Path "Function:\global:Get-OZOTestStagingSecurity", "Function:\global:Get-OZOTestLinuxTable" -ErrorAction SilentlyContinue
    Remove-Variable -Name OZOTestStubNames, OZOTestLog, OZOTestExitCode, OZOTestAttached, OZOTestMountVol, OZOTestMountAcl, OZOTestStaging, OZOTestRoboCopy, OZOTestRoboExit, OZOTestOrder, OZOTestLinuxTable, OZOTestExplorers, OZOTestProfiles -Scope Global -ErrorAction SilentlyContinue
}

Describe "Script file" {
    It "parses without errors" {
        $script:ParseErrors | Should -BeNullOrEmpty
    }
    It "has a help description short enough for the PowerShell Gallery, which refuses one over 4000 characters" {
        $Description = $script:Ast.GetHelpContent().Description
        $Description | Should -Not -BeNullOrEmpty
        $Description.Trim().Length | Should -BeLessThan 4000
    }

    It "has version 1.2.1, its own GUID (the old script keeps 107291d5), the One Zero One author address and the GPL-3.0-only copyright line" {
        $script:Text | Should -Match '(?m)^    \.VERSION 1\.2\.1\r?$'
        $script:Text | Should -Match '\.AUTHOR Andy Lievertz <alievertz@onezeroone\.dev>'
        $script:Text | Should -Match '\.GUID d9101d79-f7b2-4b87-9b79-d9c03f0ddcc8'
        $script:Text | Should -Match ('(?m)^    \.COPYRIGHT ' + [Regex]::Escape('Copyright (C) 2025-2026 Andy Lievertz. Released under the GNU General Public License, version 3 only (GPL-3.0-only).') + '\r?$')
    }
    It "ends .NOTES with the copyright and GPL-3.0-only notice, version 3 only and never 'or later', because a Gallery install has no LICENSE file" {
        $Notes = $script:Ast.GetHelpContent().Notes
        $Notes | Should -Not -BeNullOrEmpty
        # The licence paragraph is the last one, starting at its copyright line
        $Index = $Notes.LastIndexOf("Copyright (C)")
        $Index | Should -BeGreaterThan 0
        $Notice = $Notes.Substring($Index) -replace '\s+', ' '
        $Notice.Trim() | Should -BeExactly 'Copyright (C) 2025-2026 Andy Lievertz. SPDX-License-Identifier: GPL-3.0-only. This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, version 3 only. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See https://www.gnu.org/licenses/gpl-3.0.html for details.'
        $Notice | Should -Not -Match 'or later|any later version|GPL-3\.0-or-later|GPL-2\.0|old-licenses'
    }
    It "says in the README's License section that the script is GPL-3.0-only, with version 3's warranty sections, never 'or later'" {
        $Readme = [System.IO.File]::ReadAllText((Join-Path -Path $PSScriptRoot -ChildPath "..\..\README.md"))
        # Should -Match doesn't set $Matches here, so match with .NET
        $Match = [Regex]::Match($Readme, '(?ms)^## License\r?\n(.*?)^## ')
        $Match.Success | Should -BeTrue
        $Section = $Match.Groups[1].Value
        $Section | Should -Match '(?m)^Copyright \(C\) 2025-2026 Andy Lievertz\.\r?$'
        $Section | Should -Match ([Regex]::Escape('released under the [GNU General Public License, version 3 only (GPL-3.0-only)](LICENSE)'))
        $Section | Should -Match 'see sections 15 and 16 of the licence'
        $Section | Should -Not -Match 'or later|any later version|GPL-3\.0-or-later|GPL-2\.0-only\)\]|sections 11 and 12'
    }
    It "has a LICENSE file that is the unmodified GNU General Public License, version 3 (gnu.org's gpl-3.0.txt)" {
        $License = [System.IO.File]::ReadAllText((Join-Path -Path $PSScriptRoot -ChildPath "..\..\LICENSE")).Replace("`r`n", "`n")
        $License | Should -Match '\A\s*GNU GENERAL PUBLIC LICENSE\n\s*Version 3, 29 June 2007\n'
        # SHA-256 of https://www.gnu.org/licenses/gpl-3.0.txt with LF line endings; the checkout has CRLF (.gitattributes)
        $Sha = [System.Security.Cryptography.SHA256]::Create()
        $Hash = -join @($Sha.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($License)) | ForEach-Object { $_.ToString("x2") })
        $Sha.Dispose()
        $Hash | Should -Be "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986"
    }
    It "requires elevation, Windows PowerShell 5.1, and exactly OZO <Pin.OZO.Exact>, OZOLogger <Pin.OZOLogger.Exact> and OZOFiles <Pin.OZOFiles.Exact>, in that order, so OZOFiles' own minimum for OZOLogger is met by the exact one (1.2.1)" -ForEach @(@{ Pin = $Pin }) {
        $Requirements = $script:Ast.ScriptRequirements
        $Requirements.IsElevationRequired | Should -BeTrue
        $Requirements.RequiredPSVersion | Should -Be ([Version]"5.1")
        @($Requirements.RequiredModules | ForEach-Object { $_.Name + " " + $_.RequiredVersion }) | Should -Be @(("OZO " + $Pin.OZO.Exact), ("OZOLogger " + $Pin.OZOLogger.Exact), ("OZOFiles " + $Pin.OZOFiles.Exact))
        # RequiredVersion alone: a minimum, a maximum or a GUID would change what is accepted
        @($Requirements.RequiredModules | Where-Object { $null -ne $_.Version -or $null -ne $_.MaximumVersion -or $null -ne $_.Guid }).Count | Should -Be 0
        # The whole line, which Publish-Script reads for the PowerShell Gallery's dependencies; the script has no .REQUIREDMODULES
        (Get-Content -LiteralPath $script:ScriptPath)[1] | Should -BeExactly ('#Requires -Modules @{ModuleName="OZO";RequiredVersion="' + $Pin.OZO.Exact + '"},@{ModuleName="OZOLogger";RequiredVersion="' + $Pin.OZOLogger.Exact + '"},@{ModuleName="OZOFiles";RequiredVersion="' + $Pin.OZOFiles.Exact + '"}')
        $script:Text | Should -Not -Match '\.REQUIREDMODULES'
    }
    It "names in .NOTES exactly the module versions that #Requires asks for, and never says 'or later' of a module (1.2.1)" -ForEach @(@{ Pin = $Pin }) {
        $Notes = $script:Ast.GetHelpContent().Notes -replace '\s+', ' '
        $Notes | Should -Match ([Regex]::Escape('It requires exactly version ' + $Pin.OZO.Exact + ' of the OZO module, version ' + $Pin.OZOLogger.Exact + ' of the OZOLogger module and version ' + $Pin.OZOFiles.Exact + ' of the OZOFiles module, and refuses to start with any other version, even a newer one'))
        $Notes | Should -Not -Match 'module[^.]*or later'
        # Every x.y.z version beside a module's name in .NOTES is one that #Requires asks for
        ForEach ($Module in $script:Ast.ScriptRequirements.RequiredModules) {
            $Notes | Should -Match ("version " + [Regex]::Escape([String]$Module.RequiredVersion) + " of the " + $Module.Name + " module")
        }
    }
    It "has no trailing whitespace" {
        @(Get-Content -LiteralPath $script:ScriptPath | Where-Object { $_ -match '[ \t]+$' }).Count | Should -Be 0
    }
    It "names the lab folder parameter -LabPath, keeps the aliases -OZOLabDir and -OZOADLabDir, and defaults to ozo-lab" {
        $Parameter = $script:Ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "LabPath" }
        $Parameter.DefaultValue.Extent.Text | Should -Be '(Join-Path -Path $Env:SystemDrive -ChildPath "ozo-lab")'
        (Get-Command -Name $script:ScriptUnderTest).Parameters["LabPath"].Aliases | Should -Be @("OZOLabDir", "OZOADLabDir")
    }
}

Describe "ozo-lab-customize-isos" {
    BeforeEach {
        # Reset the log and the oscdimg exit code, and mock every command the script calls
        $global:OZOTestLog = [System.Collections.Generic.List[PSCustomObject]]::new()
        $global:OZOTestExitCode = 0
        Mock -CommandName New-OZOLogger -MockWith {
            $Logger = [PSCustomObject]@{}
            $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ([String]$Message, [String]$Level) $global:OZOTestLog.Add([PSCustomObject]@{ Level = $Level; Message = $Message }) }
            $Logger
        }
        # Track which images are attached, so Get-DiskImage reports what Mount-DiskImage and Dismount-DiskImage did
        $global:OZOTestAttached = @{}
        Mock -CommandName Mount-DiskImage -MockWith { $global:OZOTestAttached[[String]$ImagePath] = $true }
        # Return a client-only CIM instance, so it binds to Get-Volume's typed pipeline parameter as the real object does
        Mock -CommandName Get-DiskImage -MockWith { New-CimInstance -ClassName MSFT_DiskImage -Namespace root/Microsoft/Windows/Storage -ClientOnly -Property @{ ImagePath = [String]$ImagePath; Attached = ($global:OZOTestAttached[[String]$ImagePath] -eq $true) } }
        # Return a volume without a drive letter, named by its volume GUID path, as an ISO mounted with -NoDriveLetter is
        Mock -CommandName Get-Volume -MockWith { [PSCustomObject]@{ DriveLetter = $null; Path = '\\?\Volume{00000000-0000-0000-0000-000000000001}\' } }
        # Record the order of the copies: robocopy (the operator's files) and Copy-Item (the ISO's files)
        $global:OZOTestOrder = [System.Collections.Generic.List[String]]::new()
        Mock -CommandName Copy-Item -MockWith { $global:OZOTestOrder.Add("Copy-Item " + "$Destination") }
        Mock -CommandName Dismount-DiskImage -MockWith { $global:OZOTestAttached[[String]$ImagePath] = $false }
        Mock -CommandName Move-Item -MockWith { }
        Mock -CommandName Export-WindowsImage -MockWith { }
        Mock -CommandName Unblock-File -MockWith { }
        Mock -CommandName Start-Process -MockWith { [PSCustomObject]@{ ExitCode = $global:OZOTestExitCode } }
        # Fake oscdimg: writes the ISO, as a successful run does
        Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\oscdimg.exe" } -MockWith {
            If ("$ArgumentList" -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }
            [PSCustomObject]@{ ExitCode = $global:OZOTestExitCode }
        }
        # Get-Acl reads the real ACL, except for the staging folder below; a filtered mock has no fallback in Pester 6, and the module-qualified name bypasses the mock
        Mock -CommandName Get-Acl -MockWith {
            # Read the real ACL through .NET, so the mock never calls itself: DirectoryInfo.GetAccessControl on .NET Framework, FileSystemAclExtensions on .NET 6 and later
            $Info = New-Object -TypeName System.IO.DirectoryInfo -ArgumentList ([String]$LiteralPath)
            If ($null -ne $Info.GetType().GetMethod("GetAccessControl", [Type[]]@())) { return $Info.GetAccessControl() }
            return ("System.IO.FileSystemAclExtensions" -as [Type])::GetAccessControl($Info)
        }
        # The staging folder reads as admin-only, as the script asked for; the test account's real ACL can't be
        $global:OZOTestStaging.Clear()
        Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -like "*.staging" } -MockWith {
            $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
            $Security.SetOwner((New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"))
            $Security.SetAccessRuleProtection($true, $false)
            ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
            $Security
        }
        # Set-Acl only records; no test changes a real ACL
        Mock -CommandName Set-Acl -MockWith { }
        # Fake the desktop account's lookup from the lists of File Explorer processes and profile folders, in the OZO module's scope, where Get-OZODesktopUserSid and Get-OZOUserDownloadsPath call CIM; both are empty by default, so the running account's Downloads folder is used. Any request but the module's own three throws
        $global:OZOTestExplorers = [System.Collections.Generic.List[PSCustomObject]]::new()
        $global:OZOTestProfiles = @{}
        Mock -CommandName Get-CimInstance -ModuleName OZO -MockWith {
            $Asked = [String]$PesterBoundParameters.ClassName + ": " + [String]$PesterBoundParameters.Filter
            If ($Asked -ceq ("Win32_Process: Name='explorer.exe' AND SessionId=" + [System.Diagnostics.Process]::GetCurrentProcess().SessionId)) { return $global:OZOTestExplorers.ToArray() }
            If ($Asked -cnotmatch "\AWin32_UserProfile: SID='(S-1-[0-9-]+)'\z") { throw ("The fake Get-CimInstance doesn't know " + $Asked) }
            If ($global:OZOTestProfiles.ContainsKey($Matches[1]) -eq $true) { [PSCustomObject]@{ LocalPath = $global:OZOTestProfiles[$Matches[1]] } }
        }
        Mock -CommandName Invoke-CimMethod -ModuleName OZO -RemoveParameterType InputObject -MockWith {
            If ($PesterBoundParameters.MethodName -cne "GetOwnerSid") { throw ("The fake Invoke-CimMethod refused " + $PesterBoundParameters.MethodName) }
            # As the real Invoke-CimMethod does, return nothing under -WhatIf unless it is turned off for this call
            If ($WhatIfPreference -eq $true -and $PesterBoundParameters.WhatIf -ne $false) { return }
            If ($PesterBoundParameters.InputObject.Throws -eq $true) { throw "Injected owner failure" }
            [PSCustomObject]@{ ReturnValue = $PesterBoundParameters.InputObject.ReturnValue; Sid = $PesterBoundParameters.InputObject.OwnerSid }
        }
        # Fake robocopy: copies the build folder into the staging folder, skipping reparse points as /XJ does, and records the call and order
        $global:OZOTestRoboCopy = [System.Collections.Generic.List[String]]::new()
        $global:OZOTestRoboExit = 1
        Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\Robocopy.exe" } -MockWith {
            $global:OZOTestRoboCopy.Add("$ArgumentList")
            $global:OZOTestOrder.Add("robocopy")
            If ("$ArgumentList" -match '^"(.+?)" "(.+?)" ') {
                $From = $Matches[1]; $To = $Matches[2]
                $null = [System.IO.Directory]::CreateDirectory($To)
                $Pending = [System.Collections.Generic.Queue[String]]::new(); $Pending.Enqueue($From)
                While ($Pending.Count -gt 0) {
                    $Folder = $Pending.Dequeue()
                    ForEach ($Item in @(Get-ChildItem -LiteralPath $Folder -Force)) {
                        If (($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                        $Target = $To + $Item.FullName.Substring($From.Length)
                        If ($Item.PSIsContainer) { $null = [System.IO.Directory]::CreateDirectory($Target); $Pending.Enqueue($Item.FullName) } Else { [System.IO.File]::Copy($Item.FullName, $Target, $true) }
                    }
                }
            }
            [PSCustomObject]@{ ExitCode = $global:OZOTestRoboExit }
        }
        # Fake mountvol: attaching puts a file in the mount point folder, as the volume's contents appear there; /D removes the mount point and leaves an empty ordinary folder; each call and the folder's permissions are recorded
        $global:OZOTestMountVol = [System.Collections.Generic.List[String]]::new()
        $global:OZOTestMountAcl = [System.Collections.Generic.List[Object]]::new()
        Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\mountvol.exe" } -MockWith {
            $global:OZOTestMountVol.Add("$ArgumentList")
            If ("$ArgumentList" -match '^"(.+)" (\S+)$') {
                $Folder = $Matches[1]
                If ($Matches[2] -eq "/D") {
                    If (([System.IO.File]::GetAttributes($Folder) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                        [System.IO.Directory]::Delete($Folder)
                        $null = New-Item -ItemType Directory -Path $Folder
                    } Else {
                        Get-ChildItem -LiteralPath $Folder -Force | ForEach-Object { [System.IO.File]::Delete($_.FullName) }
                    }
                } Else {
                    $global:OZOTestMountAcl.Add((Get-Acl -LiteralPath $Folder))
                    [System.IO.File]::WriteAllText((Join-Path -Path $Folder -ChildPath "setup.exe"), "fake")
                }
            }
            [PSCustomObject]@{ ExitCode = 0 }
        }
    }
    AfterEach {
        $Env:USERPROFILE = $script:RealEnvironment.USERPROFILE
        $Env:SystemDrive = $script:RealEnvironment.SystemDrive
        ${Env:ProgramFiles(x86)} = $script:RealEnvironment.ProgramFilesX86
    }

    Describe "Lab folder" {
        It "uses ozo-lab by default when it exists" {
            $Root = New-TestHost -LabFolder "ozo-lab"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $Root -ChildPath "ozo-ad-lab")
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Mount-DiskImage -Times 1 -Exactly -ParameterFilter { $ImagePath -eq (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso") }
            Get-LogText | Should -Not -Match "earlier version"
        }
        It "falls back to ozo-ad-lab, and logs it, when only that folder exists" {
            $Root = New-TestHost -LabFolder "ozo-ad-lab"
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Mount-DiskImage -Times 1 -Exactly -ParameterFilter { $ImagePath -eq (Join-Path -Path $Root -ChildPath "ozo-ad-lab\ISO\microsoft-windows-server-evaluation.iso") }
            Get-LogText | Should -Match ([Regex]::Escape("Using " + (Join-Path -Path $Root -ChildPath "ozo-ad-lab") + " from an earlier version of the lab"))
        }
        It "uses an explicit folder exactly, without the fallback, through -<_>" -ForEach @("LabPath", "OZOLabDir", "OZOADLabDir") {
            $Root = New-TestHost -LabFolder "ozo-ad-lab"
            $Missing = Join-Path -Path $Root -ChildPath "elsewhere"
            $Arguments = @{}
            $Arguments[$_] = $Missing
            & $script:ScriptUnderTest -AD @Arguments
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Get-LogText | Should -Match ([Regex]::Escape((Join-Path -Path $Missing -ChildPath "ISO\microsoft-windows-client-evaluation.iso") + " does not exist"))
        }
        It "uses even the default folder exactly when it is given through -<_>, though only the earlier folder exists" -ForEach @("LabPath", "OZOLabDir", "OZOADLabDir") {
            $Root = New-TestHost -LabFolder "ozo-ad-lab"
            $Arguments = @{}
            $Arguments[$_] = Join-Path -Path $Root -ChildPath "ozo-lab"
            & $script:ScriptUnderTest -AD @Arguments
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Get-LogText | Should -Not -Match "earlier version"
            Get-LogText | Should -Match ([Regex]::Escape((Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso") + " does not exist"))
        }
        It "regression: resolves the lab folder given as <Given> to a full path, from PowerShell's location, for every command and program" -ForEach @(
            @{ Given = "ozo-lab"; From = "." }
            @{ Given = ".\ozo-lab\"; From = "." }
            @{ Given = "..\ozo-lab"; From = "Users" }
            @{ Given = "OZOTestLab:\ozo-lab"; From = "." }
        ) {
            $Root = New-TestHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            # The process's folder differs from PowerShell's location, as it does after any Set-Location
            [Environment]::CurrentDirectory | Should -Not -Be $Root
            $null = New-PSDrive -Name OZOTestLab -PSProvider FileSystem -Root $Root -Scope Global
            Push-Location -LiteralPath (Join-Path -Path $Root -ChildPath $From)
            $global:LASTEXITCODE = -1
            Try { & $script:ScriptUnderTest -AD -LabPath $Given } Finally { Pop-Location; Remove-PSDrive -Name OZOTestLab -Scope Global }
            $global:LASTEXITCODE | Should -Be 0
            Should -Invoke -CommandName Mount-DiskImage -Times 1 -Exactly -ParameterFilter { $ImagePath -eq (Join-Path -Path $Lab -ChildPath "ISO\microsoft-windows-client-evaluation.iso") }
            Should -Invoke -CommandName Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" -and "$ArgumentList".EndsWith('"' + (Join-Path -Path $Lab -ChildPath "Mount\OZO-AD-Lab-Windows-Client.partial.iso") + '"') }
            @($global:OZOTestStaging | Where-Object { $_.Path -notlike ($Lab + "\Mount\*") }).Count | Should -Be 0
            $global:OZOTestStaging.Count | Should -Be 2
        }
        It "regression: checks who can change the lab folder given as a relative path by its full path" {
            $Root = New-TestHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $global:OZOTestAclPaths = [System.Collections.Generic.List[String]]::new()
            Mock -CommandName Get-Acl -MockWith {
                $global:OZOTestAclPaths.Add("$LiteralPath")
                If ([System.IO.File]::Exists("$LiteralPath") -eq $true) { return (New-Object -TypeName System.Security.AccessControl.FileSecurity -ArgumentList "$LiteralPath", "Access") }
                New-Object -TypeName System.Security.AccessControl.DirectorySecurity -ArgumentList "$LiteralPath", "Access"
            }
            # A kept ISO makes the script check its own folders too
            [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath "ISO\OZO-AD-Lab-Windows-Client.iso"), "kept")
            Push-Location -LiteralPath $Root
            Try { & $script:ScriptUnderTest -AD -LabPath "ozo-lab" } Finally { Pop-Location }
            $Paths = @($global:OZOTestAclPaths | Select-Object -Unique)
            Remove-Variable -Name OZOTestAclPaths -Scope Global
            $Paths | Should -Contain $Lab
            $Paths | Should -Contain (Join-Path -Path $Lab -ChildPath "ISO")
            @($Paths | Where-Object { [System.IO.Path]::IsPathRooted($_) -eq $false }).Count | Should -Be 0
        }
        It "regression: names the full path of a relative lab folder that doesn't exist, builds nothing and exits with 1" {
            $Root = New-TestHost
            $global:LASTEXITCODE = -1
            Push-Location -LiteralPath $Root
            Try { & $script:ScriptUnderTest -AD -LabPath "missing" } Finally { Pop-Location }
            $global:LASTEXITCODE | Should -Be 1
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Get-LogText | Should -Match ([Regex]::Escape((Join-Path -Path $Root -ChildPath "missing\ISO\microsoft-windows-client-evaluation.iso") + " does not exist"))
            Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "missing") | Should -BeFalse
        }
        It "regression: refuses a lab folder that is <Case>, builds nothing and exits with 1" -ForEach @(
            @{ Case = "empty"; Given = "" }
            @{ Case = "blank"; Given = "  " }
            @{ Case = "on a drive that doesn't exist"; Given = "OZONoSuchDrive:\ozo-lab" }
            @{ Case = "in the registry"; Given = "HKCU:\ozo-lab" }
        ) {
            # A working lab folder in the current location must not be used instead
            $Root = New-TestHost
            $global:LASTEXITCODE = -1
            Push-Location -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab")
            Try { & $script:ScriptUnderTest -AD -LabPath $Given } Finally { Pop-Location }
            $global:LASTEXITCODE | Should -Be 1
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -Be ("The lab folder '" + $Given + "', given with -LabPath, can't be used, because it isn't the path of a folder on a drive that exists. No ISO was built.")
            $global:OZOTestStaging.Count | Should -Be 0
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
        It "regression: refuses a lab folder that is <Case>, builds nothing and exits with 1" -ForEach @(
            @{ Case = "on the network"; Given = "\\ozo-no-such-host\share\ozo-lab" }
            @{ Case = "on the network, with forward slashes"; Given = "//ozo-no-such-host/share/ozo-lab" }
            @{ Case = "on the network, with its provider"; Given = "Microsoft.PowerShell.Core\FileSystem::\\ozo-no-such-host\share\ozo-lab" }
        ) {
            $null = New-TestHost
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD -LabPath $Given
            $global:LASTEXITCODE | Should -Be 1
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -Be ("The lab folder '" + $Given + "', given with -LabPath, can't be used, because it must be on this computer, not on the network. No ISO was built.")
            # Nothing looked at it
            Should -Invoke -CommandName Get-Acl -Times 0 -Exactly
        }
        It "regression: refuses a lab folder on a network drive, given as <Case>, builds nothing and exits with 1" -ForEach @(
            @{ Case = "its full path"; Relative = $false }
            @{ Case = "a relative path"; Relative = $true }
        ) {
            $Root = New-TestHost
            [String] $Given = Join-Path -Path $Root -ChildPath "ozo-lab"
            If ($Relative -eq $true) { $Given = "ozo-lab" }
            $global:LASTEXITCODE = -1
            Push-Location -LiteralPath $Root
            Try { & $script:NetworkUnderTest -AD -LabPath $Given } Finally { Pop-Location }
            $global:LASTEXITCODE | Should -Be 1
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -Be ("The lab folder '" + $Given + "', given with -LabPath, can't be used, because it must be on this computer, not on the network. No ISO was built.")
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
        It "builds from the old folder names, Builds\Client and Builds\Server, when the new ones don't exist" -ForEach @("ozo-ad-lab", "ozo-lab") {
            $Root = New-TestHost -LabFolder $_
            $Builds = Join-Path -Path $Root -ChildPath ($_ + "\Builds")
            Rename-Item -LiteralPath (Join-Path -Path $Builds -ChildPath "Windows Client") -NewName "Client"
            Rename-Item -LiteralPath (Join-Path -Path $Builds -ChildPath "Windows Server") -NewName "Server"
            & $script:ScriptUnderTest -AD
            # One copy from each old folder; the closing quote pins the whole folder name
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Client"" *") }).Count | Should -Be 1
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Server"" *") }).Count | Should -Be 1
            Should -Invoke -CommandName Mount-DiskImage -Times 2 -Exactly
        }
        It "prefers the new folder names when both exist" {
            $Root = New-TestHost
            $Builds = Join-Path -Path $Root -ChildPath "ozo-lab\Builds"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $Builds -ChildPath "Client"), (Join-Path -Path $Builds -ChildPath "Server")
            & $script:ScriptUnderTest -AD
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Windows Client"" *") }).Count | Should -Be 1
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Windows Server"" *") }).Count | Should -Be 1
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Client"" *") -or $_ -like ("*" + $Builds + "\Server"" *") }).Count | Should -Be 0
        }
        It "reports the missing ozo-lab folder when neither folder exists" {
            $Root = New-TestHost -LabFolder ""
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Get-LogText | Should -Match ([Regex]::Escape((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client") + " does not exist"))
        }
    }

    Describe "WhatIf" {
        It "builds nothing and says so for both Windows ISOs" {
            $null = New-TestHost
            & $script:ScriptUnderTest -AD -WhatIf
            ForEach ($Command in @("Mount-DiskImage", "Copy-Item", "Move-Item", "Export-WindowsImage", "Start-Process", "Unblock-File")) {
                Should -Invoke -CommandName $Command -Times 0 -Exactly
            }
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: not built"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: not built"
        }
    }

    Describe "oscdimg" {
        It "quotes every path, so paths with spaces work" {
            $Root = New-TestHost
            & $script:ScriptUnderTest -AD
            $Build = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging"
            $Expected = '-u2 -udfver102 -t -lOZO-AD-Lab-Windows-Client -b"' + (Join-Path -Path $Build -ChildPath "efi\microsoft\boot\efisys.bin") + '" "' + $Build + '" "' + (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.partial.iso") + '"'
            Should -Invoke -CommandName Start-Process -Times 1 -Exactly -ParameterFilter { "$ArgumentList" -eq $Expected -and $Wait.IsPresent -and $PassThru.IsPresent }
        }
        It "moves each ISO to Downloads when oscdimg succeeds" {
            $Root = New-TestHost
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Server.iso") }
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            # Without -Force, so the move fails rather than replace a file that appeared in Downloads (PaulBlart F1)
            Should -Invoke -CommandName Move-Item -Times 2 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" -and -not $Force }
        }
        It "regression: reports a nonzero oscdimg exit code and doesn't move the ISO" {
            $null = New-TestHost
            $global:OZOTestExitCode = 5
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "oscdimg failed with exit code 5"
            $global:LASTEXITCODE | Should -Be 1
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*Downloads*" }
        }
        It "reports a missing oscdimg and builds nothing" {
            $null = New-TestHost -WithOscdimg $false
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "oscdimg.exe not found"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
    }

    Describe "Defect fixes since 1.0.1 of the earlier script" {
        It "regression: dismounts the source ISO when a step after mounting fails" {
            $null = New-TestHost
            Mock -CommandName Get-Volume -MockWith { Write-Error -Message "Injected volume failure" }
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Mount-DiskImage -Times 2 -Exactly
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Get-LogText | Should -Match "Failed to mount"
        }
        It "dismounts each source ISO exactly once when a step after copying fails, reports the export failure and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Export-WindowsImage -MockWith { Write-Error -Message "Injected export failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to export Index 1 from .*Injected export failure"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Failed to export Index 2 from .*Injected export failure"
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "dismounts the source ISO when copying its contents fails" {
            $null = New-TestHost
            Mock -CommandName Copy-Item -MockWith { Write-Error -Message "Injected copy failure" }
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly
        }
        It "regression: never appends to an install.wim copied from the build folder, and leaves the operator's file alone" {
            $Root = New-TestHost
            # Move-Item is mocked, so a file planted here stays where the export would write
            $Existing = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client\sources\install.wim"
            $null = New-Item -ItemType Directory -Path (Split-Path -Path $Existing -Parent) -Force
            Set-Content -LiteralPath $Existing -Value "not ours"
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly -ParameterFilter { $DestinationImagePath -like "*OZO-AD-Lab-Windows-Client.staging\sources\install.wim" }
            Should -Invoke -CommandName Export-WindowsImage -Times 1 -Exactly
            Get-Content -LiteralPath $Existing | Should -Be "not ours"
            Get-LogText | Should -Match "would append to it"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: exits with <ExitCode> when <Case>" -ForEach @(
            @{ Case = "both ISOs are built"; Setup = { $null = New-TestHost }; Arguments = @{}; ExitCode = 0 }
            @{ Case = "-WhatIf is used"; Setup = { $null = New-TestHost }; Arguments = @{ WhatIf = $true }; ExitCode = 0 }
            @{ Case = "the lab folder is missing"; Setup = { $null = New-TestHost -LabFolder "" }; Arguments = @{}; ExitCode = 1 }
            @{ Case = "oscdimg is missing"; Setup = { $null = New-TestHost -WithOscdimg $false }; Arguments = @{}; ExitCode = 1 }
            @{ Case = "mounting fails"; Setup = { $null = New-TestHost; Mock -CommandName Mount-DiskImage -MockWith { Write-Error -Message "Injected mount failure" } }; Arguments = @{}; ExitCode = 1 }
        ) {
            . $Setup
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD @Arguments
            $global:LASTEXITCODE | Should -Be $ExitCode
        }
        It "regression: skips a custom ISO that already exists in the Downloads folder, says so, and exits with 0 (D6)" {
            $Root = New-TestHost
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            Set-Content -LiteralPath $Existing -Value "earlier run"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Skipped, because " + $Existing + " already exists"))
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Get-Content -LiteralPath $Existing | Should -Be "earlier run"
        }
        It "regression: fails, doesn't skip, an ISO when <Case> has its name in Downloads, says what to do, and exits with 1" -ForEach @(
            @{ Case = "a folder"; Link = $false; Target = ""; Message = "is a folder, not an ISO; move, rename or delete the folder and run this script again" }
            @{ Case = "a junction"; Link = $true; Target = "elsewhere"; Message = "is a junction or symbolic link to a folder, not an ISO; rename or delete the link and run this script again" }
            @{ Case = "a junction to a folder that is gone"; Link = $true; Target = "gone"; Message = "is a junction or symbolic link to a folder, not an ISO; rename or delete the link and run this script again" }
        ) {
            $Root = New-TestHost
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            # Determine if it is a link
            If ($Link -eq $true) {
                $TargetPath = Join-Path -Path $Root -ChildPath $Target
                $null = New-Item -ItemType Directory -Path $TargetPath
                $null = New-Item -ItemType Junction -Path $Existing -Target $TargetPath
                If ($Target -eq "gone") { [System.IO.Directory]::Delete($TargetPath) }
            } Else {
                $null = New-Item -ItemType Directory -Path $Existing
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 1
            $Results = @($global:OZOTestLog | Where-Object { $_.Message -like "OZO-AD-Lab-Windows-Client results:*" })
            $Results.Count | Should -Be 1
            $Results[0].Level | Should -Be "Error"
            $Results[0].Message | Should -Be ("OZO-AD-Lab-Windows-Client results: Not built or saved, because " + $Existing + " " + $Message)
            # It is neither built nor touched, and the other ISO is still built
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Existing }
            [System.IO.File]::GetAttributes($Existing) -band [System.IO.FileAttributes]::Directory | Should -Not -Be 0
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            [System.IO.Directory]::Delete($Existing)
        }
        It "regression: exits with 0 on a rerun after both ISOs were built (D6)" {
            $Root = New-TestHost
            ForEach ($Name in @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")) { Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Name)) -Value "earlier run" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
        It "regression: unblocks each custom ISO it finds in Downloads before reporting it skipped" {
            $Root = New-TestHost
            ForEach ($Name in @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")) { Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Name)) -Value "earlier run" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            ForEach ($Name in @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")) {
                $Expected = Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Name)
                Should -Invoke -CommandName Unblock-File -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $Expected }
            }
            Should -Invoke -CommandName Unblock-File -Times 2 -Exactly
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Skipped"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Skipped"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "regression: warns about a custom ISO in Downloads that is marked as downloaded, before unblocking it, and still skips it and exits with 0" {
            $Root = New-TestHost -RootSuffix " [1]"
            $Downloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
            $Marked = Join-Path -Path $Downloads -ChildPath "OZO-AD-Lab-Windows-Client.iso"
            ForEach ($Name in @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")) { Set-Content -LiteralPath (Join-Path -Path $Downloads -ChildPath $Name) -Value "earlier run" }
            Set-Content -LiteralPath $Marked -Stream "Zone.Identifier" -Value "[ZoneTransfer]`r`nZoneId=3"
            # Really unblock it, so a check that came after would find no mark
            Mock -CommandName Unblock-File -ParameterFilter { $LiteralPath -eq $Marked } -MockWith { Remove-Item -LiteralPath $LiteralPath -Stream "Zone.Identifier" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            $Found = @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" -and $_.Message -like "OZO-AD-Lab-*" })
            $Found.Count | Should -Be 1
            $Found[0].Message | Should -Be ("OZO-AD-Lab-Windows-Client: " + $Marked + " already exists and is marked as downloaded from the internet or another computer. This run didn't build or check it, so use it only if you trust where it came from")
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Skipped"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Skipped"
            # The mark is gone, so the next run doesn't warn
            $global:OZOTestLog.Clear()
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Not -Match "marked as downloaded"
        }
        It "regression: reports a failed unblock of a custom ISO found in Downloads instead of skipping it, with the exact Unblock-File command, and exits with 1" {
            # A path with a single quote and wildcard characters checks that the command quotes it correctly
            $Root = New-TestHost -RootSuffix " O'Brien [1]"
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            Set-Content -LiteralPath $Existing -Value "earlier run"
            Mock -CommandName Unblock-File -MockWith { Write-Error -Message "Injected unblock failure" } -ParameterFilter { $LiteralPath -eq $Existing }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Failed to unblock " + $Existing + ", which already exists from an earlier run, with error ") + ".*Injected unblock failure" + [Regex]::Escape("; run Unblock-File -LiteralPath '" + $Existing.Replace("'", "''") + "', or move or delete it and run this script again"))
            Get-LogText | Should -Not -Match "OZO-AD-Lab-Windows-Client results: Skipped"
            # The failure doesn't trigger a build over the existing file, and the server ISO is still built
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            Get-Content -LiteralPath $Existing | Should -Be "earlier run"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "still exits with 1 when one ISO is skipped and the other can't be built" {
            $Root = New-TestHost -WithOscdimg $false
            Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso") -Value "earlier run"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 1
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Skipped"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: .*oscdimg.exe not found"
        }
        It "regression: builds both ISOs when every path contains the wildcard characters [ and ], and passes the ISO to Move-Item literally" {
            # Test-Path -Path would read [1] as a character class, so the lab, ADK and source paths would look missing
            $Root = New-TestHost -RootSuffix " [1]"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Not -Match "does not exist|not found"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-AD-Lab-Windows-Client.iso") -and $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso") }
            $global:LASTEXITCODE | Should -Be 0
        }
        It "still loads its classes without building anything when dot-sourced" {
            $null = New-TestHost
            $Loaded = & {
                . $script:ClassesUnderTest
                [Main] -as [Type]
                [OzoISO] -as [Type]
            }
            @($Loaded | Where-Object { $null -ne $_ }).Count | Should -Be 2
            Should -Invoke -CommandName New-OZOLogger -Times 0 -Exactly
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
    }

    Describe "Image export" {
        It "exports index <Index> of <Lab>'s evaluation WIM back into the staging folder's sources\install.wim, not into Builds" -ForEach @(
            @{ Lab = "Client"; Index = 1; WIMFolder = "Windows Client" }
            @{ Lab = "Server"; Index = 2; WIMFolder = "Windows Server" }
        ) {
            $Root = New-TestHost
            $Source = Join-Path -Path $Root -ChildPath ("ozo-lab\WIM\" + $WIMFolder + "\install.wim")
            $Destination = Join-Path -Path $Root -ChildPath ("ozo-lab\Mount\OZO-AD-Lab-Windows-" + $Lab + ".staging\sources\install.wim")
            & $script:ScriptUnderTest -AD
            Should -Invoke -CommandName Export-WindowsImage -Times 2 -Exactly
            Should -Invoke -CommandName Export-WindowsImage -Times 1 -Exactly -ParameterFilter { $SourceIndex -eq $Index -and $SourceImagePath -eq $Source -and $DestinationImagePath -eq $Destination }
        }
    }

    Describe "Mount folder (D8)" {
        It "regression: mounts each evaluation ISO without a drive letter at a folder in Mount named after it, copies from there, and removes the mount point and its folder before dismounting" {
            $Root = New-TestHost
            & $script:ScriptUnderTest -AD
            ForEach ($Name in @("microsoft-windows-client-evaluation", "microsoft-windows-server-evaluation")) {
                $ISO = Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Name + ".iso")
                $MountPoint = Join-Path -Path $Root -ChildPath ("ozo-lab\Mount\" + $Name)
                Should -Invoke -CommandName Mount-DiskImage -Times 1 -Exactly -ParameterFilter { $ImagePath -eq $ISO -and $NoDriveLetter.IsPresent }
                # The volume is attached, then detached, at the folder, quoted and without a trailing backslash
                $global:OZOTestMountVol | Should -Contain ('"' + $MountPoint + '" \\?\Volume{00000000-0000-0000-0000-000000000001}\')
                $global:OZOTestMountVol | Should -Contain ('"' + $MountPoint + '" /D')
                Should -Invoke -CommandName Copy-Item -Times 1 -Exactly -ParameterFilter { @($LiteralPath) -contains (Join-Path -Path $MountPoint -ChildPath "setup.exe") -and $Recurse.IsPresent }
                Test-Path -LiteralPath $MountPoint | Should -BeFalse
            }
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { -not $NoDriveLetter.IsPresent }
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            # The Mount folder itself stays, and only the client and server mount points were used
            Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -PathType Container | Should -BeTrue
            $global:OZOTestMountVol.Count | Should -Be 4
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
        }
        It "creates the mount point folder with only inherited permissions, so it keeps Mount's admin-only access" {
            $null = New-TestHost
            & $script:ScriptUnderTest -AD
            $global:OZOTestMountAcl.Count | Should -Be 2
            ForEach ($Acl in $global:OZOTestMountAcl) {
                $Acl.AreAccessRulesProtected | Should -BeFalse
                @($Acl.Access | Where-Object { $_.IsInherited -eq $false }).Count | Should -Be 0
            }
        }
        It "removes the mount point and dismounts when copying fails, and leaves Mount empty" {
            $Root = New-TestHost
            Mock -CommandName Copy-Item -MockWith { Write-Error -Message "Injected copy failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            @($global:OZOTestMountVol | Where-Object { $_ -like "* /D" }).Count | Should -Be 2
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to copy source ISO with error .*Injected copy failure"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Failed to copy source ISO with error .*Injected copy failure"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "says that the source ISO is empty when it can't be copied for that reason" {
            $Root = New-TestHost
            # Attach nothing: the mount point folder stays empty, as an empty volume's would
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\mountvol.exe" } -MockWith { [PSCustomObject]@{ ExitCode = 0 } }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Failed to copy source ISO with error " + (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation") + " is empty"))
            $global:LASTEXITCODE | Should -Be 1
        }
        It "dismounts and removes the folder when mountvol can't attach the volume, and exits with 1" {
            $Root = New-TestHost
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\mountvol.exe" } -MockWith { $global:OZOTestMountVol.Add("$ArgumentList"); [PSCustomObject]@{ ExitCode = 5 } }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Failed to mount " + (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso") + " at " + (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation")) + ".*mountvol exited with 5")
            # Nothing was attached, so nothing is detached, but each image is dismounted and nothing is copied
            @($global:OZOTestMountVol | Where-Object { $_ -like "* /D" }).Count | Should -Be 0
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Should -Invoke -CommandName Copy-Item -Times 0 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reports a mount point that can't be removed, still dismounts, builds nothing and exits with 1" {
            $Root = New-TestHost
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\mountvol.exe" -and "$ArgumentList" -like "* /D" } -MockWith { $global:OZOTestMountVol.Add("$ArgumentList"); [PSCustomObject]@{ ExitCode = 2 } }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            Get-LogText | Should -Match ([Regex]::Escape("Failed to remove the mount point " + $MountPoint + " (mountvol exited with 2); run mountvol """ + $MountPoint + """ /D in an Administrator session"))
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly
            Get-LogText | Should -Not -Match "results: Success"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: removes a stale mount point left by an interrupted run, without touching what it led to, then builds the ISO" {
            $Root = New-TestHost
            # A junction stands in for the stale mount point; it is a reparse point like a volume mount point, and an unelevated test can create it
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            Set-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") -Value "keep"
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            $null = New-Item -ItemType Junction -Path $MountPoint -Target $Target
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            # The stale mount point is removed before the new one is attached
            $global:OZOTestMountVol[0] | Should -Be ('"' + $MountPoint + '" /D')
            $global:OZOTestMountVol[1] | Should -BeLike ('"' + [WildcardPattern]::Escape($MountPoint) + '" \\?\Volume*')
            Get-LogText | Should -Match ([Regex]::Escape("Found the mount point " + $MountPoint + " left by an interrupted earlier run; removing it"))
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: .*Success"
            Get-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") | Should -Be "keep"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "refuses to mount when a stale mount point can't be removed, and exits with 1" {
            $Root = New-TestHost
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            $null = New-Item -ItemType Junction -Path $MountPoint -Target $Target
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\mountvol.exe" -and "$ArgumentList" -like "* /D" } -MockWith { $global:OZOTestMountVol.Add("$ArgumentList"); [PSCustomObject]@{ ExitCode = 2 } }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Found the mount point " + $MountPoint + " left by an interrupted earlier run; removing it;Failed to remove the mount point " + $MountPoint))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "dismounts an evaluation ISO that is already mounted before mounting it at the folder" {
            $Root = New-TestHost
            $ISO = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso"
            $global:OZOTestAttached[$ISO] = $true
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: " + $ISO + " was already mounted; dismounting it;Success"))
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly -ParameterFilter { $ImagePath -eq $ISO }
            $global:LASTEXITCODE | Should -Be 0
        }
        It "refuses a mount point folder that isn't empty, and leaves its contents alone" {
            $Root = New-TestHost
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            $null = New-Item -ItemType Directory -Path $MountPoint
            Set-Content -LiteralPath (Join-Path -Path $MountPoint -ChildPath "keep.txt") -Value "keep"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: " + $MountPoint + " isn't empty"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Get-Content -LiteralPath (Join-Path -Path $MountPoint -ChildPath "keep.txt") | Should -Be "keep"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reuses an empty mount point folder left by an interrupted run" {
            $Root = New-TestHost
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            $null = New-Item -ItemType Directory -Path $MountPoint
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Test-Path -LiteralPath $MountPoint | Should -BeFalse
        }
        It "reports a missing Mount folder, doesn't create it, builds nothing and exits with 1" {
            $Root = New-TestHost
            $Mount = Join-Path -Path $Root -ChildPath "ozo-lab\Mount"
            Remove-Item -LiteralPath $Mount
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape($Mount + " does not exist; run ozo-lab-implement-prerequisites -Customization, which creates it"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Test-Path -LiteralPath $Mount | Should -BeFalse
            $global:LASTEXITCODE | Should -Be 1
        }
    }

    Describe "Staging and the operator (D9)" {
        BeforeAll {
            # Get-TreeSnapshot function; lists every file and folder under a path with each file's content, to prove nothing changed
            Function Get-TreeSnapshot {
                Param ([String]$Path)
                @(Get-ChildItem -LiteralPath $Path -Recurse -Force | Sort-Object -Property FullName | ForEach-Object {
                    If ($_.PSIsContainer) { $_.FullName + "\" } Else { $_.FullName + "=" + [System.IO.File]::ReadAllText($_.FullName) }
                }) -join "`n"
            }
            # Add-BuildFile function; puts an answer file and a build script in each Builds folder, as the operator edits them
            Function Add-BuildFile {
                Param ([String]$Root)
                ForEach ($Lab in @("Windows Client", "Windows Server")) {
                    $Build = Join-Path -Path $Root -ChildPath ("ozo-lab\Builds\" + $Lab)
                    $null = New-Item -ItemType Directory -Path (Join-Path -Path $Build -ChildPath "OZO AD Lab") -Force
                    Set-Content -LiteralPath (Join-Path -Path $Build -ChildPath "Autounattend.xml") -Value ("answer " + $Lab)
                    Set-Content -LiteralPath (Join-Path -Path $Build -ChildPath "OZO AD Lab\build.ps1") -Value ("script " + $Lab)
                }
            }
        }
        It "regression: never writes, moves or deletes anything in Builds (PaulBlart)" {
            $Root = New-TestHost
            Add-BuildFile -Root $Root
            $Builds = Join-Path -Path $Root -ChildPath "ozo-lab\Builds"
            $Before = Get-TreeSnapshot -Path $Builds
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            Get-TreeSnapshot -Path $Builds | Should -Be $Before
            Should -Invoke -CommandName Copy-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like ($Builds + "*") }
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination$LiteralPath" -like ("*" + $Builds + "*") }
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly -ParameterFilter { "$DestinationImagePath" -like ($Builds + "*") }
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" -and "$ArgumentList" -like ("*" + $Builds + "*") }
            $global:LASTEXITCODE | Should -Be 0
        }
        It "regression: creates a fresh staging folder for administrators only, owned by Administrators, in Mount, and removes it at the end (PaulBlart)" {
            $Root = New-TestHost
            & $script:ScriptUnderTest -AD
            $global:OZOTestStaging.Count | Should -Be 2
            ForEach ($Label in @("OZO-AD-Lab-Windows-Client", "OZO-AD-Lab-Windows-Server")) {
                $Staging = Join-Path -Path $Root -ChildPath ("ozo-lab\Mount\" + $Label + ".staging")
                $Created = @($global:OZOTestStaging | Where-Object { $_.Path -eq $Staging })
                $Created.Count | Should -Be 1
                $Created[0].AdminOnly | Should -BeTrue
                $Created[0].Owner | Should -Be "S-1-5-32-544"
                Test-Path -LiteralPath $Staging | Should -BeFalse
            }
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
        }
        It "regression: copies the operator's files with robocopy without following links, then the ISO's files over them, so the ISO's files win" {
            $Root = New-TestHost
            Add-BuildFile -Root $Root
            & $script:ScriptUnderTest -AD
            $Build = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client"
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging"
            $global:OZOTestRoboCopy | Should -Contain ('"' + $Build + '" "' + $Staging + '" /E /XJ /SL /R:0 /W:0 /NP /NJH /NJS /NFL /NDL')
            Should -Invoke -CommandName Copy-Item -Times 1 -Exactly -ParameterFilter { "$Destination" -eq $Staging -and $Force.IsPresent }
            # robocopy, then the ISO copy, for each ISO in turn
            ($global:OZOTestOrder -join "|") | Should -BeLike ("robocopy|Copy-Item " + [WildcardPattern]::Escape($Staging) + "|robocopy|Copy-Item *")
        }
        It "regression: refuses a junction under Builds\Windows Client, builds nothing from it and exits with 1 (PaulBlart)" {
            $Root = New-TestHost
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            $Link = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client\OZO AD Lab"
            $null = New-Item -ItemType Junction -Path $Link -Target $Target
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: " + $Link + " is a junction or symbolic link (a reparse point); the build folder must hold only ordinary files and folders"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            @($global:OZOTestRoboCopy | Where-Object { $_ -like "*Builds\Windows Client*" }).Count | Should -Be 0
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.Directory]::Delete($Link)
        }
        It "refuses <Case> under Builds\Windows Client, and builds nothing from it" -ForEach @(
            @{ Case = "a hidden junction"; Parent = ""; HideParent = $false }
            @{ Case = "a junction in a hidden folder"; Parent = "Hidden folder\"; HideParent = $true }
        ) {
            $Root = New-TestHost
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $Link = Join-Path -Path $Root -ChildPath ("ozo-lab\Builds\Windows Client\" + $Parent + "planted")
            $null = New-Item -ItemType Directory -Path $Target
            $null = New-Item -ItemType Directory -Path (Split-Path -Path $Link -Parent) -Force
            $null = New-Item -ItemType Junction -Path $Link -Target $Target
            $Hide = $Link
            If ($HideParent -eq $true) { $Hide = Split-Path -Path $Link -Parent }
            [System.IO.File]::SetAttributes($Hide, ([System.IO.File]::GetAttributes($Hide) -bor [System.IO.FileAttributes]::Hidden))
            Try {
                # Prove that it is hidden, and that the junction is still one
                [String]([System.IO.File]::GetAttributes($Hide)) | Should -Match "Hidden"
                [String]([System.IO.File]::GetAttributes($Link)) | Should -Match "ReparsePoint"
                $global:LASTEXITCODE = -1
                & $script:ScriptUnderTest -AD
            } Finally {
                [System.IO.Directory]::Delete($Link)
            }
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: " + $Link + " is a junction or symbolic link (a reparse point); the build folder must hold only ordinary files and folders"))
            @($global:OZOTestRoboCopy | Where-Object { $_ -like "*Builds\Windows Client*" }).Count | Should -Be 0
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: refuses a Builds\Windows Server folder that is itself a junction" {
            $Root = New-TestHost
            $Server = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Server"
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            Remove-Item -LiteralPath $Server
            $null = New-Item -ItemType Junction -Path $Server -Target $Target
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Server results: " + $Server + " is a junction or symbolic link"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*server-evaluation.iso" }
            [System.IO.Directory]::Delete($Server)
        }
        It "regression: refuses a link that appears in the staging copy, removes the staging folder and mounts nothing" {
            $Root = New-TestHost
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            # The fake robocopy plants a junction in the staging copy, as a link swapped in after the check could
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\Robocopy.exe" } -MockWith {
                $null = "$ArgumentList" -match '^"(.+?)" "(.+?)" '
                $null = New-Item -ItemType Junction -Path (Join-Path -Path $Matches[2] -ChildPath "planted") -Target $Target
                [PSCustomObject]@{ ExitCode = 1 }
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "planted is a junction or symbolic link \(a reparse point\) copied from"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            Test-Path -LiteralPath $Target | Should -BeTrue
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: refuses a staging folder that isn't admin-only after it was created, mounts nothing, leaves it in place and exits with 1 (PaulBlart, 1.0.2)" {
            $Root = New-TestHost
            # The staging folder reads back with an extra entry, as if another account changed it first
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -like "*.staging" } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetOwner((New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"))
                $Security.SetAccessRuleProtection($true, $false)
                ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18", "S-1-5-11")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
                $Security
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to create the staging folder .* with error it isn't restricted to administrators"
            Get-LogText | Should -Match "it was left in place, so check who changed it, delete it and run this script again"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\Robocopy.exe" }
            # A folder that failed the check is one this script can't trust, so the clean-up never deletes it
            Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging") | Should -BeTrue
            Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Server.staging") | Should -BeTrue
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: refuses a staging folder that is admin-only but owned by <Case>, mounts nothing and exits with 1 (OZOFiles review #5)" -ForEach @(
            @{ Case = "another account"; Owner = "S-1-5-21-1111111111-2222222222-3333333333-1001" }
            @{ Case = "Users"; Owner = "S-1-5-32-545" }
        ) {
            $null = New-TestHost
            # The staging folder reads back with only Administrators and SYSTEM entries, protected, but an owner who could change them again after the build files were checked
            $global:OZOTestStagingOwner = $Owner
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -like "*.staging" } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetOwner((New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $global:OZOTestStagingOwner))
                $Security.SetAccessRuleProtection($true, $false)
                ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
                $Security
            }
            $global:LASTEXITCODE = -1
            Try { & $script:ScriptUnderTest -AD } Finally { Remove-Variable -Name OZOTestStagingOwner -Scope Global }
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to create the staging folder .* with error it isn't restricted to administrators"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Failed to create the staging folder .* with error it isn't restricted to administrators"
            # The message names the owner too, because a non-admin owner can change the permissions (Commela, 1.0.2)
            Get-LogText | Should -Match "or isn't owned by Administrators or SYSTEM \(any other owner could change its permissions\)"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\Robocopy.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: creates the staging folder with the module function, which refuses a folder that appears first, and never uses that folder (OZOFiles review #5)" {
            $Root = New-TestHost
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging"
            # Another account makes the folder in the moment after the script removed the leftover; the script asks for the fake staging ACL just before it creates the folder, so create it there
            Mock -CommandName Get-OZOTestStagingSecurity -ParameterFilter { $Path -eq $Staging } -MockWith {
                $null = [System.IO.Directory]::CreateDirectory($Path)
                [System.IO.File]::WriteAllText((Join-Path -Path $Path -ChildPath "theirs.txt"), "theirs")
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetAccessRuleProtection($true, $false)
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent().User), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"))
                $Security
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ("OZO-AD-Lab-Windows-Client results: Failed to create the staging folder " + [Regex]::Escape($Staging) + " with error .*already exists")
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\Robocopy.exe" -and "$ArgumentList" -like "*Client.staging*" }
            # The folder that appeared is left as it was, not used, filled or removed
            [System.IO.File]::ReadAllText((Join-Path -Path $Staging -ChildPath "theirs.txt")) | Should -Be "theirs"
            @(Get-ChildItem -LiteralPath $Staging -Force).Count | Should -Be 1
            $global:LASTEXITCODE | Should -Be 1
        }
        It "fails, removes the staging folder and mounts nothing when robocopy exits with 8 or more" {
            $Root = New-TestHost
            $global:OZOTestRoboExit = 8
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "robocopy exited with 8 while copying"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            $global:LASTEXITCODE | Should -Be 1
        }
        It "treats robocopy exit codes up to 7 as success" {
            $null = New-TestHost
            $global:OZOTestRoboExit = 7
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "removes the staging folder when a later step fails" {
            $Root = New-TestHost
            Mock -CommandName Export-WindowsImage -MockWith { Write-Error -Message "Injected export failure" }
            & $script:ScriptUnderTest -AD
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
        }
        It "removes a staging folder left by an interrupted run, says so, and builds the ISO" {
            $Root = New-TestHost
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $Staging -ChildPath "sources") -Force
            Set-Content -LiteralPath (Join-Path -Path $Staging -ChildPath "sources\leftover.txt") -Value "old"
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Removing the staging folder " + $Staging + " left by an interrupted earlier run;Success"))
            Test-Path -LiteralPath $Staging | Should -BeFalse
        }
        It "refuses, and leaves alone, a leftover staging folder that holds a junction" {
            $Root = New-TestHost
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            Set-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") -Value "keep"
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging"
            $null = New-Item -ItemType Directory -Path $Staging
            $null = New-Item -ItemType Junction -Path (Join-Path -Path $Staging -ChildPath "link") -Target $Target
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: " + $Staging + " is, or holds, a junction or symbolic link"))
            Get-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") | Should -Be "keep"
            Test-Path -LiteralPath (Join-Path -Path $Staging -ChildPath "link") | Should -BeTrue
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.Directory]::Delete((Join-Path -Path $Staging -ChildPath "link"))
        }
        It "regression: saves the ISOs in the Downloads folder of the account signed in to the desktop, not the elevated account's" {
            $Root = New-TestHost
            $OperatorProfile = Join-Path -Path $Root -ChildPath "Users\operator"
            $OperatorSid = "S-1-5-21-1111111111-2222222222-3333333333-1001"
            Add-FakeExplorer -Sid $OperatorSid
            $null = Add-FakeProfile -Root $Root -Sid $OperatorSid
            & $script:ScriptUnderTest -AD
            ForEach ($Name in @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")) {
                $Expected = Join-Path -Path $OperatorProfile -ChildPath ("Downloads\" + $Name)
                Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq $Expected }
                # The ISO gets its final, protected permissions for the operator in the lab's ISO folder, and none after the move (PaulBlart F1)
                $InLab = Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Name)
                Should -Invoke -CommandName Set-Acl -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $InLab -and $AclObject.AreAccessRulesProtected -eq $true -and ((Get-RuleText -Security $AclObject) -join ",") -ceq ((Get-ExpectedRuleText -OperatorSid $OperatorSid) -join ",") }
                Should -Invoke -CommandName Set-Acl -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Expected }
            }
            Should -Invoke -CommandName Get-CimInstance -ModuleName OZO -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ClassName -eq "Win32_UserProfile" -and $PesterBoundParameters.Filter -eq ("SID='" + $OperatorSid + "'") }
            Get-LogText | Should -Match ([Regex]::Escape("Saving the ISOs in " + (Join-Path -Path $OperatorProfile -ChildPath "Downloads")))
        }
        It "skips an ISO already in the operator's Downloads folder" {
            $Root = New-TestHost
            $OperatorSid = "S-1-5-21-1111111111-2222222222-3333333333-1001"
            Add-FakeExplorer -Sid $OperatorSid
            Set-Content -LiteralPath (Join-Path -Path (Add-FakeProfile -Root $Root -Sid $OperatorSid) -ChildPath "OZO-AD-Lab-Windows-Client.iso") -Value "earlier run"
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Skipped"
        }
        It "warns, and uses the running account's Downloads folder, when the operator's can't be found" {
            $Root = New-TestHost
            Add-FakeExplorer -Sid "S-1-5-21-1111111111-2222222222-3333333333-1001"
            & $script:ScriptUnderTest -AD
            @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" -and $_.Message -like "Unable to find the Downloads folder of *" }).Count | Should -Be 1
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso") }
        }
        It "regression: warns, but still builds, when other accounts can change the lab folder, as they can C:\ozo-ad-lab" {
            $Root = New-TestHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -eq $Lab } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"), "FullControl", "Allow"))
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11"), "Modify", "ContainerInherit,ObjectInherit", "InheritOnly", "Allow"))
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-545"), "ReadAndExecute", "Allow"))
                $Security
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $Warning = @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" })
            $Warning.Count | Should -Be 1
            # The expected name comes from .NET, so the test is locale-safe
            $AuthenticatedUsers = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11").Translate([System.Security.Principal.NTAccount]).Value
            $AuthenticatedUsers | Should -Not -Be "S-1-5-11"
            $Warning[0].Message | Should -Match ([Regex]::Escape($Lab + " can be changed by " + $AuthenticatedUsers + ", not only by administrators"))
            $Warning[0].Message | Should -Not -Match "BUILTIN"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "regression: warns, naming the risk and the fix, but still builds, when other accounts can change the Mount folder, as they can in C:\ozo-ad-lab (D25)" {
            $Root = New-TestHost
            $Mount = Join-Path -Path $Root -ChildPath "ozo-lab\Mount"
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -eq $Mount } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"), "FullControl", "Allow"))
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11"), "Modify", "ContainerInherit,ObjectInherit", "None", "Allow"))
                $Security
            }
            # Log each entry to the order list as well, which the fake robocopy, the first step of every build, also writes to; so the test can tell where the warning falls among the builds (Contesta C9)
            Mock -CommandName New-OZOLogger -MockWith {
                $Logger = [PSCustomObject]@{}
                $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ([String]$Message, [String]$Level) $global:OZOTestLog.Add([PSCustomObject]@{ Level = $Level; Message = $Message }); $global:OZOTestOrder.Add("log " + $Level + ": " + $Message) }
                $Logger
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            $Warning = @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" })
            $Warning.Count | Should -Be 1
            $AuthenticatedUsers = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11").Translate([System.Security.Principal.NTAccount]).Value
            # Who can change it, the risk (a link swapped in mid-build redirects elevated writes) and the fix
            $Warning[0].Message | Should -Match ([Regex]::Escape($Mount + " can be changed by " + $AuthenticatedUsers + ", not only by administrators"))
            $Warning[0].Message | Should -Match "another account on this computer could replace Mount with a junction or symbolic link"
            $Warning[0].Message | Should -Match "redirect this script's elevated writes"
            $Warning[0].Message | Should -Match "run ozo-lab-implement-prerequisites -Customization, which creates C:\\ozo-lab with a Mount folder that only administrators can change"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            # The warning comes before any ISO is built, not only before the results, which are logged after every ISO is built (Contesta C9)
            $Order = $global:OZOTestOrder.ToArray()
            $WarningIndex = [Array]::IndexOf($Order, ("log Warning: " + $Warning[0].Message))
            $FirstBuild = [Array]::IndexOf($Order, "robocopy")
            $WarningIndex | Should -BeGreaterOrEqual 0
            $FirstBuild | Should -BeGreaterOrEqual 0
            $WarningIndex | Should -BeLessThan $FirstBuild
            $global:LASTEXITCODE | Should -Be 0
        }
        It "doesn't warn about a lab folder that only administrators and the operator can change" {
            $null = New-TestHost
            & $script:ScriptUnderTest -AD
            @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" }).Count | Should -Be 0
        }
    }

    Describe "ISO permissions and links (PaulBlart F1)" {
        BeforeAll {
            # Get-OZOTestFileSddl function; reads a file's real access list through .NET, so no mock is involved
            $null = New-Item -Path "Function:\global:Get-OZOTestFileSddl" -Force -Value {
                Param ([String]$Path)
                $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Path
                If ($null -ne $Info.GetType().GetMethod("GetAccessControl", [Type[]]@())) { $Acl = $Info.GetAccessControl() } Else { $Acl = ("System.IO.FileSystemAclExtensions" -as [Type])::GetAccessControl($Info) }
                $Acl.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
            }
            # Set-OZOTestFileAcl function; sets a file's real access list through .NET, as Set-Acl would, following hard links as the file system does
            $null = New-Item -Path "Function:\global:Set-OZOTestFileAcl" -Force -Value {
                Param ([String]$Path, $Security)
                $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Path
                $FileSecurity = New-Object -TypeName System.Security.AccessControl.FileSecurity
                $FileSecurity.SetSecurityDescriptorSddlForm($Security.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access), [System.Security.AccessControl.AccessControlSections]::Access)
                If ($null -ne $Info.GetType().GetMethod("SetAccessControl", [Type[]]@([System.Security.AccessControl.FileSecurity]))) { $Info.SetAccessControl($FileSecurity) } Else { ("System.IO.FileSystemAclExtensions" -as [Type])::SetAccessControl($Info, $FileSecurity) }
            }
            # New-Victim function; creates a file outside Downloads with a protected access list, standing in for a file the operator mustn't be able to loosen
            Function New-Victim {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive only.')]
                [CmdletBinding()]
                Param ([String]$Root)
                $Folder = Join-Path -Path $Root -ChildPath "Victim"
                $null = New-Item -ItemType Directory -Path $Folder -Force
                $Path = Join-Path -Path $Folder -ChildPath "victim.txt"
                [System.IO.File]::WriteAllText($Path, "victim")
                $Security = New-Object -TypeName System.Security.AccessControl.FileSecurity
                $Security.SetAccessRuleProtection($true, $false)
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent().User), "FullControl", "Allow"))
                Set-OZOTestFileAcl -Path $Path -Security $Security
                return $Path
            }
            # Fake oscdimg that writes the output ISO, so its real permissions can be set
            $script:OscdimgWrites = { If ("$ArgumentList" -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }; [PSCustomObject]@{ ExitCode = 0 } }
        }
        AfterAll {
            Remove-Item -Path "Function:\global:Get-OZOTestFileSddl", "Function:\global:Set-OZOTestFileAcl" -ErrorAction SilentlyContinue
        }
        It "regression: never changes the permissions of a file that a hard link planted at the destination after the move leads to" {
            $Root = New-TestHost
            $global:OZOTestVictim = New-Victim -Root $Root
            $Before = Get-OZOTestFileSddl -Path $global:OZOTestVictim
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\oscdimg.exe" } -MockWith $script:OscdimgWrites
            Mock -CommandName Set-Acl -MockWith { Set-OZOTestFileAcl -Path ([String]$LiteralPath) -Security $AclObject }
            # The finished ISO really moves from Mount to the lab's ISO folder
            Mock -CommandName Move-Item -ParameterFilter { "$LiteralPath" -like "*.partial.iso" } -MockWith { [System.IO.File]::Move([String]$LiteralPath, [String]$Destination) }
            # The move works, then the operator swaps the moved ISO for a hard link to the victim
            Mock -CommandName Move-Item -ParameterFilter { "$Destination" -like "*\Downloads\*" } -MockWith {
                [System.IO.File]::Move([String]$LiteralPath, [String]$Destination)
                [System.IO.File]::Delete([String]$Destination)
                $null = New-Item -ItemType HardLink -Path ([String]$Destination) -Value $global:OZOTestVictim
            }
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Get-OZOTestFileSddl -Path $global:OZOTestVictim | Should -Be $Before
            [System.IO.File]::ReadAllText($global:OZOTestVictim) | Should -Be "victim"
            Remove-Variable -Name OZOTestVictim -Scope Global
        }
        It "regression: refuses a Downloads folder that is <Case>, builds and moves nothing, and exits with 1" -ForEach @(
            @{ Case = "a junction"; Link = "Users\tester\Downloads" }
            @{ Case = "below a junction"; Link = "Users\tester" }
        ) {
            $Root = New-TestHost
            $LinkPath = Join-Path -Path $Root -ChildPath $Link
            $Elsewhere = Join-Path -Path $Root -ChildPath "Elsewhere"
            [System.IO.Directory]::Move($LinkPath, $Elsewhere)
            $null = New-Item -ItemType Junction -Path $LinkPath -Value $Elsewhere
            $Snapshot = @(Get-ChildItem -LiteralPath $Elsewhere -Recurse -Force | ForEach-Object { $_.FullName }) -join ","
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: " + $LinkPath + " is a junction or symbolic link (a reparse point), so the ISO isn't saved in " + (Join-Path -Path $Root -ChildPath "Users\tester\Downloads")))
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly
            Should -Invoke -CommandName Set-Acl -Times 0 -Exactly
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly
            (@(Get-ChildItem -LiteralPath $Elsewhere -Recurse -Force | ForEach-Object { $_.FullName }) -join ",") | Should -Be $Snapshot
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.Directory]::Delete($LinkPath)
        }
        It "regression: doesn't unblock an existing ISO through a Downloads junction, and exits with 1 instead of skipping" {
            $Root = New-TestHost
            $Downloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
            $Elsewhere = Join-Path -Path $Root -ChildPath "Elsewhere"
            [System.IO.Directory]::Move($Downloads, $Elsewhere)
            Set-Content -LiteralPath (Join-Path -Path $Elsewhere -ChildPath "OZO-AD-Lab-Windows-Client.iso") -Value "earlier run"
            $null = New-Item -ItemType Junction -Path $Downloads -Value $Elsewhere
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Not -Match "OZO-AD-Lab-Windows-Client results: Skipped"
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.Directory]::Delete($Downloads)
        }
        It "checks Downloads again just before the move, and doesn't move into a junction that appeared during the build" {
            $Root = New-TestHost
            $global:OZOTestDownloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
            $global:OZOTestElsewhere = Join-Path -Path $Root -ChildPath "Elsewhere"
            # The junction appears while the ISO's permissions are set, after the first check
            Mock -CommandName Set-Acl -MockWith {
                If ((Test-Path -LiteralPath $global:OZOTestElsewhere) -eq $false) {
                    [System.IO.Directory]::Move($global:OZOTestDownloads, $global:OZOTestElsewhere)
                    $null = New-Item -ItemType Junction -Path $global:OZOTestDownloads -Value $global:OZOTestElsewhere
                }
            }
            & $script:ScriptUnderTest -AD
            # The client ISO was built and then not moved; the server ISO is refused before it is built
            Should -Invoke -CommandName Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            Get-LogText | Should -Match "is a junction or symbolic link"
            [System.IO.Directory]::Delete($global:OZOTestDownloads)
            Remove-Variable -Name OZOTestDownloads, OZOTestElsewhere -Scope Global
        }
    }

    Describe "VM read access (D26)" {
        BeforeAll {
            # Get-OZOTestVMFileAcl function; reads a file's real access list through .NET, so no mock is involved
            $null = New-Item -Path "Function:\global:Get-OZOTestVMFileAcl" -Force -Value {
                Param ([String]$Path)
                $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Path
                If ($null -ne $Info.GetType().GetMethod("GetAccessControl", [Type[]]@())) { return $Info.GetAccessControl() }
                return ("System.IO.FileSystemAclExtensions" -as [Type])::GetAccessControl($Info)
            }
            # Set-OZOTestVMFileAcl function; sets a file's real access list through .NET, as Set-Acl would
            $null = New-Item -Path "Function:\global:Set-OZOTestVMFileAcl" -Force -Value {
                Param ([String]$Path, $Security)
                $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Path
                $FileSecurity = New-Object -TypeName System.Security.AccessControl.FileSecurity
                $FileSecurity.SetSecurityDescriptorSddlForm($Security.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access), [System.Security.AccessControl.AccessControlSections]::Access)
                If ($null -ne $Info.GetType().GetMethod("SetAccessControl", [Type[]]@([System.Security.AccessControl.FileSecurity]))) { $Info.SetAccessControl($FileSecurity) } Else { ("System.IO.FileSystemAclExtensions" -as [Type])::SetAccessControl($Info, $FileSecurity) }
            }
            # The operator is the running account, because no test here fakes File Explorer; so the test account keeps full control of every file it gives real permissions
            $script:Operator = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        }
        BeforeEach {
            # The script never calls Hyper-V; these mocks count any call, and every test asserts there were none
            Mock -CommandName Get-VM -MockWith { }
            Mock -CommandName Get-VMDvdDrive -MockWith { }
            # Record each Set-Acl call instead of only counting it, so a test can tell one run's calls from another's
            $global:OZOTestAcls = [System.Collections.Generic.List[PSCustomObject]]::new()
        }
        AfterAll {
            Remove-Item -Path "Function:\global:Get-OZOTestVMFileAcl", "Function:\global:Set-OZOTestVMFileAcl" -ErrorAction SilentlyContinue
            Remove-Variable -Name OZOTestAcls -Scope Global -ErrorAction SilentlyContinue
        }
        It "regression: gives each new ISO read only for Hyper-V's VMs and Hyper-V's capability SID, no write right, and full control only for the operator, Administrators and SYSTEM, none inherited" {
            $null = New-TestHost
            Mock -CommandName Set-Acl -MockWith { $global:OZOTestAcls.Add([PSCustomObject]@{ Path = [String]$LiteralPath; Security = $AclObject }) }
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Success"
            $global:OZOTestAcls.Count | Should -Be 2
            ForEach ($Entry in $global:OZOTestAcls) {
                $Entry.Path | Should -BeLike "*\ozo-lab\ISO\*.iso"
                $Entry.Security.AreAccessRulesProtected | Should -BeTrue
                Get-RuleText -Security $Entry.Security | Should -Be (Get-ExpectedRuleText -OperatorSid $script:Operator)
                # The read entries carry none of the write bits that Get-OZOAclWriter counts (0x500D0156), so nobody new can change the ISO
                $ReadRules = @($Entry.Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object { $script:VMReadSids -contains $_.IdentityReference.Value })
                $ReadRules.Count | Should -Be 2
                ForEach ($Rule in $ReadRules) { ([Int64][Int32]$Rule.FileSystemRights -band 0x500D0156) | Should -Be 0 }
                @(Get-OZOAclWriter -AclObject $Entry.Security | ForEach-Object { [String]$_.Sid }) | Should -Be @($script:Operator)
            }
            Should -Invoke -CommandName Get-VM -Times 0 -Exactly
            Should -Invoke -CommandName Get-VMDvdDrive -Times 0 -Exactly
        }
        It "writes the read entries as FR, the mask Hyper-V writes, on the real file, and the ISO keeps them when it moves to Downloads" {
            $Root = New-TestHost
            Mock -CommandName Set-Acl -MockWith { Set-OZOTestVMFileAcl -Path ([String]$LiteralPath) -Security $AclObject }
            Mock -CommandName Move-Item -ParameterFilter { "$LiteralPath" -like "*.iso" } -MockWith { [System.IO.File]::Move([String]$LiteralPath, [String]$Destination) }
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            $Sddl = (Get-OZOTestVMFileAcl -Path (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso")).GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
            $Sddl | Should -BeLike "D:P*"
            ForEach ($Sid in $script:VMReadSids) { $Sddl.Contains("(A;;FR;;;" + $Sid + ")") | Should -BeTrue }
            ([Regex]::Matches($Sddl, '\(A;;FA;;;')).Count | Should -Be 3
            ([Regex]::Matches($Sddl, '\(')).Count | Should -Be 5
            Should -Invoke -CommandName Get-VM -Times 0 -Exactly
            Should -Invoke -CommandName Get-VMDvdDrive -Times 0 -Exactly
        }
        It "regression: saves a kept ISO that has the new permissions without setting them again, because the operator can already change it (D15)" {
            $Root = New-TestHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $ISODir = Join-Path -Path $Lab -ChildPath "ISO"
            $Kept = Join-Path -Path $ISODir -ChildPath "OZO-AD-Lab-Windows-Client.iso"
            $Saved = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            # First run: the ISOs get their real permissions in the lab's ISO folder, then the move to Downloads fails, so both are kept
            Mock -CommandName Set-Acl -MockWith { Set-OZOTestVMFileAcl -Path ([String]$LiteralPath) -Security $AclObject }
            Mock -CommandName Move-Item -ParameterFilter { "$LiteralPath" -like "*.partial.iso" } -MockWith { [System.IO.File]::Move([String]$LiteralPath, [String]$Destination) }
            Mock -CommandName Move-Item -ParameterFilter { "$Destination" -like "*\Downloads\*" } -MockWith { throw "Injected failure" }
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.File]::Exists($Kept) | Should -BeTrue
            $KeptAcl = Get-OZOTestVMFileAcl -Path $Kept
            Get-RuleText -Security $KeptAcl | Should -Be (Get-ExpectedRuleText -OperatorSid $script:Operator)
            @(Get-OZOAclWriter -AclObject $KeptAcl | ForEach-Object { [String]$_.Sid }) | Should -Be @($script:Operator)
            # Second run: the lab and ISO folders read as admin-only, as in a real lab; Set-Acl and Unblock-File only record, and the move works
            $global:OZOTestLog.Clear()
            $global:OZOTestUnblocked = [System.Collections.Generic.List[String]]::new()
            Mock -CommandName Set-Acl -MockWith { $global:OZOTestAcls.Add([PSCustomObject]@{ Path = [String]$LiteralPath; Security = $AclObject }) }
            Mock -CommandName Unblock-File -MockWith { $global:OZOTestUnblocked.Add([String]$LiteralPath) }
            Mock -CommandName Move-Item -ParameterFilter { "$Destination" -like "*\Downloads\*" } -MockWith { [System.IO.File]::Move([String]$LiteralPath, [String]$Destination) }
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -eq $Lab -or "$LiteralPath" -eq $ISODir } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetAccessRuleProtection($true, $false)
                ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
                $Security
            }
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success; saved the ISO that an earlier run built"
            $global:LASTEXITCODE | Should -Be 0
            [System.IO.File]::Exists($Kept) | Should -BeFalse
            [System.IO.File]::ReadAllText($Saved) | Should -Be "iso"
            $global:OZOTestAcls.Count | Should -Be 0
            $global:OZOTestUnblocked.Count | Should -Be 0
            Get-RuleText -Security (Get-OZOTestVMFileAcl -Path $Saved) | Should -Be (Get-ExpectedRuleText -OperatorSid $script:Operator)
            Should -Invoke -CommandName Get-VM -Times 0 -Exactly
            Should -Invoke -CommandName Get-VMDvdDrive -Times 0 -Exactly
            Remove-Variable -Name OZOTestUnblocked -Scope Global
        }
        It "regression: skips an ISO already in Downloads and sets no permissions on it (D6, D7)" {
            $Root = New-TestHost
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            Set-Content -LiteralPath $Existing -Value "earlier run"
            $Before = (Get-OZOTestVMFileAcl -Path $Existing).GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
            # Record each Set-Acl call, whether it names the file with -LiteralPath or -Path (Contesta's mutant D6p used -Path), and which parameter it used; apply one on the existing ISO to the real file, so the unchanged-SDDL check below would see it, not only the count
            Mock -CommandName Set-Acl -MockWith { $global:OZOTestAcls.Add([PSCustomObject]@{ Path = ("$LiteralPath" + "$Path"); ByPath = $PesterBoundParameters.ContainsKey("Path"); Security = $AclObject }) }
            Mock -CommandName Set-Acl -ParameterFilter { "$LiteralPath" -eq $Existing -or "$Path" -eq $Existing } -MockWith { $global:OZOTestAcls.Add([PSCustomObject]@{ Path = ("$LiteralPath" + "$Path"); ByPath = $PesterBoundParameters.ContainsKey("Path"); Security = $AclObject }); Set-OZOTestVMFileAcl -Path ("$LiteralPath" + "$Path") -Security $AclObject }
            & $script:ScriptUnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Skipped, because " + $Existing + " already exists"))
            @($global:OZOTestAcls | Where-Object { $_.Path -like "*OZO-AD-Lab-Windows-Client*" }).Count | Should -Be 0
            # Every Set-Acl call names its file with -LiteralPath, because the lab and Downloads paths can contain wildcard characters
            @($global:OZOTestAcls | Where-Object { $_.ByPath -eq $true }).Count | Should -Be 0
            Get-Content -LiteralPath $Existing | Should -Be "earlier run"
            (Get-OZOTestVMFileAcl -Path $Existing).GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access) | Should -Be $Before
            Should -Invoke -CommandName Get-VM -Times 0 -Exactly
            Should -Invoke -CommandName Get-VMDvdDrive -Times 0 -Exactly
        }
    }

    Describe "Desktop account (PaulBlart F3)" {
        BeforeAll {
            # Assert-Saved function; asserts that the run succeeded and saved both Windows ISOs in this folder, and nothing in any other Downloads folder
            Function Assert-Saved {
                Param ([String]$Downloads)
                $global:LASTEXITCODE | Should -Be 0
                ForEach ($Name in @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")) {
                    $Expected = Join-Path -Path $Downloads -ChildPath $Name
                    Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq $Expected }
                }
                Should -Invoke -CommandName Move-Item -Times 2 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            }
            # Assert-Unknown function; asserts that no other desktop account was found: the ISOs are in the running account's Downloads folder, no profile was looked for and nothing was said
            Function Assert-Unknown {
                Param ([String]$Root)
                Assert-Saved -Downloads (Join-Path -Path $Root -ChildPath "Users\tester\Downloads")
                Should -Invoke -CommandName Get-CimInstance -ModuleName OZO -Times 1 -Exactly
                Get-LogText | Should -Not -Match "Downloads folder of"
            }
        }
        BeforeEach {
            $OtherA = "S-1-5-21-1111111111-2222222222-3333333333-1001"
            $OtherB = "S-1-5-21-1111111111-2222222222-3333333333-1002"
            # The tests read them, which the analyzer can't see
            $null = $OtherA, $OtherB
            $global:LASTEXITCODE = -1
        }
        It "regression: refuses to build when File Explorer runs as two accounts in the session, naming both, and exits with 1" {
            $null = New-TestHost
            # Well-known SIDs (LOCAL SERVICE and SYSTEM), which translate on any Windows machine, offline too, so the account names are really checked; the expected names come from .NET, so the test is locale-safe
            $SidA = "S-1-5-19"
            $SidB = "S-1-5-18"
            $NameA = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $SidA).Translate([System.Security.Principal.NTAccount]).Value
            $NameB = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $SidB).Translate([System.Security.Principal.NTAccount]).Value
            # Prove each name is a real translation, not the SID the script falls back to
            $NameA | Should -Not -BeNullOrEmpty
            $NameB | Should -Not -BeNullOrEmpty
            $NameA | Should -Not -Be $SidA
            $NameB | Should -Not -Be $SidB
            Add-FakeExplorer -Sid $SidA
            Add-FakeExplorer -Sid $SidB
            & $script:ScriptUnderTest -AD
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -BeExactly ("Refusing to build the ISOs, because File Explorer runs as more than one account in this session: " + $NameA + " (" + $SidA + ") and " + $NameB + " (" + $SidB + "). The script can't tell which account the ISOs are for. Close the File Explorer windows of every account but yours, or sign out and back in, and run this script again.")
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: finds the desktop account's Downloads folder with -WhatIf too, builds nothing and exits with 0" {
            $OperatorDownloads = Add-FakeProfile -Root (New-TestHost) -Sid $OtherA
            Add-FakeExplorer -Sid $OtherA
            & $script:ScriptUnderTest -AD -WhatIf
            $global:LASTEXITCODE | Should -Be 0
            @($global:OZOTestLog | Where-Object { $_.Message -like ("Saving the ISOs in " + [WildcardPattern]::Escape($OperatorDownloads) + ", *") }).Count | Should -Be 1
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: not built"
            # The lookup only reads, so it doesn't prompt under -Confirm either
            Should -Invoke -CommandName Invoke-CimMethod -ModuleName OZO -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ContainsKey("Confirm") -and $PesterBoundParameters.Confirm -eq $false }
        }
        It "uses the one account when several File Explorer processes belong to it, however Windows capitalizes their paths" {
            $OperatorDownloads = Add-FakeProfile -Root (New-TestHost) -Sid $OtherA
            Add-FakeExplorer -Sid $OtherA
            Add-FakeExplorer -Sid $OtherA -Path (Join-Path -Path $Env:SystemRoot -ChildPath "explorer.exe").ToUpperInvariant()
            & $script:ScriptUnderTest -AD
            Assert-Saved -Downloads $OperatorDownloads
        }
        It "uses the running account's Downloads folder, with no message or profile query, when that account is the one signed in to the desktop" {
            $Root = New-TestHost
            $CurrentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            # Its fake profile is another folder, so looking it up would save the ISOs there
            $null = Add-FakeProfile -Root $Root -Sid $CurrentSid
            Add-FakeExplorer -Sid $CurrentSid
            & $script:ScriptUnderTest -AD
            Assert-Unknown -Root $Root
            Should -Invoke -CommandName Invoke-CimMethod -ModuleName OZO -Times 1 -Exactly
        }
        It "names the desktop account, not its SID, when Windows knows its name" {
            $SystemSid = "S-1-5-18"
            $SystemName = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $SystemSid).Translate([System.Security.Principal.NTAccount]).Value
            $SystemName | Should -Not -Be $SystemSid
            $OperatorDownloads = Add-FakeProfile -Root (New-TestHost) -Sid $SystemSid
            Add-FakeExplorer -Sid $SystemSid
            & $script:ScriptUnderTest -AD
            Assert-Saved -Downloads $OperatorDownloads
            @($global:OZOTestLog | Where-Object { $_.Message -like "Saving the ISOs in *" }).Message | Should -BeExactly ("Saving the ISOs in " + $OperatorDownloads + ", the Downloads folder of " + $SystemName + ", who is signed in to this desktop.")
        }
        It "regression: ignores an explorer.exe that isn't <Case>" -ForEach @(
            @{ Case = "Windows' own"; FakePath = "C:\Users\Public\explorer.exe" }
            @{ Case = "reporting its path"; FakePath = $null }
        ) {
            $Root = New-TestHost
            $null = Add-FakeProfile -Root $Root -Sid $OtherA
            Add-FakeExplorer -Sid $OtherA -Path $FakePath
            & $script:ScriptUnderTest -AD
            Assert-Unknown -Root $Root
            Should -Invoke -CommandName Invoke-CimMethod -ModuleName OZO -Times 0 -Exactly
        }
        It "ignores another account's explorer.exe that isn't Windows' own, listed <Order> beside the real one" -ForEach @(@{ Order = "first" }, @{ Order = "last" }) {
            $OperatorDownloads = Add-FakeProfile -Root (New-TestHost) -Sid $OtherA
            $Foreign = @{ Sid = $OtherB; Path = "C:\Users\Public\explorer.exe" }
            If ($Order -eq "first") { Add-FakeExplorer @Foreign }
            Add-FakeExplorer -Sid $OtherA
            If ($Order -eq "last") { Add-FakeExplorer @Foreign }
            & $script:ScriptUnderTest -AD
            Assert-Saved -Downloads $OperatorDownloads
            @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" -and $_.Message -like "*Downloads folder of*" }).Count | Should -Be 0
        }
        It "treats the desktop account as unknown when <Case>" -ForEach @(
            @{ Case = "the only owner can't be read"; Unreadable = @{ ReturnValue = 2 }; Order = "alone"; Calls = 1 }
            @{ Case = "the first owner can't be read and the second is known"; Unreadable = @{ ReturnValue = 2 }; Order = "first"; Calls = 1 }
            @{ Case = "the first owner is known and the second can't be read"; Unreadable = @{ ReturnValue = 2 }; Order = "last"; Calls = 2 }
            @{ Case = "reading the first of two owners throws"; Unreadable = @{ Throws = $true }; Order = "first"; Calls = 1 }
            @{ Case = "reading the second of two owners throws"; Unreadable = @{ Throws = $true }; Order = "last"; Calls = 2 }
        ) {
            $Root = New-TestHost
            # Both accounts have a Downloads folder, so a wrong choice would save the ISOs there
            $null = Add-FakeProfile -Root $Root -Sid $OtherA, $OtherB
            If ($Order -eq "last") { Add-FakeExplorer -Sid $OtherA }
            Add-FakeExplorer -Sid $OtherB @Unreadable
            If ($Order -eq "first") { Add-FakeExplorer -Sid $OtherA }
            & $script:ScriptUnderTest -AD
            Assert-Unknown -Root $Root
            Should -Invoke -CommandName Invoke-CimMethod -ModuleName OZO -Times $Calls -Exactly
        }
        It "treats the desktop account as unknown when the process query fails" {
            $Root = New-TestHost
            Mock -CommandName Get-CimInstance -ModuleName OZO -MockWith { throw "Injected CIM failure" }
            & $script:ScriptUnderTest -AD
            Assert-Unknown -Root $Root
        }
        It "regression: treats an owner that isn't a well-formed SID (<Case>) as unknown, and never puts it in a CIM filter" -ForEach @(
            @{ Case = "text after it"; Owner = "S-1-5-21-1' OR SID LIKE '%" }
            @{ Case = "text before it"; Owner = "X' OR SID='S-1-5-18" }
            @{ Case = "an apostrophe after it"; Owner = "S-1-5-18'" }
            @{ Case = "a newline after it"; Owner = "S-1-5-18`n" }
        ) {
            $Root = New-TestHost
            Add-FakeExplorer -Sid $Owner
            & $script:ScriptUnderTest -AD
            Assert-Unknown -Root $Root
        }
        It "warns, and uses the running account's Downloads folder, when the desktop account's <Case>" -ForEach @(
            @{ Case = "profile has no Downloads folder" }
            @{ Case = "Downloads is a file" }
            @{ Case = "profile query fails" }
        ) {
            $Root = New-TestHost
            $OperatorDownloads = Add-FakeProfile -Root $Root -Sid $OtherA
            Add-FakeExplorer -Sid $OtherA
            If ($Case -eq "profile query fails") {
                Mock -CommandName Get-CimInstance -ModuleName OZO -ParameterFilter { $PesterBoundParameters.ClassName -eq "Win32_UserProfile" } -MockWith { throw "Injected profile failure" }
            } Else {
                [System.IO.Directory]::Delete($OperatorDownloads)
                If ($Case -eq "Downloads is a file") { [System.IO.File]::WriteAllText($OperatorDownloads, "not a folder") }
            }
            & $script:ScriptUnderTest -AD
            $RunningDownloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
            Assert-Saved -Downloads $RunningDownloads
            # The SID belongs to no account, so it stands in for the name
            @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" -and $_.Message -like "*Downloads folder of*" }).Message | Should -BeExactly ("Unable to find the Downloads folder of " + $OtherA + ", who is signed in to this desktop, so saving the ISOs in " + $RunningDownloads + ".")
            Should -Invoke -CommandName Get-CimInstance -ModuleName OZO -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.ClassName -eq "Win32_UserProfile" }
        }
        It "regression: refuses to build when the desktop account's Downloads folder is <Case>, naming it, touches nothing through it, and exits with 1 (1.0.2)" -ForEach @(
            @{ Case = "a junction"; Dangling = $false; WhatIf = $false }
            @{ Case = "a junction whose target is gone"; Dangling = $true; WhatIf = $false }
            @{ Case = "a junction, with -WhatIf"; Dangling = $false; WhatIf = $true }
        ) {
            $Root = New-TestHost
            $OperatorDownloads = Add-FakeProfile -Root $Root -Sid $OtherA
            Add-FakeExplorer -Sid $OtherA
            # The operator, who owns the profile, swaps Downloads for a junction to a folder an elevated run must not write to
            $Elsewhere = Join-Path -Path $Root -ChildPath "Elsewhere"
            $null = New-Item -ItemType Directory -Path $Elsewhere
            [System.IO.File]::WriteAllText((Join-Path -Path $Elsewhere -ChildPath "keep.txt"), "keep")
            [System.IO.Directory]::Delete($OperatorDownloads)
            $null = New-Item -ItemType Junction -Path $OperatorDownloads -Value $Elsewhere
            If ($Dangling -eq $true) { [System.IO.Directory]::Delete($Elsewhere, $true) }
            Try {
                If ($WhatIf -eq $true) { & $script:ScriptUnderTest -AD -WhatIf } Else { & $script:ScriptUnderTest -AD }
            } Finally {
                [System.IO.Directory]::Delete($OperatorDownloads)
            }
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -BeExactly ("Refusing to build the ISOs, because " + $OperatorDownloads + ", the Downloads folder of " + $OtherA + ", who is signed in to this desktop, is a junction or symbolic link (a reparse point). An elevated run could follow a link in another account's folder anywhere, such as to a system folder or another computer. Make it an ordinary folder and run this script again. No ISO was built.")
            Get-LogText | Should -Not -Match "Saving the ISOs in"
            Get-LogText | Should -Not -Match "results:"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly
            Should -Invoke -CommandName Set-Acl -Times 0 -Exactly
            If ($Dangling -eq $false) { @(Get-ChildItem -LiteralPath $Elsewhere -Force).Name | Should -Be @("keep.txt") }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: refuses to build when the desktop account's Downloads folder can't be checked for a link, naming it, and exits with 1 (1.0.2)" {
            $null = New-TestHost
            # A NUL character makes reading the folder's attributes fail on both editions
            $global:OZOTestProfiles[$OtherA] = "C:\ozo-test-profile`0bad"
            Add-FakeExplorer -Sid $OtherA
            & $script:ScriptUnderTest -AD
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -BeExactly ("Refusing to build the ISOs, because C:\ozo-test-profile`0bad\Downloads, the Downloads folder of " + $OtherA + ", who is signed in to this desktop, can't be checked for a junction or symbolic link. An elevated run could follow a link in another account's folder anywhere, such as to a system folder or another computer. Make it an ordinary folder and run this script again. No ISO was built.")
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
        }
        It "uses a desktop account's Downloads folder whose path holds wildcard characters" {
            $OperatorDownloads = Add-FakeProfile -Root (New-TestHost -RootSuffix " [1]") -Sid $OtherA
            $OperatorDownloads | Should -Match "\[1\]"
            Add-FakeExplorer -Sid $OtherA
            & $script:ScriptUnderTest -AD
            Assert-Saved -Downloads $OperatorDownloads
        }
        It "stops a run that would use a Downloads folder outside the TestDrive, so no test can reach a real one" {
            $null = New-TestHost
            # A folder that doesn't exist, beside the TestDrive
            $Env:USERPROFILE = [String]$TestDrive + "-outside"
            { & $script:ScriptUnderTest -AD } | Should -Throw -ExpectedMessage "OZO TEST GUARD: refused the Downloads folder *-outside\Downloads"
            $Env:USERPROFILE = Join-Path -Path $TestDrive -ChildPath "inside"
            $Env:OZOTestRoot = $null
            Try {
                { & $script:ScriptUnderTest -AD } | Should -Throw -ExpectedMessage "OZO TEST GUARD: *"
                # A folder on the network, which starts with the backslash that an unset variable leaves the guard looking for; -WhatIf, so nothing is touched if the guard lets it through
                $Env:USERPROFILE = "\\localhost\OZOTestNoSuchShare"
                { & $script:ScriptUnderTest -AD -WhatIf } | Should -Throw -ExpectedMessage "OZO TEST GUARD: refused the Downloads folder \\localhost\OZOTestNoSuchShare\Downloads"
            } Finally {
                $Env:OZOTestRoot = [String]$TestDrive
            }
        }
    }

    Describe "Write rights in the lab folder warning" {
        It "regression: counts an Allow entry with only access mask bit <Bit> (<Name>) as writing: <Writes>" -ForEach @(
            @{ Bit = "0x2"; Name = "WriteData"; Writes = $true }
            @{ Bit = "0x4"; Name = "AppendData"; Writes = $true }
            @{ Bit = "0x10"; Name = "WriteExtendedAttributes"; Writes = $true }
            @{ Bit = "0x40"; Name = "DeleteSubdirectoriesAndFiles"; Writes = $true }
            @{ Bit = "0x100"; Name = "WriteAttributes"; Writes = $true }
            @{ Bit = "0x10000"; Name = "Delete"; Writes = $true }
            @{ Bit = "0x40000"; Name = "ChangePermissions"; Writes = $true }
            @{ Bit = "0x80000"; Name = "TakeOwnership"; Writes = $true }
            @{ Bit = "0x10000000"; Name = "GENERIC_ALL"; Writes = $true }
            @{ Bit = "0x40000000"; Name = "GENERIC_WRITE"; Writes = $true }
            @{ Bit = "0x1"; Name = "ReadData"; Writes = $false }
            @{ Bit = "0x8"; Name = "ReadExtendedAttributes"; Writes = $false }
            @{ Bit = "0x20"; Name = "ExecuteFile"; Writes = $false }
            @{ Bit = "0x80"; Name = "ReadAttributes"; Writes = $false }
            @{ Bit = "0x20000"; Name = "ReadPermissions"; Writes = $false }
            @{ Bit = "0x100000"; Name = "Synchronize"; Writes = $false }
            @{ Bit = "0x20000000"; Name = "GENERIC_EXECUTE"; Writes = $false }
            @{ Bit = "0x80000000"; Name = "GENERIC_READ"; Writes = $false }
        ) {
            # Check the comment's list against the mask, one bit at a time, for an account that isn't trusted (BUILTIN\Users)
            $Lab = Join-Path -Path $TestDrive -ChildPath ("lab-" + [Guid]::NewGuid().Guid.Substring(0, 8))
            $null = New-Item -ItemType Directory -Path $Lab
            $global:OZOTestMaskSddl = "D:P(A;;" + $Bit + ";;;BU)"
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -eq $Lab } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetSecurityDescriptorSddlForm($global:OZOTestMaskSddl, [System.Security.AccessControl.AccessControlSections]::Access)
                $Security
            }
            $Writers = & {
                . $script:ClassesUnderTest
                [Main]::GetOtherWriters($Lab, "S-1-5-21-1111111111-2222222222-3333333333-1001")
            }
            Remove-Variable -Name OZOTestMaskSddl -Scope Global
            # Determine if the bit grants write
            If ($Writes -eq $true) {
                @($Writers) | Should -Be @("BUILTIN\Users")
            } Else {
                @($Writers).Count | Should -Be 0
            }
        }
        It "ignores <Case>" -ForEach @(
            @{ Case = "a Deny entry with write rights"; Sddl = "D:P(D;;FA;;;BU)" }
            @{ Case = "Administrators, SYSTEM, CREATOR OWNER, OWNER RIGHTS and the operator"; Sddl = "D:P(A;;FA;;;BA)(A;;FA;;;SY)(A;;FA;;;CO)(A;;FA;;;S-1-3-4)(A;;FA;;;S-1-5-21-1111111111-2222222222-3333333333-1001)" }
        ) {
            $Lab = Join-Path -Path $TestDrive -ChildPath ("lab-" + [Guid]::NewGuid().Guid.Substring(0, 8))
            $null = New-Item -ItemType Directory -Path $Lab
            $global:OZOTestMaskSddl = $Sddl
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -eq $Lab } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetSecurityDescriptorSddlForm($global:OZOTestMaskSddl, [System.Security.AccessControl.AccessControlSections]::Access)
                $Security
            }
            $Writers = & {
                . $script:ClassesUnderTest
                [Main]::GetOtherWriters($Lab, "S-1-5-21-1111111111-2222222222-3333333333-1001")
            }
            Remove-Variable -Name OZOTestMaskSddl -Scope Global
            @($Writers).Count | Should -Be 0
        }
    }

    Describe "Linux ISOs" {
        BeforeAll {
            # Add-LinuxFile function; puts the tiny source ISOs and the build files in a test host's lab folder, and sets the table of Linux ISOs to match
            Function Add-LinuxFile {
                Param ([String]$Root)
                $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
                $Image = New-OZOTestISO
                $global:OZOTestLinuxTable = @(
                    (New-OZOTestDefinition -Image $Image)
                    (New-OZOTestDefinition -Image $Image -Distribution "Debian" -Source "debian.iso" -Entry "preseed.cfg" -File "ozo-linux-lab-debian-13-vm.cfg")
                )
                ForEach ($Definition in $global:OZOTestLinuxTable) {
                    [System.IO.File]::WriteAllBytes((Join-Path -Path $Lab -ChildPath ("ISO\" + $Definition.SourceName)), $Image)
                    $null = New-Item -ItemType Directory -Path (Join-Path -Path $Lab -ChildPath ("Builds\" + $Definition.BuildFolder)) -Force
                    [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath ("Builds\" + $Definition.BuildFolder + "\" + @($Definition.Files.Values)[0])), ("build " + $Definition.BuildFolder + "`nkeys=/ozo-root-keys.cfg`n"))
                }
            }
            # New-LinuxHost function; a test host with the Linux files
            Function New-LinuxHost {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive only.')]
                [CmdletBinding()]
                Param ([Boolean]$WithOscdimg = $true, [String]$RootSuffix = "")
                $Root = New-TestHost -WithOscdimg $WithOscdimg -RootSuffix $RootSuffix
                Add-LinuxFile -Root $Root
                return $Root
            }
            # Get-ISOText function; returns a finished ISO in Downloads as text, one character per byte, or an empty string
            Function Get-ISOText {
                Param ([String]$Root, [String]$Distribution)
                $Path = Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\OZO-Linux-Lab-" + $Distribution + ".iso")
                If ((Test-Path -LiteralPath $Path) -eq $false) { return "" }
                return [System.Text.Encoding]::GetEncoding(28591).GetString([System.IO.File]::ReadAllBytes($Path))
            }
            # New-KeyFile function; writes a public key file, generated now, and returns its path
            Function New-KeyFile {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive only.')]
                [CmdletBinding()]
                Param ([String]$Root, [String]$Text = (New-OZOTestKey), [String]$Name = "key.pub")
                $Path = Join-Path -Path $Root -ChildPath $Name
                [System.IO.File]::WriteAllText($Path, $Text)
                return $Path
            }
            # Assert-NothingBuilt function; asserts that no ISO, unfinished or finished, and no staging folder is left, and the exit code is 1
            Function Assert-NothingBuilt {
                Param ([String]$Root)
                @(Get-ChildItem -LiteralPath $Root -Recurse -Filter "OZO-*.iso" -Force).Count | Should -Be 0
                @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
                $global:LASTEXITCODE | Should -Be 1
            }
        }
        BeforeEach {
            $global:LASTEXITCODE = -1
            # Moves of ISOs are real, and the fake oscdimg writes one
            Mock -CommandName Move-Item -ParameterFilter { "$LiteralPath" -like "*.iso" } -MockWith { [System.IO.File]::Move([String]$LiteralPath, [String]$Destination) }
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\oscdimg.exe" } -MockWith {
                If ("$ArgumentList" -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }
                [PSCustomObject]@{ ExitCode = $global:OZOTestExitCode }
            }
        }

        Describe "What is built" {
            It "builds <Expected> with <Case>" -ForEach @(
                @{ Case = "no switch"; Arguments = @{}; Expected = "AD-Lab-Windows-Client,AD-Lab-Windows-Server,Linux-Lab-AlmaLinux,Linux-Lab-Debian" }
                @{ Case = "both switches"; Arguments = @{ AD = $true; Linux = $true }; Expected = "AD-Lab-Windows-Client,AD-Lab-Windows-Server,Linux-Lab-AlmaLinux,Linux-Lab-Debian" }
                @{ Case = "-AD"; Arguments = @{ AD = $true }; Expected = "AD-Lab-Windows-Client,AD-Lab-Windows-Server" }
                @{ Case = "-Linux"; Arguments = @{ Linux = $true }; Expected = "Linux-Lab-AlmaLinux,Linux-Lab-Debian" }
            ) {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest @Arguments
                $global:LASTEXITCODE | Should -Be 0
                (@(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") | ForEach-Object { $_.BaseName -replace "^OZO-", "" } | Sort-Object) -join ",") | Should -Be $Expected
                # Nothing is left in Mount or, but for the source ISOs, in ISO
                @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
                @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO") -Filter "OZO-*").Count | Should -Be 0
            }
            It "builds nothing with -WhatIf, and says so for all four" {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest -WhatIf
                $global:LASTEXITCODE | Should -Be 0
                @($global:OZOTestLog | Where-Object { $_.Message -like "* results: not built, because -WhatIf*" }).Count | Should -Be 4
                $global:OZOTestStaging.Count | Should -Be 0
                @(Get-ChildItem -LiteralPath $Root -Recurse -Filter "OZO-*.iso").Count | Should -Be 0
            }
            It "builds the Linux ISOs without oscdimg, and still reports the Windows ones as failures" {
                $Root = New-LinuxHost -WithOscdimg $false
                & $script:ScriptUnderTest
                $global:LASTEXITCODE | Should -Be 1
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: Success"
                Get-LogText | Should -Match "OZO-Linux-Lab-Debian results: Success"
                Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: .*oscdimg.exe not found"
                (Get-ISOText -Root $Root -Distribution "Debian").Length | Should -Be (41 * 2048)
            }
            It "regression: warns once with -Linux alone, but still builds, when other accounts can change the Mount folder (D25, Contesta C8)" {
                $Root = New-LinuxHost
                $Mount = Join-Path -Path $Root -ChildPath "ozo-lab\Mount"
                Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -eq $Mount } -MockWith {
                    $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                    $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"), "FullControl", "Allow"))
                    $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11"), "Modify", "ContainerInherit,ObjectInherit", "None", "Allow"))
                    $Security
                }
                $global:LASTEXITCODE = -1
                & $script:ScriptUnderTest -Linux
                $Warning = @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" })
                $Warning.Count | Should -Be 1
                $Warning[0].Message | Should -Match ([Regex]::Escape($Mount + " can be changed by "))
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: Success"
                Get-LogText | Should -Match "OZO-Linux-Lab-Debian results: Success"
                $global:LASTEXITCODE | Should -Be 0
            }
            It "builds the Windows ISOs and the other Linux ISO when one Linux ISO fails, and exits with 1" {
                $Root = New-LinuxHost
                Remove-Item -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\almalinux.iso")
                & $script:ScriptUnderTest
                $global:LASTEXITCODE | Should -Be 1
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: .*almalinux\.iso does not exist; run ozo-lab-implement-prerequisites"
                @($global:OZOTestLog | Where-Object { $_.Message -like "*AlmaLinux results:*" }).Level | Should -Be "Error"
                ForEach ($Label in @("OZO-AD-Lab-Windows-Client", "OZO-AD-Lab-Windows-Server", "OZO-Linux-Lab-Debian")) { Get-LogText | Should -Match ($Label + " results: Success") }
            }
            It "regression: fails a Linux ISO when a folder has its name in Downloads, with a key: <Key>, and exits with 1" -ForEach @(@{ Key = $false }, @{ Key = $true }) {
                $Root = New-LinuxHost
                $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-Linux-Lab-Debian.iso"
                $null = New-Item -ItemType Directory -Path $Existing
                $Arguments = @{ Linux = $true }
                If ($Key -eq $true) { $Arguments.PublicKeyPath = (New-KeyFile -Root $Root) }
                & $script:ScriptUnderTest @Arguments
                $global:LASTEXITCODE | Should -Be 1
                $Results = @($global:OZOTestLog | Where-Object { $_.Message -like "OZO-Linux-Lab-Debian results:*" })
                $Results.Count | Should -Be 1
                $Results[0].Level | Should -Be "Error"
                $Results[0].Message | Should -Be ("OZO-Linux-Lab-Debian results: Not built or saved, because " + $Existing + " is a folder, not an ISO; move, rename or delete the folder and run this script again")
                @($global:OZOTestStaging | Where-Object { $_.Path -like "*OZO-Linux-Lab-Debian.staging" }).Count | Should -Be 0
                @(Get-ChildItem -LiteralPath $Existing -Force).Count | Should -Be 0
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: .*Success"
            }
            It "skips a Linux ISO that already exists in Downloads when no key is given, and exits with 0" {
                $Root = New-LinuxHost
                $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-Linux-Lab-Debian.iso"
                Set-Content -LiteralPath $Existing -Value "earlier run"
                & $script:ScriptUnderTest -Linux
                $global:LASTEXITCODE | Should -Be 0
                Get-LogText | Should -Match ([Regex]::Escape("OZO-Linux-Lab-Debian results: Skipped, because " + $Existing + " already exists"))
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: Success"
                Get-Content -LiteralPath $Existing | Should -Be "earlier run"
            }
            It "works in folders whose names hold [ and ]" {
                $null = New-LinuxHost -RootSuffix " [1]"
                & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $TestDrive)
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: .*Success"
                $global:LASTEXITCODE | Should -Be 0
            }
        }

        Describe "What is in a Linux ISO" {
            It "has the build file under the installer's name, the menu without ozo.rootkey, and no key, when none is given" {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest -Linux
                $AlmaLinux = Get-ISOText -Root $Root -Distribution "AlmaLinux"
                $AlmaLinux | Should -Match "ks\.cfg\x00+build AlmaLinux\n"
                $AlmaLinux | Should -Match "linux /vmlinuz quiet\nfor AlmaLinux\n"
                $Debian = Get-ISOText -Root $Root -Distribution "Debian"
                $Debian | Should -Match "preseed\.cfg\x00+build Debian\n"
                ForEach ($Text in @($AlmaLinux, $Debian)) {
                    $Text | Should -Not -Match "ozo\.rootkey"
                    $Text | Should -Not -Match "\x00ozo-root-keys|[0-9A-F]ozo-root-keys"
                }
            }
            It "has the key after the build file, and ozo.rootkey=1 on the boot line, in both ISOs, when a key is given" {
                $Root = New-LinuxHost
                $Path = New-KeyFile -Root $Root -Text ("# mine`r`n" + (New-OZOTestKey -Comment " user@host") + "`r`n`r`n" + (New-OZOTestKey -Type "ssh-rsa" -Comment " user@host"))
                & $script:ScriptUnderTest -Linux -PublicKeyPath $Path
                $global:LASTEXITCODE | Should -Be 0
                $Keys = [Regex]::Escape((New-OZOTestKey -Comment "") + " ozo-lab-operator`n" + (New-OZOTestKey -Type "ssh-rsa" -Comment "") + " ozo-lab-operator`n")
                ForEach ($Distribution in @("AlmaLinux", "Debian")) {
                    $Text = Get-ISOText -Root $Root -Distribution $Distribution
                    $Text | Should -MatchExactly ("build " + $Distribution + "\n(?s).*[0-9A-F]ozo-root-keys\.cfg\x00+" + $Keys + "\x00*070701[0-9A-F]+TRAILER!!!")
                    $Text | Should -Match "linux /vmlinuz ozo\.rootkey=1 quiet\n"
                    $Text | Should -Not -Match "user@host|# mine"
                }
                # The full path and the fingerprints are logged
                Get-LogText | Should -Match ([Regex]::Escape("Using the public key file " + $Path + ": SHA256:YthoqqPw5H4RhXXx+9sqFPG+OqJfZziHaX63QZrI0kw, SHA256:bsU9M0Svy44RNoPMVQMgjWHtjLaLl65O923vIpZCyyU"))
                Get-LogText | Should -Match "OZO-Linux-Lab-Debian results: Added root's SSH key SHA256:Ythoqq.*;Success"
            }
            It "uses the key as it was when it was first read, though the file changes during the run" {
                $Root = New-LinuxHost
                $global:OZOTestKeyPath = New-KeyFile -Root $Root
                # The staging folder's check runs after the key is read and before the archive is built
                Mock -CommandName Set-Acl -MockWith { [System.IO.File]::WriteAllText($global:OZOTestKeyPath, "changed") }
                [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\stray.txt"), "x")
                Mock -CommandName New-OZOLogger -MockWith {
                    $Logger = [PSCustomObject]@{}
                    $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ([String]$Message, [String]$Level) $global:OZOTestLog.Add([PSCustomObject]@{ Level = $Level; Message = $Message }); If ($Message -like "Using the public key file*") { [System.IO.File]::WriteAllText($global:OZOTestKeyPath, "changed") } }
                    $Logger
                }
                & $script:ScriptUnderTest -Linux -PublicKeyPath $global:OZOTestKeyPath
                [System.IO.File]::ReadAllText($global:OZOTestKeyPath) | Should -Be "changed"
                (Get-ISOText -Root $Root -Distribution "AlmaLinux") | Should -MatchExactly ([Regex]::Escape((New-OZOTestKey -Comment "") + " ozo-lab-operator`n"))
                Remove-Variable -Name OZOTestKeyPath -Scope Global
            }
            It "ignores any other file in the build folder, and warns" {
                $Root = New-LinuxHost
                $null = New-Item -ItemType Directory -Path (Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\old")
                # A stray copy isn't checked either, so its Windows line endings don't matter
                [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\Copy of preseed.cfg"), "stray`r`n")
                [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\old\ozo-linux-lab-debian-13-vm.cfg"), "stray`r`n")
                & $script:ScriptUnderTest -Linux
                $global:LASTEXITCODE | Should -Be 0
                Get-ISOText -Root $Root -Distribution "Debian" | Should -Not -Match "stray"
                $Warnings = @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" } | ForEach-Object { $_.Message })
                $Warnings | Should -Be @(
                    ("OZO-Linux-Lab-Debian: Ignoring " + (Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\Copy of preseed.cfg") + ", which the ISO doesn't use"),
                    ("OZO-Linux-Lab-Debian: Ignoring " + (Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\old\ozo-linux-lab-debian-13-vm.cfg") + ", which the ISO doesn't use")
                )
            }
            It "gives the ISO its permissions in the lab's ISO folder, before it moves to Downloads, and unblocks it there" {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest -Linux
                $InLab = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-Linux-Lab-Debian.iso"
                Should -Invoke -CommandName Set-Acl -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $InLab -and $AclObject.AreAccessRulesProtected -eq $true }
                Should -Invoke -CommandName Unblock-File -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $InLab }
                @($global:OZOTestStaging | Where-Object { $_.Path -like "*OZO-Linux-Lab-Debian.staging" -and $_.AdminOnly -eq $true }).Count | Should -Be 1
            }
        }

        Describe "Refusals" {
            It "leaves no ISO, finished or not, and exits with 1, when <Case>" -ForEach @(
                @{ Case = "the source ISO isn't the pinned one"; Message = "almalinux\.iso isn't the pinned ISO, the only version"; Break = { Param ($Root) $Path = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\almalinux.iso"; $Bytes = [System.IO.File]::ReadAllBytes($Path); $Bytes[81919] = $Bytes[81919] -bxor 1; [System.IO.File]::WriteAllBytes($Path, $Bytes) } }
                @{ Case = "the source ISO is missing"; Message = "almalinux\.iso does not exist"; Break = { Param ($Root) Remove-Item -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\almalinux.iso") } }
                @{ Case = "the source ISO is empty"; Message = "almalinux\.iso isn't the pinned ISO"; Break = { Param ($Root) [System.IO.File]::WriteAllBytes((Join-Path -Path $Root -ChildPath "ozo-lab\ISO\almalinux.iso"), [Byte[]]@()) } }
                @{ Case = "the ISO's menu isn't as expected"; Message = "Failed to customize a copy of .*copies of its boot menu"; Break = { $global:OZOTestLinuxTable[0].MenuCount = 3 } }
                @{ Case = "the build folder is missing"; Message = "Builds\\AlmaLinux does not exist, because the lab folder is from an earlier version"; Break = { Param ($Root) Remove-Item -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux") -Recurse } }
                @{ Case = "the build file is missing"; Message = "Builds\\AlmaLinux\\ozo-linux-lab-almalinux-10-vm\.cfg does not exist"; Break = { Param ($Root) Remove-Item -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg") } }
                @{ Case = "the build file is empty"; Message = "Builds\\AlmaLinux\\ozo-linux-lab-almalinux-10-vm\.cfg is empty"; Break = { Param ($Root) [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"), "") } }
                @{ Case = "the build file has a carriage return"; Message = "Builds\\AlmaLinux\\ozo-linux-lab-almalinux-10-vm\.cfg has Windows line endings"; Break = { Param ($Root) [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"), "a`nb`r`n") } }
                @{ Case = "the build file has a UTF-8 byte-order mark"; Message = "Builds\\AlmaLinux\\ozo-linux-lab-almalinux-10-vm\.cfg starts with a byte-order mark"; Break = { Param ($Root) [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"), "a", [System.Text.UTF8Encoding]::new($true)) } }
                @{ Case = "the build file is UTF-16"; Message = "Builds\\AlmaLinux\\ozo-linux-lab-almalinux-10-vm\.cfg starts with a byte-order mark"; Break = { Param ($Root) [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"), "a", [System.Text.Encoding]::Unicode) } }
                @{ Case = "the Mount folder is missing"; Message = "Mount does not exist; run ozo-lab-implement-prerequisites"; Break = { Param ($Root) Remove-Item -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount"); $global:OZOTestRoot = $Root } }
            ) {
                $Root = New-LinuxHost
                # Leave only AlmaLinux in the table
                $global:OZOTestLinuxTable = @($global:OZOTestLinuxTable[0])
                . $Break $Root
                & $script:ScriptUnderTest -Linux
                Get-LogText | Should -Match ("OZO-Linux-Lab-AlmaLinux results: .*" + $Message)
                Get-LogText | Should -Not -Match "Success"
                If ($null -ne $global:OZOTestRoot) { $null = New-Item -ItemType Directory -Path (Join-Path -Path $global:OZOTestRoot -ChildPath "ozo-lab\Mount"); Remove-Variable -Name OZOTestRoot -Scope Global }
                Assert-NothingBuilt -Root $Root
            }
            It "checks the customized copy, and leaves no ISO when the check fails" {
                $Root = New-LinuxHost
                # A third copy of the new menu is already in the source ISO, which only the check at the end can notice
                $Image = New-OZOTestISO
                $NewMenu = [System.Text.Encoding]::ASCII.GetBytes(("linux /vmlinuz quiet`nfor AlmaLinux`n").PadRight(270, [Char]10))
                [Array]::Copy($NewMenu, 0, $Image, 29 * 2048, 270)
                [System.IO.File]::WriteAllBytes((Join-Path -Path $Root -ChildPath "ozo-lab\ISO\almalinux.iso"), $Image)
                $global:OZOTestLinuxTable = @(, (New-OZOTestDefinition -Image $Image))
                & $script:ScriptUnderTest -Linux
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: Failed to customize a copy of .* the customized ISO's boot menu is wrong"
                Assert-NothingBuilt -Root $Root
            }
            It "refuses a junction in the build folder, and reads nothing from it" {
                $Root = New-LinuxHost
                $Target = Join-Path -Path $Root -ChildPath "elsewhere"
                $null = New-Item -ItemType Directory -Path $Target
                $Link = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\link"
                $null = New-Item -ItemType Junction -Path $Link -Target $Target
                & $script:ScriptUnderTest -Linux
                Get-LogText | Should -Match ([Regex]::Escape("OZO-Linux-Lab-AlmaLinux results: " + $Link + " is a junction or symbolic link"))
                @($global:OZOTestRoboCopy | Where-Object { $_ -like "*Builds\AlmaLinux*" }).Count | Should -Be 0
                Get-ISOText -Root $Root -Distribution "AlmaLinux" | Should -Be ""
                $global:LASTEXITCODE | Should -Be 1
                [System.IO.Directory]::Delete($Link)
            }
            It "removes a staging folder, and the unfinished ISO in it, left by an interrupted run, and builds the ISO" {
                $Root = New-LinuxHost
                $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-Linux-Lab-Debian.staging"
                $null = New-Item -ItemType Directory -Path $Staging
                Set-Content -LiteralPath (Join-Path -Path $Staging -ChildPath "OZO-Linux-Lab-Debian.iso") -Value "interrupted"
                & $script:ScriptUnderTest -Linux
                Get-LogText | Should -Match "OZO-Linux-Lab-Debian results: Removing the staging folder .*;Success"
                (Get-ISOText -Root $Root -Distribution "Debian").Length | Should -Be (41 * 2048)
            }
            It "checks the staged copy, not Builds, which the operator can change during the run" {
                $Root = New-LinuxHost
                # The staged copy is bad though the file in Builds is good, as it is if the operator swaps it after the copy
                Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\Robocopy.exe" } -MockWith {
                    If ("$ArgumentList" -match '^"(.+?)" "(.+?)" ') {
                        $null = [System.IO.Directory]::CreateDirectory($Matches[2])
                        [System.IO.File]::WriteAllText((Join-Path -Path $Matches[2] -ChildPath "ozo-linux-lab-debian-13-vm.cfg"), "bad`r`n")
                    }
                    [PSCustomObject]@{ ExitCode = 1 }
                }
                $global:OZOTestLinuxTable = @($global:OZOTestLinuxTable[1])
                & $script:ScriptUnderTest -Linux
                Get-LogText | Should -Match "ozo-linux-lab-debian-13-vm\.cfg has Windows line endings"
                Assert-NothingBuilt -Root $Root
            }
            It "reads the staged copy, never Builds, after the copy" {
                $Root = New-LinuxHost
                $global:OZOTestBuildFile = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\ozo-linux-lab-debian-13-vm.cfg"
                # The operator swaps the file while robocopy runs, just after it is copied
                Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\Robocopy.exe" } -MockWith {
                    If ("$ArgumentList" -match '^"(.+?)" "(.+?)" ') {
                        $null = [System.IO.Directory]::CreateDirectory($Matches[2])
                        ForEach ($File in [System.IO.Directory]::GetFiles($Matches[1])) { [System.IO.File]::Copy($File, (Join-Path -Path $Matches[2] -ChildPath ([System.IO.Path]::GetFileName($File)))) }
                    }
                    [System.IO.File]::WriteAllText($global:OZOTestBuildFile, "swapped`n")
                    [PSCustomObject]@{ ExitCode = 1 }
                }
                $global:OZOTestLinuxTable = @($global:OZOTestLinuxTable[1])
                & $script:ScriptUnderTest -Linux
                Get-ISOText -Root $Root -Distribution "Debian" | Should -Match "preseed\.cfg\x00+build Debian\n"
                Remove-Variable -Name OZOTestBuildFile -Scope Global
            }
        }

        Describe "Public key" {
            It "fails, naming the file to delete, when a key is given and the ISO already exists in <Where>" -ForEach @(@{ Where = "Downloads"; Folder = "Users\tester\Downloads" }, @{ Where = "the lab's ISO folder"; Folder = "ozo-lab\ISO" }) {
                $Root = New-LinuxHost
                $Existing = Join-Path -Path $Root -ChildPath ($Folder + "\OZO-Linux-Lab-Debian.iso")
                Set-Content -LiteralPath $Existing -Value "earlier run"
                & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $Root)
                $global:LASTEXITCODE | Should -Be 1
                Get-LogText | Should -Match ([Regex]::Escape("OZO-Linux-Lab-Debian results: Not built, because " + $Existing + " already exists and may not have the key given with -PublicKeyPath; delete it and run this script again"))
                Get-LogText | Should -Not -Match "Skipped"
                Get-Content -LiteralPath $Existing | Should -Be "earlier run"
                # An ISO kept by an earlier run is left as it is, because it may hold another key or none
                Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Existing }
                Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Existing }
                Should -Invoke -CommandName Set-Acl -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Existing }
                # It isn't built anyway, only to fail at the end
                @($global:OZOTestStaging | Where-Object { $_.Path -like "*OZO-Linux-Lab-Debian.staging" }).Count | Should -Be 0
                Get-LogText | Should -Not -Match "Kept the finished ISO"
                Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-Linux-Lab-Debian.iso") | Should -Be ($Folder -eq "ozo-lab\ISO")
                # The other Linux ISO is still built
                Get-LogText | Should -Match "OZO-Linux-Lab-AlmaLinux results: .*Success"
            }
            It "names both files when the ISO exists in both places" {
                $Root = New-LinuxHost
                ForEach ($Folder in @("Users\tester\Downloads", "ozo-lab\ISO")) { Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath ($Folder + "\OZO-Linux-Lab-Debian.iso")) -Value "earlier run" }
                & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $Root)
                $Results = @($global:OZOTestLog | Where-Object { $_.Message -like "OZO-Linux-Lab-Debian results:*" })[0].Message
                [Regex]::Matches($Results, "delete it").Count | Should -Be 2
                # It isn't built anyway
                @($global:OZOTestStaging | Where-Object { $_.Path -like "*OZO-Linux-Lab-Debian.staging" }).Count | Should -Be 0
                $Results | Should -Not -Match "Kept the finished ISO"
            }
            It "refuses a Downloads folder that is a junction when a key is given, and builds nothing" {
                $Root = New-LinuxHost
                $Downloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
                [System.IO.Directory]::Move($Downloads, ($Root + "\Elsewhere"))
                $null = New-Item -ItemType Junction -Path $Downloads -Value ($Root + "\Elsewhere")
                Try {
                    & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $Root)
                } Finally {
                    # Remove the junction, so nothing follows it
                    [System.IO.Directory]::Delete($Downloads)
                }
                ForEach ($Distribution in @("AlmaLinux", "Debian")) {
                    Get-LogText | Should -Match ([Regex]::Escape("OZO-Linux-Lab-" + $Distribution + " results: " + $Downloads + " is a junction or symbolic link (a reparse point), so the ISO isn't saved in " + $Downloads))
                }
                $global:OZOTestStaging.Count | Should -Be 0
                Assert-NothingBuilt -Root $Root
            }
            It "stops the whole run, Windows ISOs included, showing none of the content, when the file <Case>" -ForEach @(
                @{ Case = "holds a private key"; Reason = "line 1 starts a private key"; Make = { "-----BEGIN OPENSSH PRIV" + "ATE KEY-----`nMARKER`n" } }
                @{ Case = "holds a good key and a bad line"; Reason = "line 2 isn't an OpenSSH public key"; Make = { (New-OZOTestKey) + "`nMARKER" } }
                @{ Case = "is empty"; Reason = "it has no public key"; Make = { "" } }
                @{ Case = "is too long"; Reason = "longer than 16 KB"; Make = { "MARKER" * 5000 } }
            ) {
                $Root = New-LinuxHost
                $Text = . $Make
                $Path = New-KeyFile -Root $Root -Text $Text
                & $script:ScriptUnderTest -PublicKeyPath $Path
                Assert-NothingBuilt -Root $Root
                $global:OZOTestStaging.Count | Should -Be 0
                Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
                $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
                $Errors.Count | Should -Be 1
                $Errors[0].Message | Should -Match ([Regex]::Escape("The public key file " + $Path + " can't be used: ") + ".*" + $Reason)
                Get-LogText | Should -Not -Match "MARKER|AAAA"
            }
            It "refuses a path that <Case>, without <Hidden>, and stops the whole run" -ForEach @(
                @{ Case = "is a pasted key"; Hidden = "showing it"; Make = { New-OZOTestKey -Comment " MARKER" }; Reason = "takes the path of a file, not the key itself" }
                @{ Case = "is a pasted key with options"; Hidden = "showing it"; Make = { 'from="MARKER" ' + (New-OZOTestKey) }; Reason = "takes the path of a file, not the key itself" }
                @{ Case = "is a pasted private key"; Hidden = "showing it"; Make = { "-----BEGIN OPENSSH PRIV" + "ATE KEY-----`nMARKER" }; Reason = "takes the path of a file, not the key itself" }
                @{ Case = "is a long run of base64"; Hidden = "showing it"; Make = { "MARKER" * 20 }; Reason = "takes the path of a file, not the key itself" }
                @{ Case = "is on the network"; Hidden = "touching it"; Make = { "\\MARKER\share\key.pub" }; Reason = "must be on this computer" }
                @{ Case = "is on the network, with forward slashes"; Hidden = "touching it"; Make = { "//MARKER/share/key.pub" }; Reason = "must be on this computer" }
                @{ Case = "is on the network, with its provider"; Hidden = "touching it"; Make = { "Microsoft.PowerShell.Core\FileSystem::\\MARKER\share\key.pub" }; Reason = "must be on this computer" }
                @{ Case = "is a device"; Hidden = "touching it"; Make = { "\\.\C:\MARKER" }; Reason = "must be on this computer" }
                @{ Case = "is in the registry"; Hidden = "reading it"; Make = { "HKCU:\MARKER" }; Reason = "the path isn't valid" }
                @{ Case = "is on a drive that doesn't exist"; Hidden = "showing it"; Make = { "MARKER:\key.pub" }; Reason = "the path isn't valid" }
                @{ Case = "is empty, as an unset variable is"; Hidden = "building keyless ISOs"; Make = { "" }; Reason = "the path is empty" }
            ) {
                $Root = New-LinuxHost
                $Value = . $Make
                & $script:ScriptUnderTest -PublicKeyPath $Value
                Assert-NothingBuilt -Root $Root
                $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
                $Errors.Count | Should -Be 1
                $Errors[0].Message | Should -Match ("^The public key file given with -PublicKeyPath can't be used: .*" + $Reason)
                Get-LogText | Should -Not -Match "MARKER|AAAA"
            }
            It "refuses a drive letter that leads to the network, given as <Case>" -ForEach @(
                @{ Case = "a full path"; Relative = $false }
                @{ Case = "a relative path"; Relative = $true }
            ) {
                $Root = New-LinuxHost
                $Path = New-KeyFile -Root $Root
                If ($Relative -eq $true) { $Path = "key.pub" }
                Push-Location -LiteralPath $Root
                Try { & $script:NetworkUnderTest -PublicKeyPath $Path } Finally { Pop-Location }
                Get-LogText | Should -Match ([Regex]::Escape("The public key file given with -PublicKeyPath can't be used: the file must be on this computer, not on the network. No ISO was built."))
                Assert-NothingBuilt -Root $Root
            }
            It "names a file that doesn't exist, and a folder" -ForEach @("missing.pub", "Users") {
                $Root = New-LinuxHost
                $Path = Join-Path -Path $Root -ChildPath $_
                & $script:ScriptUnderTest -PublicKeyPath $Path
                Get-LogText | Should -Match ([Regex]::Escape("The public key file " + $Path + " can't be used: the file doesn't exist. No ISO was built."))
                Assert-NothingBuilt -Root $Root
            }
            It "resolves a relative path against PowerShell's location" {
                $Root = New-LinuxHost
                $Path = New-KeyFile -Root $Root
                Push-Location -LiteralPath $Root
                Try { & $script:ScriptUnderTest -Linux -PublicKeyPath ".\key.pub" } Finally { Pop-Location }
                Get-LogText | Should -Match ([Regex]::Escape("Using the public key file " + $Path + ": SHA256:"))
                $global:LASTEXITCODE | Should -Be 0
            }
            It "refuses a file that another program has locked, without showing the system's error" {
                $Root = New-LinuxHost
                $Path = New-KeyFile -Root $Root
                $Lock = [System.IO.File]::Open($Path, "Open", "ReadWrite", "None")
                Try { & $script:ScriptUnderTest -PublicKeyPath $Path } Finally { $Lock.Dispose() }
                Get-LogText | Should -Match ([Regex]::Escape("The public key file " + $Path + " can't be used: it couldn't be read."))
                Assert-NothingBuilt -Root $Root
            }
            It "with -AD only, ignores <Case>: it isn't read, checked or shown, and the log says once that it is ignored (D14)" -ForEach @(
                @{ Case = "a bad key file"; Make = { Param ($Root) New-KeyFile -Root $Root -Text "MARKER" } }
                @{ Case = "a path that doesn't exist"; Make = { "Z:\MARKER\key.pub" } }
                @{ Case = "a network path"; Make = { "\\MARKER\share\key.pub" } }
                @{ Case = "an empty path"; Make = { "" } }
            ) {
                $Root = New-LinuxHost
                $Value = . $Make $Root
                & $script:ScriptUnderTest -AD -PublicKeyPath $Value
                $global:LASTEXITCODE | Should -Be 0
                Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Success"
                Get-LogText | Should -Not -Match "MARKER"
                $Mentions = @($global:OZOTestLog | Where-Object { $_.Message -match "key" })
                $Mentions.Count | Should -Be 1
                $Mentions[0].Message | Should -Be "Ignoring -PublicKeyPath, because only the Windows ISOs are to be built, and they don't take an SSH key."
                $Mentions[0].Level | Should -Be "Warning"
            }
            It "doesn't say that a key is ignored with <Case>" -ForEach @(
                @{ Case = "-AD and no key"; Arguments = @{ AD = $true }; Key = $false }
                @{ Case = "-Linux and a key"; Arguments = @{ Linux = $true }; Key = $true }
                @{ Case = "both switches and a key"; Arguments = @{ AD = $true; Linux = $true }; Key = $true }
                @{ Case = "neither switch and a key"; Arguments = @{}; Key = $true }
            ) {
                $Root = New-LinuxHost
                If ($Key -eq $true) { $Arguments = $Arguments + @{ PublicKeyPath = (New-KeyFile -Root $Root) } }
                & $script:ScriptUnderTest @Arguments
                $global:LASTEXITCODE | Should -Be 0
                Get-LogText | Should -Not -Match "Ignoring"
            }
            It "refuses a build file that doesn't handle a key, when one is given, and builds it when none is" {
                $Root = New-LinuxHost
                $File = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"
                [System.IO.File]::WriteAllText($File, "an earlier release`n")
                $global:OZOTestLinuxTable = @($global:OZOTestLinuxTable[0])
                & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $Root)
                Get-LogText | Should -Match ([Regex]::Escape($File + " doesn't add an SSH key"))
                Get-LogText | Should -Not -Match "Added root's"
                Assert-NothingBuilt -Root $Root
                & $script:ScriptUnderTest -Linux
                $global:LASTEXITCODE | Should -Be 0
            }
            It "doesn't say the key was added when the ISO fails its check" {
                $Root = New-LinuxHost
                $global:OZOTestLinuxTable[0].MenuCount = 3
                & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $Root)
                @($global:OZOTestLog | Where-Object { $_.Message -like "OZO-Linux-Lab-AlmaLinux results:*Added*" }).Count | Should -Be 0
                @($global:OZOTestLog | Where-Object { $_.Message -like "OZO-Linux-Lab-Debian results:*Added*" }).Count | Should -Be 1
            }
            It "warns about a short RSA key" {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest -Linux -PublicKeyPath (New-KeyFile -Root $Root -Text (New-OZOTestKey -Type "ssh-rsa" -Bits 2048))
                @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" -and $_.Message -like "*line 1 is an RSA key of 2048 bits*" }).Count | Should -Be 1
                $global:LASTEXITCODE | Should -Be 0
            }
        }

        Describe "Several public key files (1.2.0)" {
            BeforeAll {
                # Get-NumberedKey function; returns an Ed25519 key line that differs for each number, with a comment
                Function Get-NumberedKey {
                    Param ([Int32]$Number, [String]$Comment = " someone@example")
                    New-OZOTestKey -Fields (, [Byte[]]@(1..32 | ForEach-Object { ($_ + $Number) % 256 })) -Comment $Comment
                }
                # Get-KeyBlock function; returns the key file that an ISO gets for key lines, one line each with the script's comment, as a pattern
                Function Get-KeyBlock {
                    Param ([String[]]$Line)
                    [Regex]::Escape((($Line | ForEach-Object { ($_ -replace " [^ ]+$", "") + " ozo-lab-operator`n" }) -join ""))
                }
                # Get-Fingerprint function; returns a key line's SHA-256 fingerprint as ssh-keygen shows it, worked out here rather than by the script
                Function Get-Fingerprint {
                    Param ([String]$Line)
                    $SHA256 = [System.Security.Cryptography.SHA256]::Create()
                    Try { "SHA256:" + [Convert]::ToBase64String($SHA256.ComputeHash([Convert]::FromBase64String($Line.Split(" ")[1]))).TrimEnd("=") } Finally { $SHA256.Dispose() }
                }
                # Get-KeyLog function; returns the log's lines about key files, with their levels, in order
                Function Get-KeyLog {
                    @($global:OZOTestLog | Where-Object { $_.Message -like "*public key file*" } | ForEach-Object { $_.Level + ": " + $_.Message })
                }
            }
            It "adds the keys of two files to both ISOs, and logs each file with its own fingerprints and warnings" {
                $Root = New-LinuxHost
                $Mine = New-KeyFile -Root $Root -Name "mine.pub" -Text (New-OZOTestKey -Type "ssh-rsa" -Bits 2048)
                $Agents = New-KeyFile -Root $Root -Name "agents.pub" -Text ((New-OZOTestKey) + "`n" + (Get-NumberedKey -Number 1))
                & $script:ScriptUnderTest -Linux -PublicKeyPath $Mine, $Agents
                $global:LASTEXITCODE | Should -Be 0
                ForEach ($Distribution in @("AlmaLinux", "Debian")) {
                    Get-ISOText -Root $Root -Distribution $Distribution | Should -MatchExactly ("[0-9A-F]ozo-root-keys\.cfg\x00+" + (Get-KeyBlock -Line @((New-OZOTestKey -Type "ssh-rsa" -Bits 2048), (New-OZOTestKey), (Get-NumberedKey -Number 1))) + "\x00*070701")
                }
                $Fingerprints = @((New-OZOTestKey -Type "ssh-rsa" -Bits 2048), (New-OZOTestKey), (Get-NumberedKey -Number 1) | ForEach-Object { Get-Fingerprint -Line $_ })
                Get-KeyLog | Should -Be @(
                    ("Information: Using the public key file " + $Mine + ": " + $Fingerprints[0])
                    ("Warning: The public key file " + $Mine + ": line 1 is an RSA key of 2048 bits, which is shorter than the 3072 bits recommended today")
                    ("Information: Using the public key file " + $Agents + ": " + $Fingerprints[1] + ", " + $Fingerprints[2])
                )
                Get-LogText | Should -Match ([Regex]::Escape("OZO-Linux-Lab-Debian results: Added root's SSH key " + ($Fingerprints -join ", ")))
            }
            It "adds a key once when <Case>" -ForEach @(
                @{ Case = "two files hold it, with different comments"; Second = { Param ($Root) New-KeyFile -Root $Root -Name "colleague.pub" -Text ((New-OZOTestKey -Comment " colleague@host") + "`n" + (Get-NumberedKey -Number 1)) }; Expected = 2 }
                @{ Case = "the same path is given twice"; Second = { Param ($Root) Join-Path -Path $Root -ChildPath "mine.pub" }; Expected = 1 }
            ) {
                $Root = New-LinuxHost
                $First = New-KeyFile -Root $Root -Name "mine.pub"
                $Second = . $Second $Root $First
                & $script:ScriptUnderTest -Linux -PublicKeyPath $First, $Second
                $global:LASTEXITCODE | Should -Be 0
                $Lines = @((New-OZOTestKey), (Get-NumberedKey -Number 1))[0..($Expected - 1)]
                Get-ISOText -Root $Root -Distribution "Debian" | Should -MatchExactly ("[0-9A-F]ozo-root-keys\.cfg\x00+" + (Get-KeyBlock -Line $Lines) + "\x00*070701")
                # Each file is still logged, and nothing is said about the repeat
                Get-KeyLog | Should -Be @(
                    ("Information: Using the public key file " + $First + ": " + (Get-Fingerprint -Line (New-OZOTestKey)))
                    ("Information: Using the public key file " + $Second + ": " + ((@((New-OZOTestKey), (Get-NumberedKey -Number 1))[0..($Expected - 1)] | ForEach-Object { Get-Fingerprint -Line $_ }) -join ", "))
                )
            }
            It "allows 10 different keys across the files once repeats are dropped" {
                $Root = New-LinuxHost
                $Six = New-KeyFile -Root $Root -Name "six.pub" -Text ((1..6 | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
                $FourNew = New-KeyFile -Root $Root -Name "four.pub" -Text ((5..10 | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
                & $script:ScriptUnderTest -Linux -PublicKeyPath $Six, $FourNew
                $global:LASTEXITCODE | Should -Be 0
                Get-ISOText -Root $Root -Distribution "Debian" | Should -MatchExactly ("[0-9A-F]ozo-root-keys\.cfg\x00+" + (Get-KeyBlock -Line @(1..10 | ForEach-Object { Get-NumberedKey -Number $_ })) + "\x00*070701")
            }
            It "refuses 11 different keys across the files, though each has fewer than 10, and builds nothing" {
                $Root = New-LinuxHost
                $Six = New-KeyFile -Root $Root -Name "six.pub" -Text ((1..6 | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
                $Five = New-KeyFile -Root $Root -Name "five.pub" -Text ((7..11 | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
                & $script:ScriptUnderTest -PublicKeyPath $Six, $Five
                Assert-NothingBuilt -Root $Root
                $global:OZOTestStaging.Count | Should -Be 0
                @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" } | ForEach-Object { $_.Message }) | Should -Be @("The public key files given with -PublicKeyPath can't be used: together they have 11 different keys, more than the 10 allowed. No ISO was built.")
                Get-LogText | Should -Not -Match "Using the public key file|AAAA"
            }
            It "builds nothing and names the file when file <Bad> of three can't be used" -ForEach @(@{ Bad = 1 }, @{ Bad = 2 }, @{ Bad = 3 }) {
                $Root = New-LinuxHost
                $Paths = @(1..3 | ForEach-Object { New-KeyFile -Root $Root -Name ("key" + $_ + ".pub") -Text (Get-NumberedKey -Number $_) })
                [System.IO.File]::WriteAllText($Paths[$Bad - 1], "-----BEGIN OPENSSH PRIV" + "ATE KEY-----`nMARKER`n")
                & $script:ScriptUnderTest -PublicKeyPath $Paths
                Assert-NothingBuilt -Root $Root
                $global:OZOTestStaging.Count | Should -Be 0
                Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
                @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" } | ForEach-Object { $_.Message }) | Should -Be @("The public key file " + $Paths[$Bad - 1] + " can't be used: line 1 starts a private key; give the public key instead, whose file name usually ends in .pub. No ISO was built.")
                Get-LogText | Should -Not -Match "Using the public key file|MARKER|AAAA"
            }
            It "refuses <Case> as file 2 of 2 without showing it, and builds nothing" -ForEach @(
                @{ Case = "an empty path"; Value = ""; Reason = "the path is empty" }
                @{ Case = "a null path"; Value = $null; Reason = "the path is empty" }
                @{ Case = "a pasted key"; Value = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMARKER"; Reason = "-PublicKeyPath takes the path of a file, not the key itself" }
                @{ Case = "a network path"; Value = "\\MARKER\share\key.pub"; Reason = "the file must be on this computer, not on the network" }
            ) {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest -PublicKeyPath (New-KeyFile -Root $Root), $Value
                Assert-NothingBuilt -Root $Root
                @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" } | ForEach-Object { $_.Message }) | Should -Be @("Public key file 2 of 2 given with -PublicKeyPath can't be used: " + $Reason + ". No ISO was built.")
                Get-LogText | Should -Not -Match "Using the public key file|MARKER|AAAA"
            }
            It "refuses an empty list of paths as it refuses an empty path" {
                $Root = New-LinuxHost
                & $script:ScriptUnderTest -PublicKeyPath @()
                Assert-NothingBuilt -Root $Root
                @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" } | ForEach-Object { $_.Message }) | Should -Be @("The public key file given with -PublicKeyPath can't be used: the path is empty. No ISO was built.")
            }
            It "keeps one file exactly as before: a repeated key stays, and the log and the ISO are as in 1.1.0" {
                $Root = New-LinuxHost
                $Path = New-KeyFile -Root $Root -Text ((New-OZOTestKey) + "`n" + (New-OZOTestKey -Comment " again") + "`n" + (New-OZOTestKey -Type "ssh-rsa" -Bits 2048))
                & $script:ScriptUnderTest -Linux -PublicKeyPath $Path
                $global:LASTEXITCODE | Should -Be 0
                Get-ISOText -Root $Root -Distribution "AlmaLinux" | Should -MatchExactly ("[0-9A-F]ozo-root-keys\.cfg\x00+" + (Get-KeyBlock -Line @((New-OZOTestKey), (New-OZOTestKey), (New-OZOTestKey -Type "ssh-rsa" -Bits 2048))) + "\x00*070701")
                $Fingerprints = @((New-OZOTestKey), (New-OZOTestKey), (New-OZOTestKey -Type "ssh-rsa" -Bits 2048) | ForEach-Object { Get-Fingerprint -Line $_ })
                Get-KeyLog | Should -Be @(
                    ("Information: Using the public key file " + $Path + ": " + ($Fingerprints -join ", "))
                    ("Warning: The public key file " + $Path + ": line 3 is an RSA key of 2048 bits, which is shorter than the 3072 bits recommended today")
                )
            }
        }

        Describe "Kept ISOs (D15)" {
            BeforeAll {
                # New-KeptISO function; puts a finished ISO that an earlier run couldn't save in a test host's lab ISO folder, and returns its path
                Function New-KeptISO {
                    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive only.')]
                    [CmdletBinding()]
                    Param ([String]$Root, [String]$Label = "OZO-AD-Lab-Windows-Client")
                    $Path = Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Label + ".iso")
                    [System.IO.File]::WriteAllText($Path, "kept")
                    return $Path
                }
                # Get-Result function; returns the one results entry for an ISO
                Function Get-Result {
                    Param ([String]$Label = "OZO-AD-Lab-Windows-Client")
                    return @($global:OZOTestLog | Where-Object { $_.Message -like ($Label + " results: *") })[-1]
                }
            }
            BeforeEach {
                $global:LASTEXITCODE = -1
                # Moves of ISOs are real unless a test breaks them, and the fake oscdimg writes one
                $global:OZOTestBreak = ""
                Mock -CommandName Move-Item -ParameterFilter { "$LiteralPath" -like "*.iso" } -MockWith {
                    If ($global:OZOTestBreak -eq "Move" -and "$Destination" -like "*\Downloads\*") { throw "Injected failure" }
                    [System.IO.File]::Move([String]$LiteralPath, [String]$Destination)
                }
                Mock -CommandName Set-Acl -MockWith { If ($global:OZOTestBreak -eq "Acl") { throw "Injected failure" } }
                Mock -CommandName Unblock-File -MockWith { If ($global:OZOTestBreak -eq "Unblock") { throw "Injected failure" } }
                Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\oscdimg.exe" } -MockWith {
                    If ("$ArgumentList" -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }
                    [PSCustomObject]@{ ExitCode = 0 }
                }
                # Give every folder and file the permissions of a real lab: full control for Administrators and SYSTEM, and read for the operator. OZOTestWriters maps a path to the SID of an account that can also change it, or to "fail"
                $global:OZOTestWriters = @{}
                Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -notlike "*.staging" } -MockWith {
                    $Writer = [String]$global:OZOTestWriters[[String]$LiteralPath]
                    If ($Writer -eq "fail") { throw "Injected failure" }
                    $Security = New-Object -TypeName System.Security.AccessControl.FileSecurity
                    $Security.SetAccessRuleProtection($true, $false)
                    $Rules = @{ "S-1-5-32-544" = "FullControl"; "S-1-5-18" = "FullControl"; ([Security.Principal.WindowsIdentity]::GetCurrent().User.Value) = "ReadAndExecute" }
                    If ($Writer -ne "") { $Rules[$Writer] = "FullControl" }
                    ForEach ($Sid in $Rules.Keys) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), $Rules[$Sid], "Allow")) }
                    $Security
                }
            }
            AfterAll {
                Remove-Variable -Name OZOTestBreak, OZOTestWriters -Scope Global -ErrorAction SilentlyContinue
            }
            It "regression: keeps a finished ISO when <Case>, says where it is and why, and the next run saves it without building it again" -ForEach @(
                @{ Case = "the move to Downloads fails"; Break = "Move"; Message = "Failed to move the custom ISO from" }
                @{ Case = "its permissions can't be set"; Break = "Acl"; Message = "Failed to set the permissions of" }
                @{ Case = "it can't be unblocked"; Break = "Unblock"; Message = "Failed to unblock" }
            ) {
                $Root = New-TestHost
                $Kept = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-AD-Lab-Windows-Client.iso"
                $Saved = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
                $global:OZOTestBreak = $Break
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 1
                [System.IO.File]::ReadAllText($Kept) | Should -Be "iso"
                Test-Path -LiteralPath $Saved | Should -BeFalse
                (Get-Result).Level | Should -Be "Error"
                (Get-Result).Message | Should -Match ("results: .*" + $Message + ".*Injected failure.*;" + [Regex]::Escape("Kept the finished ISO as " + $Kept + ", because it couldn't be saved in your Downloads folder; once the problem is fixed, run this script again to save it without building it again"))
                # Both ISOs were built once, and the next run builds neither
                Should -Invoke -CommandName Mount-DiskImage -Times 2 -Exactly
                $global:OZOTestBreak = ""
                $global:OZOTestLog.Clear()
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 0
                Should -Invoke -CommandName Mount-DiskImage -Times 2 -Exactly
                [System.IO.File]::ReadAllText($Saved) | Should -Be "iso"
                Test-Path -LiteralPath $Kept | Should -BeFalse
                (Get-Result).Level | Should -Be "Information"
                (Get-Result).Message | Should -Match "results: Success; saved the ISO that an earlier run built"
                # And the run after that skips it
                $global:OZOTestLog.Clear()
                & $script:ScriptUnderTest -AD
                (Get-Result).Message | Should -Match "results: Skipped"
                $global:LASTEXITCODE | Should -Be 0
            }
            It "unblocks a kept ISO, then sets its permissions, then moves it" {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                $global:OZOTestOrder.Clear()
                Mock -CommandName Unblock-File -ParameterFilter { $LiteralPath -eq $Kept } -MockWith { $global:OZOTestOrder.Add("unblock") }
                Mock -CommandName Set-Acl -ParameterFilter { $LiteralPath -eq $Kept -and $AclObject.AreAccessRulesProtected -eq $true } -MockWith { $global:OZOTestOrder.Add("permissions") }
                Mock -CommandName Move-Item -ParameterFilter { $LiteralPath -eq $Kept } -MockWith { $global:OZOTestOrder.Add("move") }
                & $script:ScriptUnderTest -AD
                (@($global:OZOTestOrder | Where-Object { $_ -in @("unblock", "permissions", "move") }) -join ",") | Should -Be "unblock,permissions,move"
            }
            It "keeps the ISO again, and exits with 1, when the next run can't save it either" {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                $global:OZOTestBreak = "Move"
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 1
                [System.IO.File]::ReadAllText($Kept) | Should -Be "kept"
                (Get-Result).Level | Should -Be "Error"
                (Get-Result).Message | Should -Match "Failed to move the custom ISO from.*Injected failure.*Kept the finished ISO as"
                Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            }
            It "only moves a kept ISO that the operator can already change, and sets nothing on it by path" {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                $global:OZOTestWriters[$Kept] = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
                & $script:ScriptUnderTest -AD
                (Get-Result).Message | Should -Match "results: Success; saved"
                [System.IO.File]::ReadAllText((Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso")) | Should -Be "kept"
                Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Kept }
                Should -Invoke -CommandName Set-Acl -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Kept }
            }
            It "leaves a kept ISO alone, and exits with 1, when <Case>" -ForEach @(
                @{ Case = "the lab folder can be changed by other accounts"; Reason = "can be changed by *<Name>*"; Set = { $global:OZOTestWriters[(Join-Path -Path $Root -ChildPath "ozo-lab")] = "S-1-5-11" } }
                @{ Case = "the lab folder can be changed by the operator"; Reason = "can be changed by *"; Set = { $global:OZOTestWriters[(Join-Path -Path $Root -ChildPath "ozo-lab")] = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value } }
                @{ Case = "the ISO folder can be changed by the operator"; Reason = "can be changed by *"; Set = { $global:OZOTestWriters[(Join-Path -Path $Root -ChildPath "ozo-lab\ISO")] = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value } }
                @{ Case = "the ISO can be changed by another account"; Reason = "can be changed by *<Name>*"; Set = { $global:OZOTestWriters[$Kept] = "S-1-5-11" } }
                @{ Case = "the permissions can't be read"; Reason = "couldn't be checked, with error *Injected failure*"; Set = { $global:OZOTestWriters[$Kept] = "fail" } }
                @{ Case = "it is a folder"; Reason = "it isn't a file"; Set = { [System.IO.File]::Delete($Kept); $null = New-Item -ItemType Directory -Path $Kept } }
                @{ Case = "it is a link"; Reason = "OZO-AD-Lab-Windows-Client.iso is a junction or symbolic link"; Set = { [System.IO.File]::Delete($Kept); $null = New-Item -ItemType Junction -Path $Kept -Value (Join-Path -Path $Root -ChildPath "Users") } }
                @{ Case = "the ISO folder is a link"; Reason = "\ISO is a junction or symbolic link"; Set = { $Folder = Join-Path -Path $Root -ChildPath "ozo-lab\ISO"; [System.IO.Directory]::Move($Folder, ($Root + "\Elsewhere")); $null = New-Item -ItemType Junction -Path $Folder -Value ($Root + "\Elsewhere") } }
                @{ Case = "the Mount folder is a link"; Reason = "\Mount is a junction or symbolic link"; Set = { $Folder = Join-Path -Path $Root -ChildPath "ozo-lab\Mount"; [System.IO.Directory]::Move($Folder, ($Root + "\Elsewhere")); $null = New-Item -ItemType Junction -Path $Folder -Value ($Root + "\Elsewhere") } }
            ) {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                . $Set
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 1
                # Translate the account's name, which depends on Windows' language
                $Expected = $Reason.Replace("<Name>", (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11").Translate([System.Security.Principal.NTAccount]).Value)
                (Get-Result).Message.Contains("Not saved in your Downloads folder: " + $Kept + " already exists, but this script won't move it, because ") | Should -BeTrue
                (Get-Result).Message | Should -BeLike ("*" + $Expected + "*; delete it and run this script again to build it")
                (Get-Result).Level | Should -Be "Error"
                Test-Path -LiteralPath $Kept | Should -BeTrue
                ForEach ($Name in @("Unblock-File", "Set-Acl", "Move-Item")) { Should -Invoke -CommandName $Name -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Kept } }
                # Remove any junction, so Pester's clean-up never follows it
                ForEach ($Path in @($Kept, (Join-Path -Path $Root -ChildPath "ozo-lab\ISO"), (Join-Path -Path $Root -ChildPath "ozo-lab\Mount"))) {
                    If ([System.IO.Directory]::Exists($Path) -eq $true -and ([System.IO.File]::GetAttributes($Path) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { [System.IO.Directory]::Delete($Path) }
                }
            }
            It "doesn't move a kept ISO into a Downloads folder that is a link" {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                $Downloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
                [System.IO.Directory]::Move($Downloads, ($Root + "\Elsewhere"))
                $null = New-Item -ItemType Junction -Path $Downloads -Value ($Root + "\Elsewhere")
                & $script:ScriptUnderTest -AD
                [System.IO.Directory]::Delete($Downloads)
                $global:LASTEXITCODE | Should -Be 1
                Test-Path -LiteralPath $Kept | Should -BeTrue
                (Get-Result).Message | Should -Match "is a junction or symbolic link.*Kept the finished ISO as"
            }
            It "touches neither ISO, names both and exits with 1 when one is in Downloads too, which may be an unfinished copy" {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                $InDownloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
                [System.IO.File]::WriteAllText($InDownloads, "part")
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 1
                (Get-Result).Message | Should -Match ([Regex]::Escape("Not saved, because " + $Kept + " is waiting to be moved to your Downloads folder, but " + $InDownloads + " already exists and may be older or incomplete"))
                [System.IO.File]::ReadAllText($Kept) | Should -Be "kept"
                [System.IO.File]::ReadAllText($InDownloads) | Should -Be "part"
                Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $InDownloads }
            }
            It "regression: leaves a kept ISO where it is when a folder has its name in Downloads, and the next run saves it once the folder is gone" {
                $Root = New-TestHost
                $Kept = New-KeptISO -Root $Root
                $InDownloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
                $null = New-Item -ItemType Directory -Path $InDownloads
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 1
                (Get-Result).Message | Should -Be ("OZO-AD-Lab-Windows-Client results: Not built or saved, because " + $InDownloads + " is a folder, not an ISO; move, rename or delete the folder and run this script again")
                [System.IO.File]::ReadAllText($Kept) | Should -Be "kept"
                [System.IO.Directory]::Delete($InDownloads)
                $global:LASTEXITCODE = -1
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 0
                [System.IO.File]::ReadAllText($InDownloads) | Should -Be "kept"
            }
            It "never saves an unfinished ISO that an interrupted run left in Mount; it builds the ISO" {
                $Root = New-TestHost
                Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.partial.iso") -Value "interrupted"
                & $script:ScriptUnderTest -AD
                (Get-Result).Message | Should -Match "results: Success$"
                [System.IO.File]::ReadAllText((Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso")) | Should -Be "iso"
            }
            It "keeps a Linux ISO, with a key: <Key>, and the next run without a key saves it and says it may hold one" -ForEach @(@{ Key = $false }, @{ Key = $true }) {
                $Root = New-LinuxHost
                $Arguments = @{ Linux = $true }
                If ($Key -eq $true) { $Arguments.PublicKeyPath = New-KeyFile -Root $Root }
                $global:OZOTestBreak = "Move"
                & $script:ScriptUnderTest @Arguments
                $global:LASTEXITCODE | Should -Be 1
                $Kept = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-Linux-Lab-Debian.iso"
                Test-Path -LiteralPath $Kept | Should -BeTrue
                $Result = (Get-Result -Label "OZO-Linux-Lab-Debian").Message
                $Result.Contains("Kept the finished ISO as " + $Kept) | Should -BeTrue
                $Result.Contains("without -PublicKeyPath to save it") | Should -Be $Key
                $global:OZOTestBreak = ""
                # With a key, a kept ISO is refused, not moved
                If ($Key -eq $true) {
                    & $script:ScriptUnderTest @Arguments
                    $global:LASTEXITCODE | Should -Be 1
                    (Get-Result -Label "OZO-Linux-Lab-Debian").Message | Should -Match "results: Not built, because"
                    Test-Path -LiteralPath $Kept | Should -BeTrue
                }
                & $script:ScriptUnderTest -Linux
                $global:LASTEXITCODE | Should -Be 0
                (Get-Result -Label "OZO-Linux-Lab-Debian").Message | Should -Match "results: Success; saved .*holds root's SSH key if that run was given one"
                (Get-ISOText -Root $Root -Distribution "Debian").Contains("ozo.rootkey=1") | Should -Be $Key
                Test-Path -LiteralPath $Kept | Should -BeFalse
            }
        }
    }

    Describe "Unexpected errors" {
        BeforeAll {
            # Invoke-Child function; runs a copy of the script with -File in a new process of this edition, with a logger that writes to its output, and returns its exit code and output
            Function Invoke-Child {
                Param ([String]$Logger, [String]$Arguments)
                $Find = '$this.ozoLogger = (New-OZOLogger)'
                $Text = Get-Content -LiteralPath $script:ScriptUnderTest -Raw
                If ($Text.IndexOf($Find) -lt 0) { throw "The script no longer creates its logger as the tests expect; update the test copy." }
                $Path = Join-Path -Path $TestDrive -ChildPath "child.ps1"
                # The child has no mocks, so define global functions over the commands that find the desktop account, which then find nothing, and over those that change the computer, which throw
                $Fakes = @(@("Get-CimInstance", "Invoke-CimMethod") | ForEach-Object { "Function global:" + $_ + " { }" })
                $Fakes += $script:ChildImports
                $Fakes += @(@("Unblock-File", "Set-Acl", "Move-Item", "Copy-Item", "Start-Process", "Mount-DiskImage", "Dismount-DiskImage", "Export-WindowsImage") | ForEach-Object { "Function global:" + $_ + " { throw 'OZO TEST GUARD: refused " + $_ + "' }" })
                If ($Text.IndexOf("`n# MAIN") -lt 0) { throw "The script no longer marks its main part as the tests expect; update the test copy." }
                Set-Content -LiteralPath $Path -Value $Text.Replace($Find, $Logger).Replace("`n# MAIN", ("`n" + ($Fakes -join "`r`n") + "`r`n# MAIN")) -Encoding Ascii
                # The lab folder doesn't exist, so a child that carries on can't build anything
                $Missing = Join-Path -Path $TestDrive -ChildPath "no-lab"
                $Process = New-Object -TypeName System.Diagnostics.Process
                $Process.StartInfo.FileName = (Get-Process -Id $PID).Path
                $Process.StartInfo.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Path + '" -AD -LabPath "' + $Missing + '" ' + $Arguments
                $Process.StartInfo.UseShellExecute = $false
                $Process.StartInfo.CreateNoWindow = $true
                $Process.StartInfo.RedirectStandardOutput = $true
                $Process.StartInfo.RedirectStandardError = $true
                # Use an empty Downloads folder; an ISO in the real one would be skipped, which unblocks it and changes the exit code
                $ChildProfile = Join-Path -Path $TestDrive -ChildPath "child"
                $null = [System.IO.Directory]::CreateDirectory((Join-Path -Path $ChildProfile -ChildPath "Downloads"))
                $Process.StartInfo.EnvironmentVariables["USERPROFILE"] = $ChildProfile
                $null = $Process.Start()
                $Errors = $Process.StandardError.ReadToEndAsync()
                $Output = $Process.StandardOutput.ReadToEnd()
                $Process.WaitForExit()
                [PSCustomObject]@{ ExitCode = $Process.ExitCode; Output = $Output; Errors = $Errors.Result }
            }
            $script:WorkingLogger = '$this.ozoLogger = [PSCustomObject]@{}; $this.ozoLogger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ($Message,$Level) [Console]::Out.WriteLine("LOG " + $Level + ": " + $Message) }'
        }
        It "regression: reports <Case> that nothing else catches, and exits with 1, under -File" -ForEach @(
            @{ Case = "a confirmation that can't be asked for"; Logger = ""; Arguments = "-Confirm"; Message = "NonInteractive" }
            @{ Case = "a .NET exception"; Logger = '$this.ozoLogger = [System.IO.File]::ReadAllBytes("C:\ozo-no-such-folder\MARKER")'; Arguments = ""; Message = "MARKER" }
        ) {
            If ($Logger -eq "") { $Logger = $script:WorkingLogger }
            $Result = Invoke-Child -Logger $Logger -Arguments $Arguments
            # 5.1 wraps the error's text at the console's width, so compare it without white space
            ($Result.Errors -replace "\s", "") | Should -Match $Message
            $Result.ExitCode | Should -Be 1
        }
        It "still exits with <Expected> under -File when <Case>, with no error" -ForEach @(
            @{ Case = "nothing goes wrong"; Arguments = "-WhatIf"; Expected = 0 }
            @{ Case = "no ISO can be built"; Arguments = ""; Expected = 1 }
        ) {
            $Result = Invoke-Child -Logger $script:WorkingLogger -Arguments $Arguments
            $Result.ExitCode | Should -Be $Expected
            $Result.Errors | Should -BeNullOrEmpty
            $Result.Output | Should -Match "LOG Information: Process complete\."
        }
        It "regression: sets the exit code, and gives a calling script the original error, when run with the call operator" {
            $null = New-TestHost
            Mock -CommandName New-OZOLogger -MockWith { throw "Injected failure" }
            $global:LASTEXITCODE = -1
            { & $script:ScriptUnderTest -AD } | Should -Throw -ExpectedMessage "*Injected failure*"
            $global:LASTEXITCODE | Should -Be 1
        }
    }

    Describe "Confirmation prompts" {
        BeforeAll {
            # Invoke-ConfirmChild function; runs a copy of the script in a new process of this edition, answering its prompts from redirected input, and returns its exit code, output and number of prompts. The inner commands that a mock can't show prompting are real there, or ask for confirmation as the real ones do
            Function Invoke-ConfirmChild {
                Param ([String]$Lab, [String]$Arguments, [String]$Preference, [String[]]$Answers, [Hashtable]$Variables = @{})
                $Find = '$this.ozoLogger = (New-OZOLogger)'
                $Text = Get-Content -LiteralPath $script:ScriptUnderTest -Raw
                If ($Text.IndexOf($Find) -lt 0 -or $Text.IndexOf("`n# MAIN") -lt 0) { throw "The script no longer has the lines that the tests expect; update the test copy." }
                # Replace every command that changes the computer outside the lab folder; each fake that stands for a command that obeys -Confirm asks first, and does nothing on a No
                $Fakes = {
                    Function global:Get-CimInstance { }
                    Function global:Invoke-CimMethod { }
                    Function global:Get-OZOTestLinuxTable { [OzoLinuxISO]::GetDefinitions() }
                    Function global:Get-OZOTestStagingSecurity {
                        $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                        $Security.SetAccessRuleProtection($true, $false)
                        $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent().User), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"))
                        $Security
                    }
                    Function global:Get-Acl {
                        Param ([String]$LiteralPath, $ErrorAction)
                        $null = $ErrorAction
                        # New-OZODirectoryWithSecurity reads back the folder it created, and must see the real ACL, which this global function would otherwise hide from the module
                        If ([String](Get-PSCallStack)[1].ScriptName -like "*\OZOFiles.psm1") {
                            $Info = New-Object -TypeName System.IO.DirectoryInfo -ArgumentList $LiteralPath
                            If ($null -ne $Info.GetType().GetMethod("GetAccessControl", [Type[]]@())) { return $Info.GetAccessControl() }
                            return ("System.IO.FileSystemAclExtensions" -as [Type])::GetAccessControl($Info)
                        }
                        $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                        $Security.SetOwner((New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"))
                        $Security.SetAccessRuleProtection($true, $false)
                        ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
                        $Security
                    }
                    # Mount-DiskImage and Dismount-DiskImage don't ask, even with -Confirm, so their fakes don't
                    Function global:Mount-DiskImage { [Console]::Out.WriteLine("DID Mount-DiskImage") }
                    Function global:Dismount-DiskImage { [Console]::Out.WriteLine("DID Dismount-DiskImage") }
                    Function global:Get-DiskImage { [PSCustomObject]@{ Attached = $false } }
                    Function global:Get-Volume { [PSCustomObject]@{ Path = '\\?\Volume{00000000-0000-0000-0000-000000000001}\' } }
                    Function global:Export-WindowsImage { Param ($SourceImagePath, $DestinationImagePath) [System.IO.File]::Copy($SourceImagePath, $DestinationImagePath) }
                    Function global:Unblock-File { [CmdletBinding(SupportsShouldProcess = $true)] Param ($LiteralPath) If ($PSCmdlet.ShouldProcess($LiteralPath) -eq $true) { [Console]::Out.WriteLine("DID Unblock-File") } }
                    Function global:Set-Acl { [CmdletBinding(SupportsShouldProcess = $true)] Param ($LiteralPath, $AclObject) $null = $AclObject; If ($PSCmdlet.ShouldProcess($LiteralPath) -eq $true) { [Console]::Out.WriteLine("DID Set-Acl") } }
                    Function global:Start-Process {
                        [CmdletBinding(SupportsShouldProcess = $true)]
                        Param ($FilePath, $ArgumentList, [Switch]$Wait, [Switch]$NoNewWindow, [Switch]$PassThru)
                        $null = $Wait, $NoNewWindow, $PassThru
                        # Start-Process asks in PowerShell 7 only
                        If ($PSVersionTable.PSVersion.Major -gt 5 -and $PSCmdlet.ShouldProcess($FilePath) -eq $false) { return }
                        $Program = [System.IO.Path]::GetFileName($FilePath)
                        If ($Program -eq "oscdimg.exe" -and $ArgumentList -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }
                        If ($Program -eq "mountvol.exe" -and $ArgumentList -match '^"(.+)" (\S+)$') {
                            $Sources = $Matches[1] + "\sources"
                            If ($Matches[2] -eq "/D") { [System.IO.Directory]::Delete($Sources, $true) } Else { $null = [System.IO.Directory]::CreateDirectory($Sources); [System.IO.File]::WriteAllText(($Sources + "\install.wim"), "wim") }
                        }
                        [PSCustomObject]@{ ExitCode = [Int32][Environment]::GetEnvironmentVariable("OZOTestFail_" + $Program) }
                    }
                }
                $Logger = '$this.ozoLogger = [PSCustomObject]@{}; $this.ozoLogger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ($Message,$Level) [Console]::Out.WriteLine("LOG " + $Level + ": " + $Message) }'
                $Path = Join-Path -Path $TestDrive -ChildPath "confirm.ps1"
                Set-Content -LiteralPath $Path -Value $Text.Replace($Find, $Logger).Replace("`n# MAIN", ("`n" + $Fakes.ToString() + "`r`n" + $script:ChildImports + "`r`n# MAIN")) -Encoding Ascii
                # Set $ConfirmPreference in the calling session when asked to, as an operator's profile could
                $Command = "& '" + $Path.Replace("'", "''") + "' -LabPath '" + $Lab.Replace("'", "''") + "' " + $Arguments + "; exit `$LASTEXITCODE"
                If ([String]::IsNullOrEmpty($Preference) -eq $false) { $Command = "`$ConfirmPreference = '" + $Preference + "'; " + $Command }
                $Process = New-Object -TypeName System.Diagnostics.Process
                $Process.StartInfo.FileName = (Get-Process -Id $PID).Path
                $Process.StartInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -Command "' + $Command + '"'
                $Process.StartInfo.UseShellExecute = $false
                $Process.StartInfo.CreateNoWindow = $true
                $Process.StartInfo.RedirectStandardInput = $true
                $Process.StartInfo.RedirectStandardOutput = $true
                $Process.StartInfo.RedirectStandardError = $true
                ForEach ($Name in $Variables.Keys) { $Process.StartInfo.EnvironmentVariables[$Name] = $Variables[$Name] }
                # The test host's fake system drive is for the mocked tests; the child's own programs need the real one
                $Process.StartInfo.EnvironmentVariables["SystemDrive"] = $script:RealEnvironment.SystemDrive
                $null = $Process.Start()
                $Output = $Process.StandardOutput.ReadToEndAsync()
                $Errors = $Process.StandardError.ReadToEndAsync()
                # Answer the prompts, then No to any that shouldn't be there. The first line isn't an answer, so the host asks again: Windows PowerShell 5.1 starts the input with a byte order mark when the console uses UTF-8
                Try { $Process.StandardInput.Write(((@("x") + @($Answers) + @(@("n") * 40)) -join "`n") + "`n"); $Process.StandardInput.Close() } Catch [System.IO.IOException] { Write-Verbose -Message "The child ended before it read every answer." }
                If ($Process.WaitForExit(90000) -eq $false) { $Process.Kill(); throw "The child didn't end; it was probably waiting at a prompt." }
                $Process.WaitForExit()
                # The host shows no prompt when its input is redirected, but it echoes each answer it reads, on a line of its own
                [PSCustomObject]@{ ExitCode = $Process.ExitCode; Output = $Output.Result; Errors = $Errors.Result; Prompts = [Regex]::Matches($Output.Result, "(?m)^[yna]\r?$").Count }
            }
            # New-ConfirmHost function; a test host with staging folders and an unfinished ISO left by an interrupted run, so the script also has something to remove, and the files that the Linux ISOs need
            Function New-ConfirmHost {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive only.')]
                [CmdletBinding()]
                Param ()
                $Root = New-TestHost
                $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
                ForEach ($Label in @("OZO-AD-Lab-Windows-Client", "OZO-AD-Lab-Windows-Server", "OZO-Linux-Lab-AlmaLinux", "OZO-Linux-Lab-Debian")) {
                    $null = [System.IO.Directory]::CreateDirectory((Join-Path -Path $Lab -ChildPath ("Mount\" + $Label + ".staging")))
                    [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath ("Mount\" + $Label + ".staging\left.txt")), "left over")
                }
                [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath "Mount\OZO-AD-Lab-Windows-Client.partial.iso"), "left over")
                ForEach ($Name in @("AlmaLinux", "Debian")) {
                    $null = [System.IO.Directory]::CreateDirectory((Join-Path -Path $Lab -ChildPath ("Builds\" + $Name)))
                    [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath ("ISO\" + $Name.ToLowerInvariant() + ".iso")), "not an ISO")
                }
                return $Root
            }
            $script:Declined = "results: not built, because -WhatIf was used or the confirmation was declined."
        }
        It "regression: asks once per ISO with <Case>, builds the one confirmed, reports the one declined as not built, and exits with 0" -ForEach @(
            @{ Case = "-Confirm"; Arguments = "-AD -Confirm"; Preference = "" }
            @{ Case = "ConfirmPreference set to Low by the operator"; Arguments = "-AD"; Preference = "Low" }
            @{ Case = "ConfirmPreference set to Medium by the operator"; Arguments = "-AD"; Preference = "Medium" }
        ) {
            $Root = New-ConfirmHost
            $Result = Invoke-ConfirmChild -Lab (Join-Path -Path $Root -ChildPath "ozo-lab") -Arguments $Arguments -Preference $Preference -Answers @("y", "n")
            $Result.Prompts | Should -Be 2 -Because $Result.Output
            $Result.Output | Should -Match "LOG Information: OZO-AD-Lab-Windows-Client results: .*Success"
            $Result.Output | Should -Match ([Regex]::Escape("LOG Information: OZO-AD-Lab-Windows-Server " + $script:Declined))
            $Result.Output | Should -Not -Match "Windows-Server results: .*Success"
            $Result.ExitCode | Should -Be 0
            # Every step ran for the client, and none for the server
            [Regex]::Matches($Result.Output, "DID (Mount-DiskImage|Dismount-DiskImage|Unblock-File|Set-Acl)").Count | Should -Be 4
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") | ForEach-Object { $_.Name }) | Should -Be @("OZO-AD-Lab-Windows-Client.iso")
            [System.IO.Directory]::Exists((Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging")) | Should -BeFalse
            [System.IO.File]::Exists((Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Server.staging\left.txt")) | Should -BeTrue
        }
        It "regression: cleans up without asking when <Case> after a Yes, and exits with 1" -ForEach @(
            @{ Case = "oscdimg fails"; Program = "oscdimg.exe"; Message = "oscdimg failed with exit code 5" }
            @{ Case = "mountvol fails"; Program = "mountvol.exe"; Message = "mountvol exited with 5" }
        ) {
            $Root = New-ConfirmHost
            $Result = Invoke-ConfirmChild -Lab (Join-Path -Path $Root -ChildPath "ozo-lab") -Arguments "-AD -Confirm" -Answers @("y", "n") -Variables @{ ("OZOTestFail_" + $Program) = "5" }
            $Result.Prompts | Should -Be 2 -Because $Result.Output
            $Result.Output | Should -Match ("LOG Error: OZO-AD-Lab-Windows-Client results: .*" + $Message)
            $Result.ExitCode | Should -Be 1
            # The client's staging folder and unfinished ISO are gone, and its ISO is dismounted
            $Result.Output | Should -Match "DID Dismount-DiskImage"
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Filter "OZO-AD-Lab-Windows-Client*").Count | Should -Be 0
        }
        It "regression: asks once per Linux ISO, and cleans up without asking when the one confirmed fails" {
            $Root = New-ConfirmHost
            $Result = Invoke-ConfirmChild -Lab (Join-Path -Path $Root -ChildPath "ozo-lab") -Arguments "-Linux -Confirm" -Answers @("n", "y") -Variables @{ "OZOTestFail_Robocopy.exe" = "8" }
            $Result.Prompts | Should -Be 2 -Because $Result.Output
            $Result.Output | Should -Match ([Regex]::Escape("LOG Information: OZO-Linux-Lab-AlmaLinux " + $script:Declined))
            $Result.Output | Should -Match "LOG Error: OZO-Linux-Lab-Debian results: .*robocopy exited with 8"
            $Result.ExitCode | Should -Be 1
            [System.IO.Directory]::Exists((Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-Linux-Lab-Debian.staging")) | Should -BeFalse
            [System.IO.Directory]::Exists((Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-Linux-Lab-AlmaLinux.staging")) | Should -BeTrue
        }
        It "asks <Expected> time(s), builds <Built> ISO(s) and exits with 0, with <Case>" -ForEach @(
            @{ Case = "No to every prompt"; Arguments = "-Confirm"; Preference = ""; Answers = @("n", "n", "n", "n"); Expected = 4; Built = 0 }
            @{ Case = "Yes to All"; Arguments = "-AD -Confirm"; Preference = ""; Answers = @("a"); Expected = 1; Built = 2 }
            @{ Case = "-Confirm:`$false over the operator's preference"; Arguments = "-AD -Confirm:`$false"; Preference = "Low"; Answers = @(); Expected = 0; Built = 2 }
            @{ Case = "no -Confirm"; Arguments = "-AD"; Preference = ""; Answers = @(); Expected = 0; Built = 2 }
            @{ Case = "-WhatIf and -Confirm"; Arguments = "-AD -WhatIf -Confirm"; Preference = ""; Answers = @(); Expected = 0; Built = 0 }
        ) {
            $Root = New-ConfirmHost
            $Result = Invoke-ConfirmChild -Lab (Join-Path -Path $Root -ChildPath "ozo-lab") -Arguments $Arguments -Preference $Preference -Answers $Answers
            $Result.Prompts | Should -Be $Expected -Because $Result.Output
            $Result.ExitCode | Should -Be 0
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads")).Count | Should -Be $Built
            [Regex]::Matches($Result.Output, "results: .*Success").Count | Should -Be $Built
        }
    }

    Describe "Failure paths" {
        It "reports a failed move of the custom ISO to Downloads, never unblocks anything in Downloads, doesn't report Success and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Move-Item -MockWith { Write-Error -Message "Injected failure" } -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to move the custom ISO from .* with error .*Injected failure"
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Failed to move the custom ISO from .* with error .*Injected failure"
            Get-LogText | Should -Not -Match "results: Success"
            # The new ISO was unblocked in the lab's ISO folder before the move, never in Downloads
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { "$LiteralPath" -like "*\Downloads\*" }
            # oscdimg ran, so only the last step failed
            Should -Invoke -CommandName Start-Process -Times 2 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        Context "unfinished and unsaved ISOs" {
            BeforeEach {
                # The fake oscdimg writes its output even when it fails, as a real run that stops part-way does, and moves of ISOs are real
                Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\oscdimg.exe" } -MockWith {
                    If ("$ArgumentList" -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }
                    [PSCustomObject]@{ ExitCode = $global:OZOTestExitCode }
                }
                Mock -CommandName Move-Item -ParameterFilter { "$LiteralPath" -like "*.iso" } -MockWith { [System.IO.File]::Move([String]$LiteralPath, [String]$Destination) }
            }
            It "regression: leaves no partial ISO when oscdimg fails, so the next run builds it instead of skipping it" {
                $Root = New-TestHost
                $global:OZOTestExitCode = 5
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 1
                # Only the two source ISOs may be left
                @(Get-ChildItem -LiteralPath $Root -Recurse -Filter "OZO-*.iso").Count | Should -Be 0
                $global:OZOTestExitCode = 0
                $global:OZOTestLog.Clear()
                & $script:ScriptUnderTest -AD
                $global:LASTEXITCODE | Should -Be 0
                Get-LogText | Should -Not -Match "Skipped"
                ForEach ($Name in @("Client", "Server")) { Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\OZO-AD-Lab-Windows-" + $Name + ".iso")) | Should -BeTrue }
            }
            It "never removes an ISO that appeared in the lab's ISO folder during the build, and doesn't replace it" {
                $Root = New-TestHost
                $global:OZOTestAppeared = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-AD-Lab-Windows-Client.iso"
                Mock -CommandName Export-WindowsImage -MockWith { [System.IO.File]::WriteAllText($global:OZOTestAppeared, "not ours") }
                & $script:ScriptUnderTest -AD
                Get-Content -LiteralPath $global:OZOTestAppeared | Should -Be "not ours"
                Get-LogText | Should -Match "Client results: Failed to move the finished ISO from"
                $global:LASTEXITCODE | Should -Be 1
                Remove-Variable -Name OZOTestAppeared -Scope Global
            }
            It "regression: reports an ISO that can't be written to the disk, keeps none and exits with 1, when oscdimg <Case>" -ForEach @(
                @{ Case = "leaves it open to others for reading only"; Hold = $true }
                @{ Case = "reports success without creating it"; Hold = $false }
            ) {
                $Root = New-TestHost
                $global:OZOTestHold = $Hold
                $global:OZOTestHeld = [System.Collections.Generic.List[System.IO.FileStream]]::new()
                Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\oscdimg.exe" } -MockWith {
                    # Determine if the ISO is created and held open; others can read, move and delete it, but not write to it
                    If ($global:OZOTestHold -eq $true -and "$ArgumentList" -match '"([^"]+)"$') { $global:OZOTestHeld.Add([System.IO.FileStream]::new($Matches[1], "CreateNew", "ReadWrite", "Read, Delete")) }
                    [PSCustomObject]@{ ExitCode = 0 }
                }
                Try { & $script:ScriptUnderTest -AD } Finally { ForEach ($Stream in $global:OZOTestHeld) { $Stream.Dispose() } }
                $global:LASTEXITCODE | Should -Be 1
                Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to create the custom ISO with error "
                @(Get-ChildItem -LiteralPath $Root -Recurse -Filter "OZO-*.iso").Count | Should -Be 0
                Remove-Variable -Name OZOTestHold, OZOTestHeld -Scope Global
            }
            It "removes an unfinished ISO left by an interrupted run before creating a new one" {
                $Root = New-TestHost
                $Partial = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.partial.iso"
                Set-Content -LiteralPath $Partial -Value "interrupted"
                Mock -CommandName Export-WindowsImage -MockWith { If ("$DestinationImagePath" -like "*Client.staging*") { $global:OZOTestLeftover = Test-Path -LiteralPath $Partial } }
                & $script:ScriptUnderTest -AD
                $global:OZOTestLeftover | Should -BeFalse
                Remove-Variable -Name OZOTestLeftover -Scope Global
                $global:LASTEXITCODE | Should -Be 0
            }
        }
        It "regression: logs the results of an ISO that can't be built as an error, and of one that is built or skipped as information" {
            $Root = New-TestHost
            Remove-Item -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso")
            & $script:ScriptUnderTest -AD
            @($global:OZOTestLog | Where-Object { $_.Message -like "*Client results: *" }).Level | Should -Be "Error"
            @($global:OZOTestLog | Where-Object { $_.Message -like "*Server results: *" }).Level | Should -Be "Information"
        }
        It "reports a failed Unblock-File of the new ISO before the move, with the remedy, doesn't move it and exits with 1" {
            $Root = New-TestHost
            Mock -CommandName Unblock-File -MockWith { Write-Error -Message "Injected unblock failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            ForEach ($Label in @("OZO-AD-Lab-Windows-Client", "OZO-AD-Lab-Windows-Server")) {
                $InLab = Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Label + ".iso")
                Get-LogText | Should -Match ([Regex]::Escape($Label + " results: Failed to unblock " + $InLab + ", before moving it to your Downloads folder, with error ") + ".*Injected unblock failure" + [Regex]::Escape("; run this script again"))
            }
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            Should -Invoke -CommandName Set-Acl -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reports a failure to set the new ISO's permissions, doesn't move it and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Set-Acl -MockWith { Write-Error -Message "Injected ACL failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to set the permissions of .* with error .*Injected ACL failure; run this script again"
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "exports nothing and exits with 1 when the install WIM can't be moved to the WIM folder" {
            $Root = New-TestHost
            Mock -CommandName Move-Item -MockWith { Write-Error -Message "Injected failure" } -ParameterFilter { "$LiteralPath" -like "*\sources\install.wim" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Windows-Client results: Failed to move " + (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Windows-Client.staging\sources\install.wim") + " to " + (Join-Path -Path $Root -ChildPath "ozo-lab\WIM\Windows Client") + " with error ") + ".*Injected failure")
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reports a failed dismount, builds nothing, doesn't report Success and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Dismount-DiskImage -MockWith { Write-Error -Message "Injected failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest -AD
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Client results: Failed to dismount "
            Get-LogText | Should -Match "OZO-AD-Lab-Windows-Server results: Failed to dismount "
            Get-LogText | Should -Not -Match "results: Success"
            # The Finally block tries again, because the ISO is still recorded as mounted
            Should -Invoke -CommandName Dismount-DiskImage -Times 4 -Exactly
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
        }
    }
}
