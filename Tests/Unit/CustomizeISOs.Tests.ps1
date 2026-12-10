# Parameters
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'The mocks run inside the script under test, where $script: is that script''s scope; the globals hold the fake log and exit code and are removed in AfterAll.')]
Param ()

BeforeAll {
    # Refuse to run elevated, so a mock that failed to load can never mount or build an ISO
    If ((New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -eq $true) {
        throw "Run the unit tests in a session that isn't elevated."
    }
    # Parse the script and write a copy without its #Requires lines, so it runs unelevated and without the OZO modules
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-ad-lab-customize-isos.ps1")).ProviderPath
    $script:ParseErrors = $null
    $script:Ast = [System.Management.Automation.Language.Parser]::ParseFile($script:ScriptPath, [ref]$null, [ref]$script:ParseErrors)
    $script:Text = Get-Content -LiteralPath $script:ScriptPath -Raw
    $Folder = Join-Path -Path $TestDrive -ChildPath "ScriptUnderTest"
    $null = New-Item -ItemType Directory -Path $Folder -Force
    $script:ScriptUnderTest = Join-Path -Path $Folder -ChildPath "ozo-ad-lab-customize-isos.ps1"
    # Record the ACL that the staging folder is created with, and create it with one the unelevated test account can use; an unelevated account can't write into an admin-only folder, and the real creation method still runs
    $Create = '[OzoISO]::NewDirectoryWithSecurity($StagingDir,[OzoISO]::NewAdminOnlySecurity())'
    If ($script:Text.IndexOf($Create) -lt 0) { throw "The script no longer creates its staging folder as the tests expect; update the test copy." }
    Set-Content -LiteralPath $script:ScriptUnderTest -Value (($script:Text -replace '(?m)^#Requires .*\r?$', '').Replace($Create, '[OzoISO]::NewDirectoryWithSecurity($StagingDir,(Get-OZOTestStagingSecurity -Path $StagingDir -Requested ([OzoISO]::NewAdminOnlySecurity())))')) -Encoding Ascii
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
    ForEach ($Name in @("New-OZOLogger", "Mount-DiskImage", "Get-DiskImage", "Get-Volume", "Dismount-DiskImage", "Export-WindowsImage")) {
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
    # Get-LogText function; returns every logged message as one string
    Function Get-LogText {
        ($global:OZOTestLog | ForEach-Object { $_.Message }) -join "`n"
    }
}

AfterAll {
    # Restore the environment and remove the stubs and globals
    $Env:USERPROFILE = $script:RealEnvironment.USERPROFILE
    $Env:SystemDrive = $script:RealEnvironment.SystemDrive
    ${Env:ProgramFiles(x86)} = $script:RealEnvironment.ProgramFilesX86
    ForEach ($Name in $global:OZOTestStubNames) { Remove-Item -Path ("Function:\global:" + $Name) -ErrorAction SilentlyContinue }
    Remove-Item -Path "Function:\global:Get-OZOTestStagingSecurity" -ErrorAction SilentlyContinue
    Remove-Variable -Name OZOTestStubNames, OZOTestLog, OZOTestExitCode, OZOTestAttached, OZOTestMountVol, OZOTestMountAcl, OZOTestStaging, OZOTestRoboCopy, OZOTestRoboExit, OZOTestOrder -Scope Global -ErrorAction SilentlyContinue
}

Describe "Script file" {
    It "parses without errors" {
        $script:ParseErrors | Should -BeNullOrEmpty
    }
    It "has version 1.1.0, its existing GUID, the One Zero One author address and the GPL-2.0-only copyright line" {
        $script:Text | Should -Match '\.VERSION 1\.1\.0'
        $script:Text | Should -Match '\.AUTHOR Andy Lievertz <alievertz@onezeroone\.dev>'
        $script:Text | Should -Match '\.GUID 107291d5-0444-4f57-b173-8578b222576b'
        $script:Text | Should -Match ([Regex]::Escape('.COPYRIGHT Copyright (C) 2025-2026 Andy Lievertz. Released under the GNU General Public License, version 2 only (GPL-2.0-only).'))
    }
    It "requires elevation, Windows PowerShell 5.1 and OZOLogger 1.1.0, but not the OZO module, which it never calls" {
        $Requirements = $script:Ast.ScriptRequirements
        $Requirements.IsElevationRequired | Should -BeTrue
        $Requirements.RequiredPSVersion | Should -Be ([Version]"5.1")
        @($Requirements.RequiredModules | ForEach-Object { $_.Name + " " + $_.Version }) | Should -Be @("OZOLogger 1.1.0")
    }
    It "has no trailing whitespace" {
        @(Get-Content -LiteralPath $script:ScriptPath | Where-Object { $_ -match '[ \t]+$' }).Count | Should -Be 0
    }
    It "keeps the -OZOADLabDir parameter, adds the alias -OZOLabDir and defaults to ozo-lab" {
        $Parameter = $script:Ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "OZOADLabDir" }
        $Parameter.DefaultValue.Extent.Text | Should -Be '(Join-Path -Path $Env:SystemDrive -ChildPath "ozo-lab")'
        (Get-Command -Name $script:ScriptUnderTest).Parameters["OZOADLabDir"].Aliases | Should -Contain "OZOLabDir"
    }
}

Describe "ozo-ad-lab-customize-isos" {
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
            $Security.SetAccessRuleProtection($true, $false)
            ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
            $Security
        }
        # Set-Acl only records; no test changes a real ACL
        Mock -CommandName Set-Acl -MockWith { }
        # No desktop account by default, so the running account's Downloads folder is used
        Mock -CommandName Get-CimInstance -MockWith { }
        # Fake robocopy: copies the build folder into the staging folder, skipping reparse points as /XJ does, and records the call and order
        $global:OZOTestRoboCopy = [System.Collections.Generic.List[String]]::new()
        $global:OZOTestRoboExit = 1
        Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\Robocopy.exe" } -MockWith {
            $global:OZOTestRoboCopy.Add("$ArgumentList")
            $global:OZOTestOrder.Add("robocopy")
            If ("$ArgumentList" -match '^"(.+?)" "(.+?)" ') {
                $From = $Matches[1]; $To = $Matches[2]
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
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Mount-DiskImage -Times 1 -Exactly -ParameterFilter { $ImagePath -eq (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso") }
            Get-LogText | Should -Not -Match "earlier version"
        }
        It "falls back to ozo-ad-lab, and logs it, when only that folder exists" {
            $Root = New-TestHost -LabFolder "ozo-ad-lab"
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Mount-DiskImage -Times 1 -Exactly -ParameterFilter { $ImagePath -eq (Join-Path -Path $Root -ChildPath "ozo-ad-lab\ISO\microsoft-windows-server-evaluation.iso") }
            Get-LogText | Should -Match ([Regex]::Escape("Using " + (Join-Path -Path $Root -ChildPath "ozo-ad-lab") + " from an earlier version of the lab"))
        }
        It "uses an explicit folder exactly, without the fallback, through -<_>" -ForEach @("OZOADLabDir", "OZOLabDir") {
            $Root = New-TestHost -LabFolder "ozo-ad-lab"
            $Missing = Join-Path -Path $Root -ChildPath "elsewhere"
            $Arguments = @{}
            $Arguments[$_] = $Missing
            & $script:ScriptUnderTest @Arguments
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Get-LogText | Should -Match ([Regex]::Escape((Join-Path -Path $Missing -ChildPath "ISO\microsoft-windows-client-evaluation.iso") + " does not exist"))
        }
        It "builds from the old folder names, Builds\Client and Builds\Server, when the new ones don't exist" -ForEach @("ozo-ad-lab", "ozo-lab") {
            $Root = New-TestHost -LabFolder $_
            $Builds = Join-Path -Path $Root -ChildPath ($_ + "\Builds")
            Rename-Item -LiteralPath (Join-Path -Path $Builds -ChildPath "Windows Client") -NewName "Client"
            Rename-Item -LiteralPath (Join-Path -Path $Builds -ChildPath "Windows Server") -NewName "Server"
            & $script:ScriptUnderTest
            # One copy from each old folder; the closing quote pins the whole folder name
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Client"" *") }).Count | Should -Be 1
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Server"" *") }).Count | Should -Be 1
            Should -Invoke -CommandName Mount-DiskImage -Times 2 -Exactly
        }
        It "prefers the new folder names when both exist" {
            $Root = New-TestHost
            $Builds = Join-Path -Path $Root -ChildPath "ozo-lab\Builds"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $Builds -ChildPath "Client"), (Join-Path -Path $Builds -ChildPath "Server")
            & $script:ScriptUnderTest
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Windows Client"" *") }).Count | Should -Be 1
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Windows Server"" *") }).Count | Should -Be 1
            @($global:OZOTestRoboCopy | Where-Object { $_ -like ("*" + $Builds + "\Client"" *") -or $_ -like ("*" + $Builds + "\Server"" *") }).Count | Should -Be 0
        }
        It "reports the missing ozo-lab folder when neither folder exists" {
            $Root = New-TestHost -LabFolder ""
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Get-LogText | Should -Match ([Regex]::Escape((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client") + " does not exist"))
        }
    }

    Describe "WhatIf" {
        It "builds nothing and says so for both ISOs" {
            $null = New-TestHost
            & $script:ScriptUnderTest -WhatIf
            ForEach ($Command in @("Mount-DiskImage", "Copy-Item", "Move-Item", "Export-WindowsImage", "Start-Process", "Unblock-File")) {
                Should -Invoke -CommandName $Command -Times 0 -Exactly
            }
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: not built"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: not built"
        }
    }

    Describe "oscdimg" {
        It "quotes every path, so paths with spaces work" {
            $Root = New-TestHost
            & $script:ScriptUnderTest
            $Build = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Client.staging"
            $Expected = '-u2 -udfver102 -t -lOZO-AD-Lab-Client -b"' + (Join-Path -Path $Build -ChildPath "efi\microsoft\boot\efisys.bin") + '" "' + $Build + '" "' + (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-AD-Lab-Client.iso") + '"'
            Should -Invoke -CommandName Start-Process -Times 1 -Exactly -ParameterFilter { "$ArgumentList" -eq $Expected -and $Wait.IsPresent -and $PassThru.IsPresent }
        }
        It "moves each ISO to Downloads when oscdimg succeeds" {
            $Root = New-TestHost
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Server.iso") }
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            # Without -Force, so the move fails rather than replace a file that appeared in Downloads (PaulBlart F1)
            Should -Invoke -CommandName Move-Item -Times 2 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" -and -not $Force }
        }
        It "regression: reports a nonzero oscdimg exit code and doesn't move the ISO" {
            $null = New-TestHost
            $global:OZOTestExitCode = 5
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "oscdimg failed with exit code 5"
            $global:LASTEXITCODE | Should -Be 1
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*Downloads*" }
        }
        It "reports a missing oscdimg and builds nothing" {
            $null = New-TestHost -WithOscdimg $false
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "oscdimg.exe not found"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
    }

    Describe "Defect fixes in 1.1.0" {
        It "regression: dismounts the source ISO when a step after mounting fails" {
            $null = New-TestHost
            Mock -CommandName Get-Volume -MockWith { Write-Error -Message "Injected volume failure" }
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Mount-DiskImage -Times 2 -Exactly
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Get-LogText | Should -Match "Failed to mount"
        }
        It "dismounts each source ISO exactly once when a step after copying fails, reports the export failure and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Export-WindowsImage -MockWith { Write-Error -Message "Injected export failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Failed to export Index 1 from .*Injected export failure"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Failed to export Index 2 from .*Injected export failure"
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "dismounts the source ISO when copying its contents fails" {
            $null = New-TestHost
            Mock -CommandName Copy-Item -MockWith { Write-Error -Message "Injected copy failure" }
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly
        }
        It "regression: never appends to an install.wim copied from the build folder, and leaves the operator's file alone" {
            $Root = New-TestHost
            # Move-Item is mocked, so a file planted here stays where the export would write
            $Existing = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client\sources\install.wim"
            $null = New-Item -ItemType Directory -Path (Split-Path -Path $Existing -Parent) -Force
            Set-Content -LiteralPath $Existing -Value "not ours"
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly -ParameterFilter { $DestinationImagePath -like "*OZO-AD-Lab-Client.staging\sources\install.wim" }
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
            & $script:ScriptUnderTest @Arguments
            $global:LASTEXITCODE | Should -Be $ExitCode
        }
        It "regression: skips a custom ISO that already exists in <Where>, says so, and exits with 0 (D6)" -ForEach @(
            @{ Where = "the Downloads folder"; Relative = "Users\tester\Downloads\OZO-AD-Lab-Client.iso" }
            @{ Where = "the lab's ISO folder"; Relative = "ozo-lab\ISO\OZO-AD-Lab-Client.iso" }
        ) {
            $Root = New-TestHost
            $Existing = Join-Path -Path $Root -ChildPath $Relative
            Set-Content -LiteralPath $Existing -Value "earlier run"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            $global:LASTEXITCODE | Should -Be 0
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: Skipped, because " + $Existing + " already exists"))
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Get-Content -LiteralPath $Existing | Should -Be "earlier run"
        }
        It "regression: exits with 0 on a rerun after both ISOs were built (D6)" {
            $Root = New-TestHost
            ForEach ($Name in @("OZO-AD-Lab-Client.iso", "OZO-AD-Lab-Server.iso")) { Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Name)) -Value "earlier run" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            $global:LASTEXITCODE | Should -Be 0
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
        }
        It "regression: unblocks each custom ISO it finds in Downloads before reporting it skipped" {
            $Root = New-TestHost
            ForEach ($Name in @("OZO-AD-Lab-Client.iso", "OZO-AD-Lab-Server.iso")) { Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Name)) -Value "earlier run" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            ForEach ($Name in @("OZO-AD-Lab-Client.iso", "OZO-AD-Lab-Server.iso")) {
                $Expected = Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Name)
                Should -Invoke -CommandName Unblock-File -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $Expected }
            }
            Should -Invoke -CommandName Unblock-File -Times 2 -Exactly
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Skipped"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Skipped"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "doesn't unblock a custom ISO found only in the lab's ISO folder, which isn't handed over" {
            $Root = New-TestHost
            Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-AD-Lab-Client.iso") -Value "earlier run"
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Skipped"
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { "$LiteralPath$Path" -like "*\ozo-lab\ISO\OZO-AD-Lab-Client.iso" }
        }
        It "regression: reports a failed unblock of a custom ISO found in Downloads instead of skipping it, with the exact Unblock-File command, and exits with 1" {
            # A path with a single quote and wildcard characters checks that the command quotes it correctly
            $Root = New-TestHost -RootSuffix " O'Brien [1]"
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Client.iso"
            Set-Content -LiteralPath $Existing -Value "earlier run"
            Mock -CommandName Unblock-File -MockWith { Write-Error -Message "Injected unblock failure" } -ParameterFilter { $LiteralPath -eq $Existing }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: Failed to unblock " + $Existing + ", which already exists from an earlier run, with error ") + ".*Injected unblock failure" + [Regex]::Escape("; run Unblock-File -LiteralPath '" + $Existing.Replace("'", "''") + "', or move or delete it and run this script again"))
            Get-LogText | Should -Not -Match "OZO-AD-Lab-Client results: Skipped"
            # The failure doesn't trigger a build over the existing file, and the server ISO is still built
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
            Get-Content -LiteralPath $Existing | Should -Be "earlier run"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "still exits with 1 when one ISO is skipped and the other can't be built" {
            $Root = New-TestHost -WithOscdimg $false
            Set-Content -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Client.iso") -Value "earlier run"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            $global:LASTEXITCODE | Should -Be 1
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Skipped"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: .*oscdimg.exe not found"
        }
        It "regression: builds both ISOs when every path contains the wildcard characters [ and ], and passes the ISO to Move-Item literally" {
            # Test-Path -Path would read [1] as a character class, so the lab, ADK and source paths would look missing
            $Root = New-TestHost -RootSuffix " [1]"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Not -Match "does not exist|not found"
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\OZO-AD-Lab-Client.iso") -and $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Client.iso") }
            $global:LASTEXITCODE | Should -Be 0
        }
        It "still loads its classes without building anything when dot-sourced" {
            $null = New-TestHost
            $Loaded = & {
                . $script:ScriptUnderTest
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
            $Destination = Join-Path -Path $Root -ChildPath ("ozo-lab\Mount\OZO-AD-Lab-" + $Lab + ".staging\sources\install.wim")
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Export-WindowsImage -Times 2 -Exactly
            Should -Invoke -CommandName Export-WindowsImage -Times 1 -Exactly -ParameterFilter { $SourceIndex -eq $Index -and $SourceImagePath -eq $Source -and $DestinationImagePath -eq $Destination }
        }
    }

    Describe "Mount folder (D8)" {
        It "regression: mounts each evaluation ISO without a drive letter at a folder in Mount named after it, copies from there, and removes the mount point and its folder before dismounting" {
            $Root = New-TestHost
            & $script:ScriptUnderTest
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
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
        }
        It "creates the mount point folder with only inherited permissions, so it keeps Mount's admin-only access" {
            $null = New-TestHost
            & $script:ScriptUnderTest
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
            & $script:ScriptUnderTest
            @($global:OZOTestMountVol | Where-Object { $_ -like "* /D" }).Count | Should -Be 2
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            Get-LogText | Should -Match "Failed to copy source ISO"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "dismounts and removes the folder when mountvol can't attach the volume, and exits with 1" {
            $Root = New-TestHost
            Mock -CommandName Start-Process -ParameterFilter { $FilePath -like "*\mountvol.exe" } -MockWith { $global:OZOTestMountVol.Add("$ArgumentList"); [PSCustomObject]@{ ExitCode = 5 } }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: Failed to mount " + (Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso") + " at " + (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation")) + ".*mountvol exited with 5")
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
            & $script:ScriptUnderTest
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
            & $script:ScriptUnderTest
            # The stale mount point is removed before the new one is attached
            $global:OZOTestMountVol[0] | Should -Be ('"' + $MountPoint + '" /D')
            $global:OZOTestMountVol[1] | Should -BeLike ('"' + [WildcardPattern]::Escape($MountPoint) + '" \\?\Volume*')
            Get-LogText | Should -Match ([Regex]::Escape("Found the mount point " + $MountPoint + " left by an interrupted earlier run; removing it"))
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: .*Success"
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
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: Found the mount point " + $MountPoint + " left by an interrupted earlier run; removing it;Failed to remove the mount point " + $MountPoint))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "dismounts an evaluation ISO that is already mounted before mounting it at the folder" {
            $Root = New-TestHost
            $ISO = Join-Path -Path $Root -ChildPath "ozo-lab\ISO\microsoft-windows-client-evaluation.iso"
            $global:OZOTestAttached[$ISO] = $true
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: " + $ISO + " was already mounted; dismounting it;Success"))
            Should -Invoke -CommandName Dismount-DiskImage -Times 2 -Exactly -ParameterFilter { $ImagePath -eq $ISO }
            $global:LASTEXITCODE | Should -Be 0
        }
        It "refuses a mount point folder that isn't empty, and leaves its contents alone" {
            $Root = New-TestHost
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            $null = New-Item -ItemType Directory -Path $MountPoint
            Set-Content -LiteralPath (Join-Path -Path $MountPoint -ChildPath "keep.txt") -Value "keep"
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: " + $MountPoint + " isn't empty"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            Get-Content -LiteralPath (Join-Path -Path $MountPoint -ChildPath "keep.txt") | Should -Be "keep"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reuses an empty mount point folder left by an interrupted run" {
            $Root = New-TestHost
            $MountPoint = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\microsoft-windows-client-evaluation"
            $null = New-Item -ItemType Directory -Path $MountPoint
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            Test-Path -LiteralPath $MountPoint | Should -BeFalse
        }
        It "reports a missing Mount folder, doesn't create it, builds nothing and exits with 1" {
            $Root = New-TestHost
            $Mount = Join-Path -Path $Root -ChildPath "ozo-lab\Mount"
            Remove-Item -LiteralPath $Mount
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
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
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
            Get-TreeSnapshot -Path $Builds | Should -Be $Before
            Should -Invoke -CommandName Copy-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like ($Builds + "*") }
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination$LiteralPath" -like ("*" + $Builds + "*") }
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly -ParameterFilter { "$DestinationImagePath" -like ($Builds + "*") }
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" -and "$ArgumentList" -like ("*" + $Builds + "*") }
            $global:LASTEXITCODE | Should -Be 0
        }
        It "regression: creates a fresh staging folder for administrators only, owned by Administrators, in Mount, and removes it at the end (PaulBlart)" {
            $Root = New-TestHost
            & $script:ScriptUnderTest
            $global:OZOTestStaging.Count | Should -Be 2
            ForEach ($Label in @("OZO-AD-Lab-Client", "OZO-AD-Lab-Server")) {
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
            & $script:ScriptUnderTest
            $Build = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Client"
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Client.staging"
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
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: " + $Link + " is a junction or symbolic link (a reparse point); the build folder must hold only ordinary files and folders"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly -ParameterFilter { $ImagePath -like "*client-evaluation.iso" }
            @($global:OZOTestRoboCopy | Where-Object { $_ -like "*Builds\Windows Client*" }).Count | Should -Be 0
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Success"
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.Directory]::Delete($Link)
        }
        It "regression: refuses a Builds\Windows Server folder that is itself a junction" {
            $Root = New-TestHost
            $Server = Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Windows Server"
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            Remove-Item -LiteralPath $Server
            $null = New-Item -ItemType Junction -Path $Server -Target $Target
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Server results: " + $Server + " is a junction or symbolic link"))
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
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "planted is a junction or symbolic link \(a reparse point\) copied from"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            Test-Path -LiteralPath $Target | Should -BeTrue
            $global:LASTEXITCODE | Should -Be 1
        }
        It "regression: refuses a staging folder that isn't admin-only after it was created, mounts nothing, removes it and exits with 1" {
            $Root = New-TestHost
            # The staging folder reads back with an extra entry, as if another account changed it first
            Mock -CommandName Get-Acl -ParameterFilter { "$LiteralPath" -like "*.staging" } -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetAccessRuleProtection($true, $false)
                ForEach ($Sid in @("S-1-5-32-544", "S-1-5-18", "S-1-5-11")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")) }
                $Security
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Failed to create the staging folder .* with error it isn't restricted to administrators"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\Robocopy.exe" }
            Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Client.staging") | Should -BeFalse
            Test-Path -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Server.staging") | Should -BeFalse
            $global:LASTEXITCODE | Should -Be 1
        }
        It "fails, removes the staging folder and mounts nothing when robocopy exits with 8 or more" {
            $Root = New-TestHost
            $global:OZOTestRoboExit = 8
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "robocopy exited with 8 while copying"
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            $global:LASTEXITCODE | Should -Be 1
        }
        It "treats robocopy exit codes up to 7 as success" {
            $null = New-TestHost
            $global:OZOTestRoboExit = 7
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "removes the staging folder when a later step fails" {
            $Root = New-TestHost
            Mock -CommandName Export-WindowsImage -MockWith { Write-Error -Message "Injected export failure" }
            & $script:ScriptUnderTest
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
        }
        It "removes a staging folder left by an interrupted run, says so, and builds the ISO" {
            $Root = New-TestHost
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Client.staging"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $Staging -ChildPath "sources") -Force
            Set-Content -LiteralPath (Join-Path -Path $Staging -ChildPath "sources\leftover.txt") -Value "old"
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: Removing the staging folder " + $Staging + " left by an interrupted earlier run;Success"))
            Test-Path -LiteralPath $Staging | Should -BeFalse
        }
        It "refuses, and leaves alone, a leftover staging folder that holds a junction" {
            $Root = New-TestHost
            $Target = Join-Path -Path $Root -ChildPath "elsewhere"
            $null = New-Item -ItemType Directory -Path $Target
            Set-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") -Value "keep"
            $Staging = Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Client.staging"
            $null = New-Item -ItemType Directory -Path $Staging
            $null = New-Item -ItemType Junction -Path (Join-Path -Path $Staging -ChildPath "link") -Target $Target
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: " + $Staging + " is, or holds, a junction or symbolic link"))
            Get-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") | Should -Be "keep"
            Test-Path -LiteralPath (Join-Path -Path $Staging -ChildPath "link") | Should -BeTrue
            $global:LASTEXITCODE | Should -Be 1
            [System.IO.Directory]::Delete((Join-Path -Path $Staging -ChildPath "link"))
        }
        It "regression: saves the ISOs in the Downloads folder of the account signed in to the desktop, not the elevated account's" {
            $Root = New-TestHost
            $OperatorProfile = Join-Path -Path $Root -ChildPath "Users\operator"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $OperatorProfile -ChildPath "Downloads") -Force
            $OperatorSid = "S-1-5-21-1111111111-2222222222-3333333333-1001"
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith { [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "explorer.exe") } }
            Mock -CommandName Invoke-CimMethod -RemoveParameterType InputObject -MockWith { [PSCustomObject]@{ ReturnValue = 0; Sid = $OperatorSid } }
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_UserProfile" } -MockWith { [PSCustomObject]@{ LocalPath = $OperatorProfile } }
            & $script:ScriptUnderTest
            ForEach ($Name in @("OZO-AD-Lab-Client.iso", "OZO-AD-Lab-Server.iso")) {
                $Expected = Join-Path -Path $OperatorProfile -ChildPath ("Downloads\" + $Name)
                Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq $Expected }
                # The ISO gets its final, protected permissions for the operator in the lab's ISO folder, and none after the move (PaulBlart F1)
                $InLab = Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Name)
                Should -Invoke -CommandName Set-Acl -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $InLab -and $AclObject.AreAccessRulesProtected -eq $true -and ((@($AclObject.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value + ":" + $_.FileSystemRights }) | Sort-Object) -join ",") -eq ((@(($OperatorSid + ":FullControl"), "S-1-5-18:FullControl", "S-1-5-32-544:FullControl") | Sort-Object) -join ",") }
                Should -Invoke -CommandName Set-Acl -Times 0 -Exactly -ParameterFilter { $LiteralPath -eq $Expected }
            }
            Should -Invoke -CommandName Get-CimInstance -Times 1 -Exactly -ParameterFilter { $ClassName -eq "Win32_UserProfile" -and $Filter -eq ("SID='" + $OperatorSid + "'") }
            Get-LogText | Should -Match ([Regex]::Escape("Saving the ISOs in " + (Join-Path -Path $OperatorProfile -ChildPath "Downloads")))
        }
        It "skips an ISO already in the operator's Downloads folder" {
            $Root = New-TestHost
            $OperatorProfile = Join-Path -Path $Root -ChildPath "Users\operator"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $OperatorProfile -ChildPath "Downloads") -Force
            Set-Content -LiteralPath (Join-Path -Path $OperatorProfile -ChildPath "Downloads\OZO-AD-Lab-Client.iso") -Value "earlier run"
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith { [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "explorer.exe") } }
            Mock -CommandName Invoke-CimMethod -RemoveParameterType InputObject -MockWith { [PSCustomObject]@{ ReturnValue = 0; Sid = "S-1-5-21-1111111111-2222222222-3333333333-1001" } }
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_UserProfile" } -MockWith { [PSCustomObject]@{ LocalPath = $OperatorProfile } }
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Skipped"
        }
        It "warns, and uses the running account's Downloads folder, when the operator's can't be found" {
            $Root = New-TestHost
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith { [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "explorer.exe") } }
            Mock -CommandName Invoke-CimMethod -RemoveParameterType InputObject -MockWith { [PSCustomObject]@{ ReturnValue = 0; Sid = "S-1-5-21-1111111111-2222222222-3333333333-1001" } }
            & $script:ScriptUnderTest
            @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" -and $_.Message -like "Unable to find the Downloads folder of *" }).Count | Should -Be 1
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Client.iso") }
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
            & $script:ScriptUnderTest
            $Warning = @($global:OZOTestLog | Where-Object { $_.Level -eq "Warning" })
            $Warning.Count | Should -Be 1
            # The expected name comes from .NET, so the test is locale-safe
            $AuthenticatedUsers = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-11").Translate([System.Security.Principal.NTAccount]).Value
            $AuthenticatedUsers | Should -Not -Be "S-1-5-11"
            $Warning[0].Message | Should -Match ([Regex]::Escape($Lab + " can be changed by " + $AuthenticatedUsers + ", not only by administrators"))
            $Warning[0].Message | Should -Not -Match "BUILTIN"
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
            $global:LASTEXITCODE | Should -Be 0
        }
        It "doesn't warn about a lab folder that only administrators and the operator can change" {
            $null = New-TestHost
            & $script:ScriptUnderTest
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
            # The move works, then the operator swaps the moved ISO for a hard link to the victim
            Mock -CommandName Move-Item -ParameterFilter { "$Destination" -like "*\Downloads\*" } -MockWith {
                [System.IO.File]::Move([String]$LiteralPath, [String]$Destination)
                [System.IO.File]::Delete([String]$Destination)
                $null = New-Item -ItemType HardLink -Path ([String]$Destination) -Value $global:OZOTestVictim
            }
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Success"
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
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: " + $LinkPath + " is a junction or symbolic link (a reparse point), so the ISO isn't saved in " + (Join-Path -Path $Root -ChildPath "Users\tester\Downloads")))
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
            Set-Content -LiteralPath (Join-Path -Path $Elsewhere -ChildPath "OZO-AD-Lab-Client.iso") -Value "earlier run"
            $null = New-Item -ItemType Junction -Path $Downloads -Value $Elsewhere
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Not -Match "OZO-AD-Lab-Client results: Skipped"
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
            & $script:ScriptUnderTest
            # The client ISO was built and then not moved; the server ISO is refused before it is built
            Should -Invoke -CommandName Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            Get-LogText | Should -Match "is a junction or symbolic link"
            [System.IO.Directory]::Delete($global:OZOTestDownloads)
            Remove-Variable -Name OZOTestDownloads, OZOTestElsewhere -Scope Global
        }
    }

    Describe "Desktop account (PaulBlart F3)" {
        BeforeEach {
            # Set in BeforeEach, which shares the test's scope, so the mocks see them
            $ExplorerPath = Join-Path -Path $Env:SystemRoot -ChildPath "explorer.exe"
            $OtherA = "S-1-5-21-1111111111-2222222222-3333333333-1001"
            $OtherB = "S-1-5-21-1111111111-2222222222-3333333333-1002"
            # The mocks read them through dynamic scope, which the analyzer can't see
            $null = $ExplorerPath, $OtherA, $OtherB
            # Each fake explorer.exe carries its owner; GetOwnerSid returns it
            Mock -CommandName Invoke-CimMethod -RemoveParameterType InputObject -MockWith { [PSCustomObject]@{ ReturnValue = 0; Sid = $InputObject.OwnerSid } }
        }
        It "regression: refuses to build when File Explorer runs as two accounts in the session, naming both, and exits with 1" {
            $null = New-TestHost
            # SIDs that translate on any Windows machine, so the account names are really checked; the expected names come from .NET, so the test is locale-safe
            $SidA = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            $SidB = "S-1-5-18"
            $NameA = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $SidA).Translate([System.Security.Principal.NTAccount]).Value
            $NameB = (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $SidB).Translate([System.Security.Principal.NTAccount]).Value
            # Prove each name is a real translation, not the SID the script falls back to
            $NameA | Should -Not -BeNullOrEmpty
            $NameB | Should -Not -BeNullOrEmpty
            $NameA | Should -Not -Be $SidA
            $NameB | Should -Not -Be $SidB
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith {
                [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $ExplorerPath; OwnerSid = $SidA }
                [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $ExplorerPath; OwnerSid = $SidB }
            }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            $Errors = @($global:OZOTestLog | Where-Object { $_.Level -eq "Error" })
            $Errors.Count | Should -Be 1
            $Errors[0].Message | Should -Match ([Regex]::Escape(": " + $NameA + " (" + $SidA + ") and " + $NameB + " (" + $SidB + "). The script can't tell which account the ISOs are for"))
            Should -Invoke -CommandName Mount-DiskImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
        }
        It "uses the one account when several File Explorer processes belong to it" {
            $Root = New-TestHost
            $OperatorProfile = Join-Path -Path $Root -ChildPath "Users\operator"
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $OperatorProfile -ChildPath "Downloads") -Force
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith {
                [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $ExplorerPath; OwnerSid = $OtherA }
                [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $ExplorerPath.ToUpperInvariant(); OwnerSid = $OtherA }
            }
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_UserProfile" } -MockWith { [PSCustomObject]@{ LocalPath = $OperatorProfile } }
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $OperatorProfile -ChildPath "Downloads\OZO-AD-Lab-Client.iso") }
        }
        It "regression: ignores an explorer.exe that isn't <Case>" -ForEach @(
            @{ Case = "Windows' own"; Path = "C:\Users\Public\explorer.exe" }
            @{ Case = "reporting its path"; Path = $null }
        ) {
            $Root = New-TestHost
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith { [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $Path; OwnerSid = $OtherA } }
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Invoke-CimMethod -Times 0 -Exactly
            Should -Invoke -CommandName Get-CimInstance -Times 0 -Exactly -ParameterFilter { $ClassName -eq "Win32_UserProfile" }
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Client.iso") }
        }
        It "regression: treats an owner that isn't a well-formed SID as unknown, and never puts it in a CIM filter" {
            $Root = New-TestHost
            Mock -CommandName Get-CimInstance -ParameterFilter { $ClassName -eq "Win32_Process" } -MockWith { [PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = $ExplorerPath; OwnerSid = "S-1-5-21-1' OR SID LIKE '%" } }
            & $script:ScriptUnderTest
            Should -Invoke -CommandName Get-CimInstance -Times 0 -Exactly -ParameterFilter { $ClassName -eq "Win32_UserProfile" }
            Should -Invoke -CommandName Move-Item -Times 1 -Exactly -ParameterFilter { $Destination -eq (Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Client.iso") }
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
                . $script:ScriptUnderTest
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
                . $script:ScriptUnderTest
                [Main]::GetOtherWriters($Lab, "S-1-5-21-1111111111-2222222222-3333333333-1001")
            }
            Remove-Variable -Name OZOTestMaskSddl -Scope Global
            @($Writers).Count | Should -Be 0
        }
    }

    Describe "Failure paths" {
        It "reports a failed move of the custom ISO to Downloads, never unblocks anything in Downloads, doesn't report Success and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Move-Item -MockWith { Write-Error -Message "Injected failure" } -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Failed to move the custom ISO from .* with error .*Injected failure"
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Failed to move the custom ISO from .* with error .*Injected failure"
            Get-LogText | Should -Not -Match "results: Success"
            # The new ISO was unblocked in the lab's ISO folder before the move, never in Downloads
            Should -Invoke -CommandName Unblock-File -Times 0 -Exactly -ParameterFilter { "$LiteralPath" -like "*\Downloads\*" }
            # oscdimg ran, so only the last step failed
            Should -Invoke -CommandName Start-Process -Times 2 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reports a failed Unblock-File of the new ISO before the move, with the remedy, doesn't move it and exits with 1" {
            $Root = New-TestHost
            Mock -CommandName Unblock-File -MockWith { Write-Error -Message "Injected unblock failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            ForEach ($Label in @("OZO-AD-Lab-Client", "OZO-AD-Lab-Server")) {
                $InLab = Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Label + ".iso")
                Get-LogText | Should -Match ([Regex]::Escape($Label + " results: Failed to unblock " + $InLab + ", before moving it to your Downloads folder, with error ") + ".*Injected unblock failure" + [Regex]::Escape("; delete it and run this script again"))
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
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Failed to set the permissions of .* with error .*Injected ACL failure; delete it and run this script again"
            Should -Invoke -CommandName Move-Item -Times 0 -Exactly -ParameterFilter { "$Destination" -like "*\Downloads\*" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "exports nothing and exits with 1 when the install WIM can't be moved to the WIM folder" {
            $Root = New-TestHost
            Mock -CommandName Move-Item -MockWith { Write-Error -Message "Injected failure" } -ParameterFilter { "$LiteralPath" -like "*\sources\install.wim" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match ([Regex]::Escape("OZO-AD-Lab-Client results: Failed to move " + (Join-Path -Path $Root -ChildPath "ozo-lab\Mount\OZO-AD-Lab-Client.staging\sources\install.wim") + " to " + (Join-Path -Path $Root -ChildPath "ozo-lab\WIM\Windows Client")))
            Get-LogText | Should -Not -Match "results: Success"
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly
            Should -Invoke -CommandName Start-Process -Times 0 -Exactly -ParameterFilter { $FilePath -like "*\oscdimg.exe" }
            $global:LASTEXITCODE | Should -Be 1
        }
        It "reports a failed dismount, builds nothing, doesn't report Success and exits with 1" {
            $null = New-TestHost
            Mock -CommandName Dismount-DiskImage -MockWith { Write-Error -Message "Injected failure" }
            $global:LASTEXITCODE = -1
            & $script:ScriptUnderTest
            Get-LogText | Should -Match "OZO-AD-Lab-Client results: Failed to dismount "
            Get-LogText | Should -Match "OZO-AD-Lab-Server results: Failed to dismount "
            Get-LogText | Should -Not -Match "results: Success"
            # The Finally block tries again, because the ISO is still recorded as mounted
            Should -Invoke -CommandName Dismount-DiskImage -Times 4 -Exactly
            Should -Invoke -CommandName Export-WindowsImage -Times 0 -Exactly
            $global:LASTEXITCODE | Should -Be 1
        }
    }
}
