# CHARACTERIZATION TESTS: the outward contract of ozo-lab-customize-isos 1.2.0
#
# What this file pins: what an operator and a calling script can see, at the script's boundary. Parameters go in; out come the exit code (0 or 1), the ISOs' names and the folders they end up in, the permissions on them, the D6, D7, D15 and D17 outcomes, and the level, count and order of the messages logged through OZOLogger.
# Why: plan step 5 (~/Git/Orchestrator/claude/plans/ozo-systems-automation-iso-customizers-plan-1.md) replaces the script's Windows ISO internals with calls to OZO-Customize-Windows-ISOs (5a) and its Linux internals with OZO-Customize-Linux-ISOs (5b). The human decided (H10) that exit codes, file names and locations, ACLs and message levels stay the same, and only the wording may change. These tests prove the slimmed script equivalent. A change that makes one of them fail needs the human's say-so first; record it in DECISIONS.md and the CHANGELOG.
#
# How: the tests run a copy of the script with every external system mocked (OZOLogger, the disk-image, volume and DISM commands, oscdimg, mountvol and robocopy through Start-Process, Unblock-File, Set-Acl, Get-Acl, the staging folder's creation, and the CIM queries that find the desktop account). They never call the script's classes or methods, whose names the slim-down will remove. Moves are real, inside the TestDrive, so the tests see where each ISO really lands; a Set-Acl call is applied for real only when the operator is the test account, so the tests read the permissions off the finished file.
# Wording: a message is matched only by the ISO label it names (an ISO's result is the last message that names its label); no test reads any other wording.
# Counts go beyond H10: Assert-CharResult also pins exactly one non-Warning message per ISO label, and several tests pin how many warnings a run logs. H10 fixes levels, not counts, so a change in 5a or 5b that only changes a count is for the consultant to judge; it needs the human only if it also changes a level, an exit code, a name, a location or a permission.
# Pipeline: the script writes nothing to the pipeline ("Pipeline output"); a caller that captures its output gets nothing.
# The copy differs from the script in three ways, each guarded so the run fails if the script changes under it: the #Requires lines are removed (they need elevation); a guard stops any run whose Downloads folder is outside the TestDrive (at the comment "# Determine if the lab folder was given; resolve it to a full path first"); and the table of Linux ISOs passes through Get-OZOCharLinuxTable, which keeps the script's own names, source files and build files but swaps in a tiny test ISO, because the real table accepts only the real 1 GB installer ISOs (by SHA-256).
# What 5a and 5b will have to change here, and only here:
#   1. "Set the fakes that produce an ISO" in BeforeEach (5a: mock the Windows tool, which writes the ISO, instead of oscdimg, mountvol, DISM, the disk-image commands and the staging folder; 5b: the same for the Linux tool). Each fake adds a record of its step to the build record, $global:OZOCharBuild: "Start" once each time an ISO's build begins, "Source" for each installer ISO read, and others; a tool's mock must add the same, Start and Source records with the ISO's paths in Text.
#   2. The "BUILD RECORD" block in BeforeAll (Resolve-CharStepLabel, Get-CharBuildStep, Assert-CharBuilt, Assert-CharNotBuilt): every "was it built, was it not built" assertion in the file goes through it, so a tool that does the work still feeds it. The clean-build test in "Message levels" asserts each ISO was built exactly once, so a build record that stays empty fails.
#   3. The "Build inputs" Describe (5a: assert the same inputs reach the Windows tool).
#   4. The Linux table hook (5b: mock the Linux tool instead).
#   5. Internal steps a tool may take over, read through the INTERNAL STEPS accessors in BeforeAll (Get-CharPermissionCall: the Set-Acl calls; Get-CharStagingRequest: the staging folder's requested permissions; Get-CharUnblocked: the Unblock-File calls). Re-point the accessor at the tool's mock if the step moves into a tool; if the tool can't show the step, the consultant decides whether the assertion goes (the outward result, such as the permissions read off the finished file, stays). They are read in: Assert-CharRefused; "Permissions": "sets those permissions once per ISO ..." and "creates each ISO's working folder ..."; D6 "skips each ISO already in Downloads ..."; "with -PublicKeyPath, fails a Linux ISO that already exists ..."; D17 "fails <Label> when <Case> ..."; D15 "leaves a kept ISO alone ..."; "-WhatIf: builds, creates, unblocks and changes nothing ...".
# Every other assertion must stay as it is.
# Not pinned here, and why: exit code 3010 (the script has no path that returns it; it can't need a restart); the 5.1 and 7 refusal of missing module versions (Requires.Tests.ps1, RQ1-RQ3, pins it in child processes); the content of a Linux ISO (CustomizeISOs.Tests.ps1, "What is in a Linux ISO", and LinuxClasses.Tests.ps1 pin it at the byte level).

# Parameters
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'The mocks and the hook run inside the script under test, where $script: is that script''s scope; the globals hold the fake log and the recorded calls and are removed in AfterAll.')]
Param ()

BeforeAll {
    # Refuse to run elevated, so a mock that failed to load can never mount or build an ISO
    If ((New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -eq $true) {
        throw "Run the unit tests in a session that isn't elevated."
    }
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestISO.ps1")
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    # The lines that make a child process import the same OZOLogger and development modules, without asking or printing "What if" under -Confirm or -WhatIf
    $script:ChildImports = "& { `$WhatIfPreference = `$false; `$ConfirmPreference = 'None'; " + ((@((Join-Path -Path (Get-Module -Name OZOLogger).ModuleBase -ChildPath "OZOLogger.psd1"), $script:OZODevModule["OZO"].Manifest, $script:OZODevModule["OZOFiles"].Manifest) | ForEach-Object { "Import-Module -Name '" + $_.Replace("'", "''") + "' -Global -ErrorAction Stop" }) -join "; ") + " }"
    # Write the copy of the script under test; each change fails closed if the script no longer has the text it replaces
    $Text = Get-Content -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1") -Raw
    $Folder = Join-Path -Path $TestDrive -ChildPath "CharacterizationUnderTest"
    $null = New-Item -ItemType Directory -Path $Folder -Force
    $script:UnderTest = Join-Path -Path $Folder -ChildPath "ozo-lab-customize-isos.ps1"
    $Env:OZOTestRoot = [String]$TestDrive
    $Anchor = '        # Determine if the lab folder was given; resolve it to a full path first'
    If ($Text.IndexOf($Anchor) -lt 0) { throw "The script no longer has the comment where the tests put their Downloads guard; update the characterization copy." }
    $Text = $Text.Replace($Anchor, ('        If ([String]::IsNullOrEmpty($Env:OZOTestRoot) -eq $true -Or $this.downloadsDirectory.StartsWith(($Env:OZOTestRoot + "\"),[System.StringComparison]::OrdinalIgnoreCase) -eq $false) { throw ("OZO TEST GUARD: refused the Downloads folder " + $this.downloadsDirectory) }' + "`r`n" + $Anchor))
    $Table = '[OzoLinuxISO]::GetDefinitions()) {'
    If ($Text.IndexOf($Table) -lt 0) { throw "The script no longer reads its table of Linux ISOs as the tests expect; update the characterization copy." }
    $Text = $Text.Replace($Table, '(Get-OZOCharLinuxTable -Definitions ([OzoLinuxISO]::GetDefinitions()))) {')
    If ($Text.IndexOf("`n# MAIN") -lt 0) { throw "The script no longer marks its main part with # MAIN; update the characterization copy." }
    Set-Content -LiteralPath $script:UnderTest -Value ($Text -replace '(?m)^#Requires .*\r?$', '') -Encoding Ascii
    # The table hook: keep the script's own label (the ISO's name), source file, build folder and build files, and swap in the tiny test ISO and its menu and archive paths
    $global:OZOCharImage = New-OZOTestISO
    $global:OZOCharTemplate = New-OZOTestDefinition -Image $global:OZOCharImage
    $null = New-Item -Path "Function:\global:Get-OZOCharLinuxTable" -Force -Value {
        Param ([Hashtable[]]$Definitions)
        ForEach ($Real in $Definitions) {
            $Test = $global:OZOCharTemplate.Clone()
            ForEach ($Key in @("Label", "SourceName", "SourceTitle", "BuildFolder", "Files")) { $Test[$Key] = $Real[$Key] }
            $Test
        }
    }
    # Define stubs for commands that aren't installed, so they can be mocked
    $global:OZOCharStubNames = [System.Collections.Generic.List[String]]::new()
    ForEach ($Name in @("New-OZOLogger", "Mount-DiskImage", "Get-DiskImage", "Get-Volume", "Dismount-DiskImage", "Export-WindowsImage")) {
        # Determine if the command is unavailable
        If ($null -eq (Get-Command -Name $Name -ErrorAction SilentlyContinue)) {
            $null = New-Item -Path ("Function:\global:" + $Name) -Value ([ScriptBlock]::Create('[CmdletBinding()] Param ($ImagePath, $SourceImagePath, $SourceIndex, $DestinationImagePath, [Switch]$NoDriveLetter, [Parameter(ValueFromPipeline = $true)]$DiskImage) Process { throw "Stub" }')) -Force
            $global:OZOCharStubNames.Add($Name)
        }
    }
    # Make every command that changes the host fail closed unless a test mocks it
    ForEach ($Name in @("Mount-DiskImage", "Dismount-DiskImage", "Export-WindowsImage", "Start-Process", "Move-Item", "Copy-Item", "Unblock-File", "Set-Acl", "New-OZODirectoryWithSecurity")) {
        Mock -CommandName $Name -MockWith { throw "Unmocked command; the unit tests must never change the host." }
    }
    Mock -CommandName Invoke-CimMethod -ModuleName OZO -RemoveParameterType InputObject -MockWith { throw "Unmocked command; the unit tests must never change the host." }
    $script:RealEnvironment = @{ USERPROFILE = $Env:USERPROFILE; SystemDrive = $Env:SystemDrive; ProgramFilesX86 = ${Env:ProgramFiles(x86)} }
    # The contract's names, written out (automated-testing.md rule 5)
    $script:Labels = @("OZO-AD-Lab-Windows-Client", "OZO-AD-Lab-Windows-Server", "OZO-Linux-Lab-AlmaLinux", "OZO-Linux-Lab-Debian")
    $script:WindowsLabels = @("OZO-AD-Lab-Windows-Client", "OZO-AD-Lab-Windows-Server")
    $script:LinuxLabels = @("OZO-Linux-Lab-AlmaLinux", "OZO-Linux-Lab-Debian")
    $script:Operator = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $script:OtherOperator = "S-1-5-21-1111111111-2222222222-3333333333-1001"
    $script:CapabilitySid = "S-1-15-3-1024-2268835264-3721307629-241982045-173645152-1490879176-104643441-2915960892-1612460704"
    # New-CharHost function; creates a fake system drive, user profile, ADK and lab folder, with the four installer ISOs and build files, and points the environment at them; returns the root
    Function New-CharHost {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes under the Pester TestDrive and changes process environment variables that AfterEach restores.')]
        [CmdletBinding()]
        Param ([String]$LabFolder = "ozo-lab", [Boolean]$WithOscdimg = $true, [String]$Suffix = "", [Switch]$OldBuildNames)
        # A root with a space, so quoting is exercised; Suffix such as " [1]" exercises wildcard characters
        $Root = Join-Path -Path $TestDrive -ChildPath ("host " + [Guid]::NewGuid().Guid.Substring(0, 8) + $Suffix)
        $Env:SystemDrive = $Root
        $Env:USERPROFILE = Join-Path -Path $Root -ChildPath "Users\tester"
        ${Env:ProgramFiles(x86)} = Join-Path -Path $Root -ChildPath "Program Files (x86)"
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $Env:USERPROFILE -ChildPath "Downloads") -Force
        # Determine if oscdimg should exist
        If ($WithOscdimg -eq $true) { $null = New-Item -ItemType File -Path (Join-Path -Path ${Env:ProgramFiles(x86)} -ChildPath "Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe") -Force }
        # Determine if a lab folder should exist
        If ([String]::IsNullOrEmpty($LabFolder) -eq $false) {
            $Lab = Join-Path -Path $Root -ChildPath $LabFolder
            $Builds = @("Builds\Windows Client", "Builds\Windows Server")
            If ($OldBuildNames.IsPresent) { $Builds = @("Builds\Client", "Builds\Server") }
            ForEach ($Item in ($Builds + @("Builds\AlmaLinux", "Builds\Debian", "WIM\Windows Client", "WIM\Windows Server", "Mount", "ISO"))) { $null = New-Item -ItemType Directory -Path (Join-Path -Path $Lab -ChildPath $Item) -Force }
            ForEach ($Name in @("microsoft-windows-client-evaluation.iso", "microsoft-windows-server-evaluation.iso")) { [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath ("ISO\" + $Name)), "evaluation") }
            ForEach ($Name in @("almalinux.iso", "debian.iso")) { [System.IO.File]::WriteAllBytes((Join-Path -Path $Lab -ChildPath ("ISO\" + $Name)), $global:OZOCharImage) }
            [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath "Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"), "kickstart`nkeys=/ozo-root-keys.cfg`n")
            [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath "Builds\Debian\ozo-linux-lab-debian-13-vm.cfg"), "preseed`nkeys=/ozo-root-keys.cfg`n")
        }
        return $Root
    }
    # Get-CharSavedName function; returns the names of the files in a Downloads folder, sorted
    Function Get-CharSavedName {
        Param ([String]$Folder)
        return [String[]]@(Get-ChildItem -LiteralPath $Folder -Force | ForEach-Object { $_.Name } | Sort-Object)
    }
    # Get-CharResult function; returns an ISO's result: the last message that names its label, or $null
    Function Get-CharResult {
        Param ([String]$Label)
        $Entries = @($global:OZOCharLog | Where-Object { $_.Message.Contains($Label) })
        If ($Entries.Count -eq 0) { return $null }
        return $Entries[-1]
    }
    # Get-CharLevel function; returns the messages logged at a level
    Function Get-CharLevel {
        Param ([String]$Level)
        return @($global:OZOCharLog | Where-Object { $_.Level -eq $Level })
    }
    # Assert-CharResult function; asserts that each ISO named has exactly one result at the level given, logged in the order given, after the process start message and before the process end message
    Function Assert-CharResult {
        Param ([String[]]$Label, [String]$Level)
        $Last = 0
        ForEach ($Name in $Label) {
            $Entry = Get-CharResult -Label $Name
            $Entry | Should -Not -BeNullOrEmpty -Because ("an ISO asked for always gets a result: " + $Name)
            $Entry.Level | Should -BeExactly $Level -Because $Entry.Message
            @($global:OZOCharLog | Where-Object { $_.Message.Contains($Name) -and $_.Level -ne "Warning" }).Count | Should -Be 1 -Because ("one result per ISO: " + $Name)
            $Index = $global:OZOCharLog.IndexOf($Entry)
            $Index | Should -BeGreaterThan $Last
            $Last = $Index
        }
        $Last | Should -BeLessThan ($global:OZOCharLog.Count - 1)
    }
    # Assert-CharFrame function; asserts that the run logged an Information message first and last
    Function Assert-CharFrame {
        $global:OZOCharLog.Count | Should -BeGreaterThan 1
        $global:OZOCharLog[0].Level | Should -BeExactly "Information"
        $global:OZOCharLog[-1].Level | Should -BeExactly "Information"
    }
    # Assert-CharRefused function; asserts that the run refused before building: one Error, no result for any ISO, nothing built, created or changed, exit code 1
    Function Assert-CharRefused {
        Param ([String]$Root)
        @(Get-CharLevel -Level "Error").Count | Should -Be 1
        ForEach ($Name in $script:Labels) { Get-CharResult -Label $Name | Should -BeNullOrEmpty }
        @(Get-ChildItem -LiteralPath $Root -Recurse -Filter "OZO-*.iso" -Force).Count | Should -Be 0
        Assert-CharNotBuilt
        @(Get-CharPermissionCall).Count | Should -Be 0
        @(Get-CharUnblocked).Count | Should -Be 0
        Assert-CharFrame
        $global:LASTEXITCODE | Should -Be 1
    }
    # Assert-CharOnlyInformation function; asserts that the run logged no Warning and no Error: every message, the results included, is Information, first and last too
    Function Assert-CharOnlyInformation {
        $Other = @($global:OZOCharLog | Where-Object { $_.Level -cne "Information" })
        $Other.Count | Should -Be 0 -Because (($Other | ForEach-Object { $_.Level + ": " + $_.Message }) -join " | ")
        Assert-CharFrame
    }
    # BUILD RECORD (5a and 5b re-point this block with the fakes that feed it): the fakes that produce an ISO add one record per step to $global:OZOCharBuild, with Step ("Start" once each time an ISO's build begins, "Source" for an installer ISO read, and others) and Text (the paths the step named)
    # Resolve-CharStepLabel function; returns the label of the ISO a step's text names, by the label itself or by the Windows installer ISO or WIM folder it used, or "" if it names none
    Function Resolve-CharStepLabel {
        Param ([String]$Text)
        ForEach ($Name in $script:Labels) { If ($Text.Contains($Name)) { return $Name } }
        If ([Regex]::IsMatch($Text, '(client-evaluation\.iso|\\WIM\\Windows Client)(\\|"|$)')) { return "OZO-AD-Lab-Windows-Client" }
        If ([Regex]::IsMatch($Text, '(server-evaluation\.iso|\\WIM\\Windows Server)(\\|"|$)')) { return "OZO-AD-Lab-Windows-Server" }
        return ""
    }
    # Get-CharBuildStep function; returns the build record's steps, for one ISO and one step if given
    Function Get-CharBuildStep {
        Param ([String]$Label = "", [String]$Step = "")
        $Records = @($global:OZOCharBuild | Where-Object { $Step -eq "" -or $_.Step -ceq $Step })
        If ($Label -ne "") { $Records = @($Records | Where-Object { (Resolve-CharStepLabel -Text $_.Text) -ceq $Label }) }
        return $Records
    }
    # Assert-CharBuilt function; asserts that each ISO named began to build exactly the number of times given
    Function Assert-CharBuilt {
        Param ([String[]]$Label, [Int32]$Times = 1)
        ForEach ($Name in $Label) { @(Get-CharBuildStep -Label $Name -Step "Start").Count | Should -Be $Times -Because ("builds of " + $Name) }
    }
    # Assert-CharNotBuilt function; asserts that no build step was taken for each ISO named, or, with none named, no build step at all
    Function Assert-CharNotBuilt {
        Param ([String[]]$Label = @())
        If ($Label.Count -eq 0) {
            $Steps = @(Get-CharBuildStep)
            $Steps.Count | Should -Be 0 -Because (($Steps | ForEach-Object { $_.Step + " " + $_.Text }) -join " | ")
        }
        ForEach ($Name in $Label) { @(Get-CharBuildStep -Label $Name).Count | Should -Be 0 -Because ("nothing is built for " + $Name) }
    }
    # INTERNAL STEPS (a tool may take these over; the header lists every test that reads them)
    # Get-CharPermissionCall function; returns the recorded Set-Acl calls: Path, ByPath (whether -Path named the file) and Security
    Function Get-CharPermissionCall {
        return @($global:OZOCharAcls)
    }
    # Get-CharStagingRequest function; returns the recorded staging folders: Path and the requested Sddl
    Function Get-CharStagingRequest {
        return @($global:OZOCharStaging)
    }
    # Get-CharUnblocked function; returns the paths given to Unblock-File
    Function Get-CharUnblocked {
        return [String[]]@($global:OZOCharUnblocked)
    }
    # Get-CharAce function; returns a file's real access entries in SDDL, sorted, and whether the list is protected, read through .NET so no mock is involved
    Function Get-CharAce {
        Param ([String]$Path)
        $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Path
        If ($null -ne $Info.GetType().GetMethod("GetAccessControl", [Type[]]@())) { $Security = $Info.GetAccessControl() } Else { $Security = ("System.IO.FileSystemAclExtensions" -as [Type])::GetAccessControl($Info) }
        $Sddl = $Security.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
        return [PSCustomObject]@{ Protected = $Sddl.StartsWith("D:P"); Aces = [String[]]@([Regex]::Matches($Sddl, '\([^)]*\)') | ForEach-Object { $_.Value } | Sort-Object) }
    }
    # Get-CharRequestedAce function; returns the entries of a security object in SDDL, sorted
    Function Get-CharRequestedAce {
        Param ($Security)
        return [String[]]@([Regex]::Matches($Security.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access), '\([^)]*\)') | ForEach-Object { $_.Value } | Sort-Object)
    }
    # Get-CharIsoAce function; returns the exact entries every finished ISO gets, for an operator, sorted: full control for the operator, Administrators and SYSTEM, read (FR) for Hyper-V's VMs and Hyper-V's capability SID (D11, D26); nothing inherited
    Function Get-CharIsoAce {
        Param ([String]$Sid)
        return [String[]]@(@(("(A;;FA;;;" + $Sid + ")"), "(A;;FA;;;BA)", "(A;;FA;;;SY)", "(A;;FR;;;S-1-5-83-0)", ("(A;;FR;;;" + $script:CapabilitySid + ")")) | Sort-Object)
    }
    # Get-CharTree function; returns every file and folder under a folder with its size, for before-and-after comparisons
    Function Get-CharTree {
        Param ([String]$Root)
        return [String[]]@(Get-ChildItem -LiteralPath $Root -Recurse -Force | ForEach-Object { If ($_.PSIsContainer) { $_.FullName + "|dir" } Else { $_.FullName + "|" + $_.Length } } | Sort-Object)
    }
    # Invoke-CharChild function; runs a copy of the script in a new process of this edition, with fakes for everything that finds the desktop account or changes the computer, a logger that writes to its output, and answers to its prompts; returns its exit code, output, errors and number of prompts
    Function Invoke-CharChild {
        Param ([String]$Root, [String]$Lab, [String]$Arguments, [ValidateSet("File", "Command")][String]$Mode, [String[]]$Answers = @(), [String]$ExtraFakes = "")
        $Fakes = @(
            'Function global:Get-CimInstance { }',
            'Function global:Invoke-CimMethod { }',
            'Function global:Get-OZOCharLinuxTable { Param ($Definitions) $Definitions }',
            'Function global:New-OZOLogger { $Logger = [PSCustomObject]@{}; $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ($Message, $Level) [Console]::Out.WriteLine("LOG " + $Level + ": " + $Message) }; $Logger }',
            'Function global:Unblock-File { Param ($LiteralPath) [Console]::Out.WriteLine("DID Unblock-File " + $LiteralPath) }'
        )
        $Fakes += @(@("Set-Acl", "Move-Item", "Copy-Item", "Start-Process", "Mount-DiskImage", "Dismount-DiskImage", "Export-WindowsImage", "New-OZODirectoryWithSecurity") | ForEach-Object { "Function global:" + $_ + " { throw 'OZO TEST GUARD: refused " + $_ + "' }" })
        $Fakes += $ExtraFakes
        $Path = Join-Path -Path $TestDrive -ChildPath ("child-" + [Guid]::NewGuid().Guid.Substring(0, 8) + ".ps1")
        $Text = Get-Content -LiteralPath $script:UnderTest -Raw
        Set-Content -LiteralPath $Path -Value $Text.Replace("`n# MAIN", ("`n" + $script:ChildImports + "`r`n" + ($Fakes -join "`r`n") + "`r`n# MAIN")) -Encoding Ascii
        $Process = New-Object -TypeName System.Diagnostics.Process
        $Process.StartInfo.FileName = (Get-Process -Id $PID).Path
        If ($Mode -eq "File") {
            $Process.StartInfo.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Path + '" -LabPath "' + $Lab + '" ' + $Arguments
        } Else {
            $Process.StartInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -Command "& ''' + $Path.Replace("'", "''") + "' -LabPath '" + $Lab.Replace("'", "''") + "' " + $Arguments + '; exit $LASTEXITCODE"'
        }
        $Process.StartInfo.UseShellExecute = $false
        $Process.StartInfo.CreateNoWindow = $true
        $Process.StartInfo.RedirectStandardInput = $true
        $Process.StartInfo.RedirectStandardOutput = $true
        $Process.StartInfo.RedirectStandardError = $true
        # The child uses the test host's profile and fake ADK folder, and the real system drive for its own programs
        $Process.StartInfo.EnvironmentVariables["USERPROFILE"] = Join-Path -Path $Root -ChildPath "Users\tester"
        $Process.StartInfo.EnvironmentVariables["ProgramFiles(x86)"] = Join-Path -Path $Root -ChildPath "Program Files (x86)"
        $Process.StartInfo.EnvironmentVariables["SystemDrive"] = $script:RealEnvironment.SystemDrive
        $null = $Process.Start()
        $Output = $Process.StandardOutput.ReadToEndAsync()
        $Errors = $Process.StandardError.ReadToEndAsync()
        # The first line isn't an answer, because 5.1 can start redirected input with a byte order mark; then No to any prompt that shouldn't be there
        Try { $Process.StandardInput.Write(((@("x") + @($Answers) + @(@("n") * 20)) -join "`n") + "`n"); $Process.StandardInput.Close() } Catch [System.IO.IOException] { Write-Verbose -Message "The child ended before it read every answer." }
        If ($Process.WaitForExit(90000) -eq $false) { $Process.Kill(); throw "The child didn't end; it was probably waiting at a prompt." }
        $Process.WaitForExit()
        # The host shows no prompt when its input is redirected, but it echoes each answer it reads on a line of its own; Stray holds every other line of output that isn't a logged message, a fake's DID line, a "What if:" line or an echoed answer (the first, "x", included, with 5.1's byte order mark), such as anything the script wrote to the pipeline
        $Stray = [String[]]@(($Output.Result -split "\r?\n") | Where-Object { $_.Trim() -ne "" -and $_ -cnotmatch '\A(LOG (Information|Warning|Error): |DID |What if: |\uFEFF?[ynax]\z)' })
        return [PSCustomObject]@{ ExitCode = $Process.ExitCode; Output = $Output.Result; Errors = $Errors.Result; Prompts = [Regex]::Matches($Output.Result, "(?m)^[yna]\r?$").Count; Stray = $Stray }
    }
}

AfterAll {
    $Env:USERPROFILE = $script:RealEnvironment.USERPROFILE
    $Env:SystemDrive = $script:RealEnvironment.SystemDrive
    ${Env:ProgramFiles(x86)} = $script:RealEnvironment.ProgramFilesX86
    Remove-Item -Path "Env:\OZOTestRoot" -ErrorAction SilentlyContinue
    ForEach ($Name in $global:OZOCharStubNames) { Remove-Item -Path ("Function:\global:" + $Name) -ErrorAction SilentlyContinue }
    Remove-Item -Path "Function:\global:Get-OZOCharLinuxTable" -ErrorAction SilentlyContinue
    Remove-Variable -Name OZOCharStubNames, OZOCharImage, OZOCharTemplate, OZOCharLog, OZOCharAttached, OZOCharAcls, OZOCharAclMode, OZOCharUnblocked, OZOCharStaging, OZOCharBuild, OZOCharExports, OZOCharWims, OZOCharRoboCopy, OZOCharFail, OZOCharExplorers, OZOCharProfiles -Scope Global -ErrorAction SilentlyContinue
}

Describe "Characterization: the outward contract of ozo-lab-customize-isos 1.2.0 (plan step 5a, H10)" {
    BeforeEach {
        $global:LASTEXITCODE = -1
        # The fake logger records each message's level and text
        $global:OZOCharLog = [System.Collections.Generic.List[PSCustomObject]]::new()
        Mock -CommandName New-OZOLogger -MockWith {
            $Logger = [PSCustomObject]@{}
            $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ([String]$Message, [String]$Level) $global:OZOCharLog.Add([PSCustomObject]@{ Level = $Level; Message = $Message }) }
            $Logger
        }
        # Failures a test injects: Unblock and SetAcl are wildcard paths whose calls throw; Oscdimg and Robocopy are exit codes
        $global:OZOCharFail = @{ Unblock = ""; SetAcl = ""; Oscdimg = 0; Robocopy = 1 }
        # Set the fakes that produce an ISO (5a replaces this block with a mock of the Windows tool, 5b with one of the Linux tool; see the header): the staging folder starts each build, the disk-image commands track what is attached, mountvol puts a file in the mount point and removes it, robocopy copies the build folder, DISM and Copy-Item only record, and oscdimg writes the ISO; each build step adds a record to the build record
        $global:OZOCharBuild = [System.Collections.Generic.List[PSCustomObject]]::new()
        # The staging folder: record the start of a build and the permissions asked for, and create a folder the unelevated test account can use
        $global:OZOCharStaging = [System.Collections.Generic.List[PSCustomObject]]::new()
        Mock -CommandName New-OZODirectoryWithSecurity -MockWith {
            $global:OZOCharBuild.Add([PSCustomObject]@{ Step = "Start"; Text = [String]$LiteralPath })
            $global:OZOCharStaging.Add([PSCustomObject]@{ Path = [String]$LiteralPath; Sddl = $Security.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::All) })
            $null = [System.IO.Directory]::CreateDirectory([String]$LiteralPath)
        }
        $global:OZOCharAttached = @{}
        Mock -CommandName Mount-DiskImage -MockWith { $global:OZOCharBuild.Add([PSCustomObject]@{ Step = "Source"; Text = [String]$ImagePath }); $global:OZOCharAttached[[String]$ImagePath] = $true }
        Mock -CommandName Dismount-DiskImage -MockWith { $global:OZOCharAttached[[String]$ImagePath] = $false }
        Mock -CommandName Get-DiskImage -MockWith { New-CimInstance -ClassName MSFT_DiskImage -Namespace root/Microsoft/Windows/Storage -ClientOnly -Property @{ ImagePath = [String]$ImagePath; Attached = ($global:OZOCharAttached[[String]$ImagePath] -eq $true) } }
        Mock -CommandName Get-Volume -MockWith { [PSCustomObject]@{ DriveLetter = $null; Path = '\\?\Volume{00000000-0000-0000-0000-000000000001}\' } }
        Mock -CommandName Copy-Item -MockWith { }
        $global:OZOCharWims = [System.Collections.Generic.List[PSCustomObject]]::new()
        Mock -CommandName Move-Item -MockWith { $global:OZOCharBuild.Add([PSCustomObject]@{ Step = "Wim"; Text = ([String]$LiteralPath + "|" + [String]$Destination) }); $global:OZOCharWims.Add([PSCustomObject]@{ From = [String]$LiteralPath; To = [String]$Destination }) }
        $global:OZOCharExports = [System.Collections.Generic.List[PSCustomObject]]::new()
        Mock -CommandName Export-WindowsImage -MockWith { $global:OZOCharBuild.Add([PSCustomObject]@{ Step = "Export"; Text = ([String]$SourceImagePath + "|" + [String]$DestinationImagePath) }); $global:OZOCharExports.Add([PSCustomObject]@{ Source = [String]$SourceImagePath; Index = [Int32]$SourceIndex; Destination = [String]$DestinationImagePath }) }
        $global:OZOCharRoboCopy = [System.Collections.Generic.List[String]]::new()
        Mock -CommandName Start-Process -MockWith {
            $Program = [System.IO.Path]::GetFileName([String]$FilePath)
            If ($Program -eq "oscdimg.exe") {
                $global:OZOCharBuild.Add([PSCustomObject]@{ Step = "Write"; Text = "$ArgumentList" })
                If ($global:OZOCharFail.Oscdimg -eq 0 -and "$ArgumentList" -match '"([^"]+)"$') { [System.IO.File]::WriteAllText($Matches[1], "iso") }
                return [PSCustomObject]@{ ExitCode = $global:OZOCharFail.Oscdimg }
            }
            If ($Program -eq "mountvol.exe" -and "$ArgumentList" -match '^"(.+)" (\S+)$') {
                $MountPoint = $Matches[1]
                If ($Matches[2] -eq "/D") { Get-ChildItem -LiteralPath $MountPoint -Force | ForEach-Object { [System.IO.File]::Delete($_.FullName) } } Else { [System.IO.File]::WriteAllText((Join-Path -Path $MountPoint -ChildPath "setup.exe"), "fake") }
                return [PSCustomObject]@{ ExitCode = 0 }
            }
            If ($Program -eq "Robocopy.exe" -and "$ArgumentList" -match '^"(.+?)" "(.+?)" ') {
                $global:OZOCharRoboCopy.Add("$ArgumentList")
                $global:OZOCharBuild.Add([PSCustomObject]@{ Step = "Copy"; Text = "$ArgumentList" })
                $From = $Matches[1]; $To = $Matches[2]
                $null = [System.IO.Directory]::CreateDirectory($To)
                ForEach ($Item in @(Get-ChildItem -LiteralPath $From -Recurse -Force | Where-Object { ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -eq 0 })) {
                    $Target = $To + $Item.FullName.Substring($From.Length)
                    If ($Item.PSIsContainer) { $null = [System.IO.Directory]::CreateDirectory($Target) } Else { [System.IO.File]::Copy($Item.FullName, $Target, $true) }
                }
                return [PSCustomObject]@{ ExitCode = $global:OZOCharFail.Robocopy }
            }
            throw ("The fake Start-Process doesn't know " + $FilePath + " " + $ArgumentList)
        }
        # Unblock-File records each path, and throws for the path a test breaks
        $global:OZOCharUnblocked = [System.Collections.Generic.List[String]]::new()
        Mock -CommandName Unblock-File -MockWith {
            $global:OZOCharUnblocked.Add([String]$LiteralPath)
            If ($global:OZOCharFail.Unblock -ne "" -and [String]$LiteralPath -like $global:OZOCharFail.Unblock) { throw "Injected unblock failure" }
        }
        # Set-Acl records each call, whichever parameter names the file, throws for the path a test breaks, and applies the permissions to the real file when they keep the test account's access
        $global:OZOCharAcls = [System.Collections.Generic.List[PSCustomObject]]::new()
        Mock -CommandName Set-Acl -MockWith {
            $Target = ("$LiteralPath" + "$Path")
            $global:OZOCharAcls.Add([PSCustomObject]@{ Path = $Target; ByPath = $PesterBoundParameters.ContainsKey("Path"); Security = $AclObject })
            If ($global:OZOCharFail.SetAcl -ne "" -and $Target -like $global:OZOCharFail.SetAcl) { throw "Injected permissions failure" }
            If ($AclObject.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access).Contains(";;;" + [Security.Principal.WindowsIdentity]::GetCurrent().User.Value + ")") -eq $false) { return }
            $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Target
            $FileSecurity = New-Object -TypeName System.Security.AccessControl.FileSecurity
            $FileSecurity.SetSecurityDescriptorSddlForm($AclObject.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access), [System.Security.AccessControl.AccessControlSections]::Access)
            If ($null -ne $Info.GetType().GetMethod("SetAccessControl", [Type[]]@([System.Security.AccessControl.FileSecurity]))) { $Info.SetAccessControl($FileSecurity) } Else { ("System.IO.FileSystemAclExtensions" -as [Type])::SetAccessControl($Info, $FileSecurity) }
        }
        # Get-Acl reads the real permissions, except: a staging folder reads as admin-only and owned by Administrators, as asked for; OZOCharAclMode maps a path to "AdminOnly" (a real lab's folders), "LabFile" (a file an elevated run created in one: read for the operator) or "Writer" (Authenticated Users can change it)
        $global:OZOCharAclMode = @{}
        Mock -CommandName Get-Acl -MockWith {
            $Target = [String]$LiteralPath
            $Mode = [String]$global:OZOCharAclMode[$Target]
            If ($Target -like "*.staging") { $Mode = "AdminOnly" }
            If ($Mode -eq "") {
                If ([System.IO.File]::Exists($Target)) { $Info = New-Object -TypeName System.IO.FileInfo -ArgumentList $Target } Else { $Info = New-Object -TypeName System.IO.DirectoryInfo -ArgumentList $Target }
                If ($null -ne $Info.GetType().GetMethod("GetAccessControl", [Type[]]@())) { return $Info.GetAccessControl() }
                return ("System.IO.FileSystemAclExtensions" -as [Type])::GetAccessControl($Info)
            }
            $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
            $Security.SetOwner((New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"))
            $Security.SetAccessRuleProtection($true, $false)
            $Rules = [Ordered]@{ "S-1-5-32-544" = "FullControl"; "S-1-5-18" = "FullControl" }
            If ($Mode -eq "LabFile") { $Rules[[Security.Principal.WindowsIdentity]::GetCurrent().User.Value] = "ReadAndExecute" }
            If ($Mode -eq "Writer") { $Rules["S-1-5-11"] = "Modify" }
            ForEach ($Sid in $Rules.Keys) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), $Rules[$Sid], "ContainerInherit,ObjectInherit", "None", "Allow")) }
            $Security
        }
        # The desktop account: File Explorer processes and profile folders that the CIM queries in the OZO module find; both empty by default, so the test account is the operator; any other query throws
        $global:OZOCharExplorers = [System.Collections.Generic.List[PSCustomObject]]::new()
        $global:OZOCharProfiles = @{}
        Mock -CommandName Get-CimInstance -ModuleName OZO -MockWith {
            $Asked = [String]$PesterBoundParameters.ClassName + ": " + [String]$PesterBoundParameters.Filter
            If ($Asked -ceq ("Win32_Process: Name='explorer.exe' AND SessionId=" + [System.Diagnostics.Process]::GetCurrentProcess().SessionId)) { return $global:OZOCharExplorers.ToArray() }
            If ($Asked -cnotmatch "\AWin32_UserProfile: SID='(S-1-[0-9-]+)'\z") { throw ("The fake Get-CimInstance doesn't know " + $Asked) }
            If ($global:OZOCharProfiles.ContainsKey($Matches[1]) -eq $true) { [PSCustomObject]@{ LocalPath = $global:OZOCharProfiles[$Matches[1]] } }
        }
        Mock -CommandName Invoke-CimMethod -ModuleName OZO -RemoveParameterType InputObject -MockWith {
            If ($PesterBoundParameters.MethodName -cne "GetOwnerSid") { throw ("The fake Invoke-CimMethod refused " + $PesterBoundParameters.MethodName) }
            If ($WhatIfPreference -eq $true -and $PesterBoundParameters.WhatIf -ne $false) { return }
            [PSCustomObject]@{ ReturnValue = 0; Sid = $PesterBoundParameters.InputObject.OwnerSid }
        }
    }
    AfterEach {
        $Env:USERPROFILE = $script:RealEnvironment.USERPROFILE
        $Env:SystemDrive = $script:RealEnvironment.SystemDrive
        ${Env:ProgramFiles(x86)} = $script:RealEnvironment.ProgramFilesX86
    }

    Describe "Exit codes" {
        It "exits with <Expected> when <Case>" -ForEach @(
            @{ Case = "all four ISOs are built"; Setup = { }; Arguments = @{}; Expected = 0 }
            @{ Case = "-WhatIf is used"; Setup = { }; Arguments = @{ WhatIf = $true }; Expected = 0 }
            @{ Case = "all four ISOs already exist in Downloads and are skipped"; Setup = { ForEach ($Label in $script:Labels) { [System.IO.File]::WriteAllText((Join-Path -Path $Env:USERPROFILE -ChildPath ("Downloads\" + $Label + ".iso")), "earlier") } }; Arguments = @{}; Expected = 0 }
            @{ Case = "one ISO is skipped and the other three are built"; Setup = { [System.IO.File]::WriteAllText((Join-Path -Path $Env:USERPROFILE -ChildPath "Downloads\OZO-Linux-Lab-Debian.iso"), "earlier") }; Arguments = @{}; Expected = 0 }
            @{ Case = "oscdimg fails for the Windows ISOs, and the Linux ISOs are built"; Setup = { $global:OZOCharFail.Oscdimg = 2 }; Arguments = @{}; Expected = 1 }
            @{ Case = "oscdimg isn't installed"; Setup = { Remove-Item -LiteralPath (Join-Path -Path ${Env:ProgramFiles(x86)} -ChildPath "Windows Kits") -Recurse -Force }; Arguments = @{ AD = $true }; Expected = 1 }
            @{ Case = "robocopy fails"; Setup = { $global:OZOCharFail.Robocopy = 8 }; Arguments = @{ Linux = $true }; Expected = 1 }
            @{ Case = "one ISO is skipped and the other can't be built"; Setup = { [System.IO.File]::WriteAllText((Join-Path -Path $Env:USERPROFILE -ChildPath "Downloads\OZO-AD-Lab-Windows-Client.iso"), "earlier"); $global:OZOCharFail.Oscdimg = 2 }; Arguments = @{ AD = $true }; Expected = 1 }
        ) {
            $null = New-CharHost
            . $Setup
            & $script:UnderTest @Arguments
            $global:LASTEXITCODE | Should -Be $Expected
            # Determine if the run succeeded; a run that succeeds logs Information only
            If ($Expected -eq 0) { Assert-CharOnlyInformation }
        }
        It "exits with 1, building nothing, when the lab folder doesn't exist: each ISO's result is an Error, in order, between Information messages, and nothing is a Warning" {
            $Root = New-CharHost -LabFolder ""
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharFrame
            Assert-CharResult -Label $script:Labels -Level "Error"
            @(Get-CharLevel -Level "Error").Count | Should -Be 4
            @(Get-CharLevel -Level "Warning").Count | Should -Be 0
            @(Get-ChildItem -LiteralPath $Root -Recurse -Filter "OZO-*.iso" -Force).Count | Should -Be 0
            Assert-CharNotBuilt
        }
        It "sets exit code 1 and throws the original error to a caller using the call operator, when an unexpected error stops it" {
            $null = New-CharHost
            Mock -CommandName Get-OZODesktopUserSid -MockWith { throw "Injected unexpected failure" }
            { & $script:UnderTest } | Should -Throw -ExpectedMessage "*Injected unexpected failure*"
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharNotBuilt
        }
        It "exits with <Expected> under -File when <Case>" -ForEach @(
            @{ Case = "an unexpected error stops it"; Arguments = ""; ExtraFakes = 'Function global:Get-OZODesktopUserSid { throw "OZOCHARMARKER" }'; Expected = 1; Marker = "OZOCHARMARKER" }
            @{ Case = "nothing goes wrong, with -WhatIf"; Arguments = "-WhatIf"; ExtraFakes = ""; Expected = 0; Marker = "" }
            @{ Case = "no ISO can be built, because the lab folder doesn't exist"; Arguments = ""; ExtraFakes = ""; Expected = 1; Marker = "" }
        ) {
            $Root = New-CharHost -LabFolder ""
            $Result = Invoke-CharChild -Root $Root -Lab (Join-Path -Path $Root -ChildPath "no-lab") -Arguments $Arguments -Mode File -ExtraFakes $ExtraFakes
            $Result.ExitCode | Should -Be $Expected -Because ($Result.Output + $Result.Errors)
            $Result.Stray | Should -BeNullOrEmpty -Because "the script writes nothing to the pipeline"
            # Determine if the run should report an unexpected error; 5.1 wraps its text at the console width
            If ($Marker -ne "") { ($Result.Errors -replace "\s", "") | Should -Match $Marker } Else { $Result.Errors | Should -BeNullOrEmpty }
        }
    }

    Describe "Pipeline output" {
        It "writes nothing to the pipeline when <Case>" -ForEach @(
            @{ Case = "all four ISOs are built"; Setup = { }; Arguments = @{}; Expected = 0 }
            @{ Case = "an ISO can't be built"; Setup = { $global:OZOCharFail.Oscdimg = 2 }; Arguments = @{}; Expected = 1 }
            @{ Case = "it refuses before building"; Setup = { }; Arguments = @{ LabPath = "\\server\share\ozo-lab" }; Expected = 1 }
            @{ Case = "-WhatIf is used"; Setup = { }; Arguments = @{ WhatIf = $true }; Expected = 0 }
        ) {
            $null = New-CharHost
            . $Setup
            $Out = & $script:UnderTest @Arguments
            $global:LASTEXITCODE | Should -Be $Expected
            @($Out).Count | Should -Be 0 -Because ("the script's output was: " + (@($Out) -join ", "))
        }
    }

    Describe "ISO names and locations" {
        It "saves the four ISOs, under these names, in the operator's Downloads folder, and leaves nothing in the lab's ISO or Mount folders, with <Case>" -ForEach @(
            @{ Case = "the default lab folder"; LabFolder = "ozo-lab"; Suffix = ""; Given = $false }
            @{ Case = "the default lab folder from earlier versions, when only it exists"; LabFolder = "ozo-ad-lab"; Suffix = ""; Given = $false }
            @{ Case = "a lab folder given with -LabPath whose path holds spaces and [ ]"; LabFolder = "my lab [2]"; Suffix = " [1]"; Given = $true }
        ) {
            $Root = New-CharHost -LabFolder $LabFolder -Suffix $Suffix
            $Lab = Join-Path -Path $Root -ChildPath $LabFolder
            $Before = Get-ChildItem -LiteralPath (Join-Path -Path $Lab -ChildPath "ISO") -Force | ForEach-Object { $_.Name } | Sort-Object
            If ($Given) { & $script:UnderTest -LabPath $Lab } Else { & $script:UnderTest }
            $global:LASTEXITCODE | Should -Be 0
            Get-CharSavedName -Folder (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") | Should -Be @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso", "OZO-Linux-Lab-AlmaLinux.iso", "OZO-Linux-Lab-Debian.iso")
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Lab -ChildPath "ISO") -Force | ForEach-Object { $_.Name } | Sort-Object) | Should -Be @($Before)
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Lab -ChildPath "Mount") -Force).Count | Should -Be 0
            Assert-CharOnlyInformation
            # The installer ISOs are read from the lab's ISO folder, under these names
            ForEach ($Name in @("microsoft-windows-client-evaluation.iso", "microsoft-windows-server-evaluation.iso")) {
                $Source = Join-Path -Path $Lab -ChildPath ("ISO\" + $Name)
                @(Get-CharBuildStep -Step "Source" | Where-Object { $_.Text -eq $Source }).Count | Should -Be 1 -Because $Source
            }
        }
        It "builds <Expected> with <Case>" -ForEach @(
            @{ Case = "-AD"; Arguments = @{ AD = $true }; Expected = "OZO-AD-Lab-Windows-Client.iso,OZO-AD-Lab-Windows-Server.iso" }
            @{ Case = "-Linux"; Arguments = @{ Linux = $true }; Expected = "OZO-Linux-Lab-AlmaLinux.iso,OZO-Linux-Lab-Debian.iso" }
            @{ Case = "-AD and -Linux"; Arguments = @{ AD = $true; Linux = $true }; Expected = "OZO-AD-Lab-Windows-Client.iso,OZO-AD-Lab-Windows-Server.iso,OZO-Linux-Lab-AlmaLinux.iso,OZO-Linux-Lab-Debian.iso" }
        ) {
            $Root = New-CharHost
            & $script:UnderTest @Arguments
            $global:LASTEXITCODE | Should -Be 0
            (Get-CharSavedName -Folder (Join-Path -Path $Root -ChildPath "Users\tester\Downloads")) -join "," | Should -BeExactly $Expected
            Assert-CharOnlyInformation
        }
        It "saves the Linux ISOs under the same names and in the same place, logging Information only, with <Case>" -ForEach @(
            @{ Case = "one -PublicKeyPath file, as a plain string as 1.1.0 callers pass it"; Count = 1; Plain = $true }
            @{ Case = "one -PublicKeyPath file, in an array"; Count = 1; Plain = $false }
            @{ Case = "two -PublicKeyPath files"; Count = 2; Plain = $false }
        ) {
            $Root = New-CharHost
            $Keys = [String[]]@(For ($Index = 1; $Index -le $Count; $Index++) { $Path = Join-Path -Path $Root -ChildPath ("key" + $Index + ".pub"); [System.IO.File]::WriteAllText($Path, (New-OZOTestKey -Comment (" person" + $Index))); $Path })
            # Determine if the one path is passed as a plain [String]
            If ($Plain) { [String]$Key = $Keys[0]; & $script:UnderTest -Linux -PublicKeyPath $Key } Else { & $script:UnderTest -Linux -PublicKeyPath $Keys }
            $global:LASTEXITCODE | Should -Be 0
            Get-CharSavedName -Folder (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") | Should -Be @("OZO-Linux-Lab-AlmaLinux.iso", "OZO-Linux-Lab-Debian.iso")
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            Assert-CharOnlyInformation
        }
        It "saves the ISOs in the Downloads folder of the account signed in to the desktop, when that isn't the account running the script" {
            $Root = New-CharHost
            $global:OZOCharExplorers.Add([PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "Explorer.EXE"); OwnerSid = $script:OtherOperator })
            $OperatorDownloads = Join-Path -Path $Root -ChildPath "Users\operator\Downloads"
            $null = [System.IO.Directory]::CreateDirectory($OperatorDownloads)
            $global:OZOCharProfiles[$script:OtherOperator] = Join-Path -Path $Root -ChildPath "Users\operator"
            # The test account isn't the operator here, so it would count as another account that can change the lab and Mount folders; make them a real lab's
            $global:OZOCharAclMode[(Join-Path -Path $Root -ChildPath "ozo-lab")] = "AdminOnly"; $global:OZOCharAclMode[(Join-Path -Path $Root -ChildPath "ozo-lab\Mount")] = "AdminOnly"
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 0
            Get-CharSavedName -Folder $OperatorDownloads | Should -Be @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso", "OZO-Linux-Lab-AlmaLinux.iso", "OZO-Linux-Lab-Debian.iso")
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") -Force).Count | Should -Be 0
            Assert-CharOnlyInformation
        }
        It "keeps a finished ISO that can't be saved in the lab's ISO folder under its own name, and nowhere else" {
            $Root = New-CharHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $global:OZOCharFail.Unblock = (Join-Path -Path $Lab -ChildPath "ISO\*")
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 1
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Lab -ChildPath "ISO") -Filter "OZO-*" -Force | ForEach-Object { $_.Name } | Sort-Object) | Should -Be @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso", "OZO-Linux-Lab-AlmaLinux.iso", "OZO-Linux-Lab-Debian.iso")
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") -Force).Count | Should -Be 0
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Lab -ChildPath "Mount") -Force).Count | Should -Be 0
        }
    }

    Describe "Build inputs (5a: re-point at the Windows tool's arguments)" {
        It "builds each Windows ISO from its build folder (<Case>), index <Index> of its installer ISO, and leaves the install.wim in WIM\<Edition>" -ForEach @(
            @{ Case = "Builds\Windows Client"; Old = $false; Label = "OZO-AD-Lab-Windows-Client"; Build = "Builds\Windows Client"; Edition = "Windows Client"; Index = 1 }
            @{ Case = "Builds\Windows Server"; Old = $false; Label = "OZO-AD-Lab-Windows-Server"; Build = "Builds\Windows Server"; Edition = "Windows Server"; Index = 2 }
            @{ Case = "Builds\Client, in a lab folder from earlier versions"; Old = $true; Label = "OZO-AD-Lab-Windows-Client"; Build = "Builds\Client"; Edition = "Windows Client"; Index = 1 }
            @{ Case = "Builds\Server, in a lab folder from earlier versions"; Old = $true; Label = "OZO-AD-Lab-Windows-Server"; Build = "Builds\Server"; Edition = "Windows Server"; Index = 2 }
        ) {
            $Root = New-CharHost -OldBuildNames:$Old
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            @($global:OZOCharRoboCopy | Where-Object { $_.StartsWith('"' + (Join-Path -Path $Lab -ChildPath $Build) + '" ') }).Count | Should -Be 1
            $Wim = @($global:OZOCharWims | Where-Object { $_.To -eq (Join-Path -Path $Lab -ChildPath ("WIM\" + $Edition)) })
            $Wim.Count | Should -Be 1
            $Export = @($global:OZOCharExports | Where-Object { $_.Source -eq (Join-Path -Path $Lab -ChildPath ("WIM\" + $Edition + "\install.wim")) })
            $Export.Count | Should -Be 1
            $Export[0].Index | Should -Be $Index
        }
        It "builds each Linux ISO from Builds\<Folder>\<File> and the installer ISO <Source> in the lab's ISO folder" -ForEach @(
            @{ Label = "OZO-Linux-Lab-AlmaLinux"; Folder = "AlmaLinux"; File = "ozo-linux-lab-almalinux-10-vm.cfg"; Source = "almalinux.iso" }
            @{ Label = "OZO-Linux-Lab-Debian"; Folder = "Debian"; File = "ozo-linux-lab-debian-13-vm.cfg"; Source = "debian.iso" }
        ) {
            $Root = New-CharHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            # Without its build file or its installer ISO, the ISO fails; with both, it is built
            Remove-Item -LiteralPath (Join-Path -Path $Lab -ChildPath ("Builds\" + $Folder + "\" + $File))
            & $script:UnderTest -Linux
            (Get-CharResult -Label $Label).Level | Should -BeExactly "Error"
            $global:OZOCharLog.Clear()
            [System.IO.File]::WriteAllText((Join-Path -Path $Lab -ChildPath ("Builds\" + $Folder + "\" + $File)), "answers`n")
            Remove-Item -LiteralPath (Join-Path -Path $Lab -ChildPath ("ISO\" + $Source))
            & $script:UnderTest -Linux
            (Get-CharResult -Label $Label).Level | Should -BeExactly "Error"
            $global:OZOCharLog.Clear()
            [System.IO.File]::WriteAllBytes((Join-Path -Path $Lab -ChildPath ("ISO\" + $Source)), $global:OZOCharImage)
            & $script:UnderTest -Linux
            (Get-CharResult -Label $Label).Level | Should -BeExactly "Information"
            $global:LASTEXITCODE | Should -Be 0
        }
    }

    Describe "Permissions" {
        It "gives every new ISO, Windows and Linux, a protected list: full control for the operator, Administrators and SYSTEM, and read for Hyper-V's VMs (S-1-5-83-0) and Hyper-V's capability SID, and nothing else (D11, D26)" {
            $Root = New-CharHost
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 0
            ForEach ($Label in $script:Labels) {
                $Ace = Get-CharAce -Path (Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Label + ".iso"))
                $Ace.Protected | Should -BeTrue -Because $Label
                $Ace.Aces | Should -Be (Get-CharIsoAce -Sid $script:Operator) -Because $Label
            }
            Assert-CharOnlyInformation
        }
        It "sets those permissions once per ISO, in the lab's ISO folder before the move, never by -Path and never in Downloads, for a desktop account that isn't the running account" {
            $Root = New-CharHost
            $global:OZOCharExplorers.Add([PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "Explorer.EXE"); OwnerSid = $script:OtherOperator })
            $null = [System.IO.Directory]::CreateDirectory((Join-Path -Path $Root -ChildPath "Users\operator\Downloads"))
            $global:OZOCharProfiles[$script:OtherOperator] = Join-Path -Path $Root -ChildPath "Users\operator"
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 0
            @(Get-CharPermissionCall).Count | Should -Be 4
            ForEach ($Label in $script:Labels) {
                $Calls = @(Get-CharPermissionCall | Where-Object { $_.Path -eq (Join-Path -Path $Root -ChildPath ("ozo-lab\ISO\" + $Label + ".iso")) })
                $Calls.Count | Should -Be 1 -Because $Label
                $Calls[0].Security.AreAccessRulesProtected | Should -BeTrue
                Get-CharRequestedAce -Security $Calls[0].Security | Should -Be (Get-CharIsoAce -Sid $script:OtherOperator)
            }
            @(Get-CharPermissionCall | Where-Object { $_.ByPath -eq $true -or $_.Path -like "*\Downloads\*" }).Count | Should -Be 0
        }
        It "creates each ISO's working folder in the lab's Mount folder for administrators only, owned by Administrators, and removes it" {
            $Root = New-CharHost
            & $script:UnderTest
            @(Get-CharStagingRequest).Count | Should -Be 4
            ForEach ($Entry in @(Get-CharStagingRequest)) {
                $Entry.Path | Should -BeLike ([WildcardPattern]::Escape((Join-Path -Path $Root -ChildPath "ozo-lab\Mount")) + "\*")
                $Entry.Sddl | Should -BeExactly "O:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)"
            }
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\Mount") -Force).Count | Should -Be 0
            Assert-CharOnlyInformation
        }
    }

    Describe "An ISO that already exists in Downloads (D6, D7)" {
        It "D6: skips each ISO already in Downloads, unblocks it, leaves its content and permissions alone, builds none of them and exits with 0" {
            $Root = New-CharHost
            $Downloads = Join-Path -Path $Root -ChildPath "Users\tester\Downloads"
            ForEach ($Label in $script:Labels) { [System.IO.File]::WriteAllText((Join-Path -Path $Downloads -ChildPath ($Label + ".iso")), "earlier") }
            $Before = @{}
            ForEach ($Label in $script:Labels) { $Before[$Label] = (Get-CharAce -Path (Join-Path -Path $Downloads -ChildPath ($Label + ".iso"))).Aces -join "" }
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 0
            Assert-CharResult -Label $script:Labels -Level "Information"
            ForEach ($Label in $script:Labels) {
                $Path = Join-Path -Path $Downloads -ChildPath ($Label + ".iso")
                @(Get-CharUnblocked | Where-Object { $_ -eq $Path }).Count | Should -Be 1
                [System.IO.File]::ReadAllText($Path) | Should -BeExactly "earlier"
                (Get-CharAce -Path $Path).Aces -join "" | Should -BeExactly $Before[$Label]
            }
            @(Get-CharPermissionCall).Count | Should -Be 0
            Assert-CharNotBuilt
            Assert-CharOnlyInformation
        }
        It "D6: warns once about an existing ISO marked as downloaded from the internet, just before its result, and still skips it with exit 0 (D16)" {
            $Root = New-CharHost
            $Marked = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            [System.IO.File]::WriteAllText($Marked, "earlier")
            Set-Content -LiteralPath $Marked -Stream "Zone.Identifier" -Value "[ZoneTransfer]`r`nZoneId=3"
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            $Warnings = @(Get-CharLevel -Level "Warning")
            $Warnings.Count | Should -Be 1
            $Warnings[0].Message | Should -BeLike "*OZO-AD-Lab-Windows-Client*"
            $global:OZOCharLog.IndexOf($Warnings[0]) | Should -Be ($global:OZOCharLog.IndexOf((Get-CharResult -Label "OZO-AD-Lab-Windows-Client")) - 1)
            Assert-CharResult -Label $script:WindowsLabels -Level "Information"
        }
        It "D7: fails an existing ISO that can't be unblocked, with an Error, leaves it alone, doesn't build it and exits with 1" {
            $Root = New-CharHost
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            [System.IO.File]::WriteAllText($Existing, "earlier")
            $global:OZOCharFail.Unblock = $Existing
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharResult -Label "OZO-AD-Lab-Windows-Client" -Level "Error"
            Assert-CharResult -Label "OZO-AD-Lab-Windows-Server" -Level "Information"
            [System.IO.File]::ReadAllText($Existing) | Should -BeExactly "earlier"
            Assert-CharNotBuilt -Label "OZO-AD-Lab-Windows-Client"
        }
        It "with -PublicKeyPath, fails a Linux ISO that already exists in Downloads, with an Error, leaves it alone and exits with 1" {
            $Root = New-CharHost
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-Linux-Lab-AlmaLinux.iso"
            [System.IO.File]::WriteAllText($Existing, "earlier")
            $Key = Join-Path -Path $Root -ChildPath "key.pub"
            [System.IO.File]::WriteAllText($Key, (New-OZOTestKey))
            & $script:UnderTest -Linux -PublicKeyPath $Key
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharResult -Label "OZO-Linux-Lab-AlmaLinux" -Level "Error"
            Assert-CharResult -Label "OZO-Linux-Lab-Debian" -Level "Information"
            [System.IO.File]::ReadAllText($Existing) | Should -BeExactly "earlier"
            @(Get-CharUnblocked | Where-Object { $_ -eq $Existing }).Count | Should -Be 0
        }
    }

    Describe "A folder with an ISO's name in Downloads (D17)" {
        It "fails <Label> when <Case> has its name in Downloads, with an Error, leaves it alone, still builds the others and exits with 1" -ForEach @(
            @{ Case = "a folder"; Label = "OZO-AD-Lab-Windows-Client"; Junction = $false; Key = $false }
            @{ Case = "a junction to a folder"; Label = "OZO-AD-Lab-Windows-Server"; Junction = $true; Key = $false }
            @{ Case = "a folder"; Label = "OZO-Linux-Lab-Debian"; Junction = $false; Key = $false }
            @{ Case = "a folder, with -PublicKeyPath,"; Label = "OZO-Linux-Lab-AlmaLinux"; Junction = $false; Key = $true }
        ) {
            $Root = New-CharHost
            $Existing = Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Label + ".iso")
            If ($Junction) {
                $Target = Join-Path -Path $Root -ChildPath "elsewhere"
                $null = New-Item -ItemType Directory -Path $Target
                $null = New-Item -ItemType Junction -Path $Existing -Target $Target
            } Else {
                $null = New-Item -ItemType Directory -Path $Existing
                [System.IO.File]::WriteAllText((Join-Path -Path $Existing -ChildPath "inside.txt"), "keep")
            }
            $Arguments = @{}
            If ($Key) { $KeyPath = Join-Path -Path $Root -ChildPath "key.pub"; [System.IO.File]::WriteAllText($KeyPath, (New-OZOTestKey)); $Arguments = @{ PublicKeyPath = $KeyPath } }
            & $script:UnderTest @Arguments
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharResult -Label $Label -Level "Error"
            Assert-CharResult -Label @($script:Labels | Where-Object { $_ -ne $Label }) -Level "Information"
            ([System.IO.File]::GetAttributes($Existing) -band [System.IO.FileAttributes]::Directory) | Should -Not -Be 0
            If ($Junction -eq $false) { [System.IO.File]::ReadAllText((Join-Path -Path $Existing -ChildPath "inside.txt")) | Should -BeExactly "keep" }
            @(Get-CharUnblocked | Where-Object { $_ -eq $Existing }).Count | Should -Be 0
            @(Get-ChildItem -LiteralPath (Join-Path -Path $Root -ChildPath "ozo-lab\ISO") -Filter ($Label + ".iso") -Force).Count | Should -Be 0
        }
        It "leaves a kept ISO in the lab's ISO folder while a folder has its name in Downloads, and saves it on the next run once the folder is gone" {
            $Root = New-CharHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $Kept = Join-Path -Path $Lab -ChildPath "ISO\OZO-AD-Lab-Windows-Client.iso"
            [System.IO.File]::WriteAllText($Kept, "kept")
            $global:OZOCharAclMode[$Lab] = "AdminOnly"; $global:OZOCharAclMode[(Join-Path -Path $Lab -ChildPath "ISO")] = "AdminOnly"; $global:OZOCharAclMode[$Kept] = "LabFile"
            $Folder = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            $null = New-Item -ItemType Directory -Path $Folder
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharResult -Label "OZO-AD-Lab-Windows-Client" -Level "Error"
            [System.IO.File]::ReadAllText($Kept) | Should -BeExactly "kept"
            [System.IO.Directory]::Delete($Folder)
            $global:OZOCharLog.Clear()
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            [System.IO.File]::ReadAllText($Folder) | Should -BeExactly "kept"
            [System.IO.File]::Exists($Kept) | Should -BeFalse
            Assert-CharOnlyInformation
        }
    }

    Describe "A finished ISO kept in the lab's ISO folder (D15)" {
        It "keeps an ISO that can't be saved when <Case>, with an Error and exit 1; the next run saves it to Downloads without building it again, with exit 0" -ForEach @(
            @{ Case = "it can't be unblocked"; Break = "Unblock" }
            @{ Case = "its permissions can't be set"; Break = "SetAcl" }
        ) {
            $Root = New-CharHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $Kept = Join-Path -Path $Lab -ChildPath "ISO\OZO-AD-Lab-Windows-Client.iso"
            $Saved = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            $global:OZOCharFail[$Break] = $Kept
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharResult -Label "OZO-AD-Lab-Windows-Client" -Level "Error"
            Assert-CharResult -Label "OZO-AD-Lab-Windows-Server" -Level "Information"
            [System.IO.File]::ReadAllText($Kept) | Should -BeExactly "iso"
            [System.IO.File]::Exists($Saved) | Should -BeFalse
            # The next run, in a lab whose folders only administrators can change, as a real lab's are
            $global:OZOCharFail[$Break] = ""
            $global:OZOCharAclMode[$Lab] = "AdminOnly"; $global:OZOCharAclMode[(Join-Path -Path $Lab -ChildPath "ISO")] = "AdminOnly"; $global:OZOCharAclMode[$Kept] = "LabFile"
            $global:OZOCharLog.Clear()
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            Assert-CharResult -Label $script:WindowsLabels -Level "Information"
            [System.IO.File]::ReadAllText($Saved) | Should -BeExactly "iso"
            [System.IO.File]::Exists($Kept) | Should -BeFalse
            Assert-CharBuilt -Label "OZO-AD-Lab-Windows-Client" -Times 1
            $Ace = Get-CharAce -Path $Saved
            $Ace.Protected | Should -BeTrue
            $Ace.Aces | Should -Be (Get-CharIsoAce -Sid $script:Operator)
            Assert-CharOnlyInformation
        }
        It "saves a kept <Label> without building it, with exit 0" -ForEach @(
            @{ Label = "OZO-AD-Lab-Windows-Server"; Switch = "AD" }
            @{ Label = "OZO-Linux-Lab-Debian"; Switch = "Linux" }
        ) {
            $Root = New-CharHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $Kept = Join-Path -Path $Lab -ChildPath ("ISO\" + $Label + ".iso")
            [System.IO.File]::WriteAllText($Kept, "kept")
            $global:OZOCharAclMode[$Lab] = "AdminOnly"; $global:OZOCharAclMode[(Join-Path -Path $Lab -ChildPath "ISO")] = "AdminOnly"; $global:OZOCharAclMode[$Kept] = "LabFile"
            $Arguments = @{ $Switch = $true }
            & $script:UnderTest @Arguments
            $global:LASTEXITCODE | Should -Be 0
            Assert-CharResult -Label $Label -Level "Information"
            [System.IO.File]::ReadAllText((Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Label + ".iso"))) | Should -BeExactly "kept"
            [System.IO.File]::Exists($Kept) | Should -BeFalse
            Assert-CharNotBuilt -Label $Label
            Assert-CharOnlyInformation
        }
        It "leaves a kept ISO alone, with an Error and exit 1, when <Case>" -ForEach @(
            @{ Case = "Downloads has an ISO with its name too"; Writer = ""; Key = $false }
            @{ Case = "accounts other than administrators can change the lab's ISO folder"; Writer = "ISO"; Key = $false }
            @{ Case = "-PublicKeyPath is given (Linux)"; Writer = ""; Key = $true }
        ) {
            $Root = New-CharHost
            $Lab = Join-Path -Path $Root -ChildPath "ozo-lab"
            $Label = "OZO-AD-Lab-Windows-Client"
            If ($Key) { $Label = "OZO-Linux-Lab-AlmaLinux" }
            $Kept = Join-Path -Path $Lab -ChildPath ("ISO\" + $Label + ".iso")
            [System.IO.File]::WriteAllText($Kept, "kept")
            $global:OZOCharAclMode[$Lab] = "AdminOnly"; $global:OZOCharAclMode[(Join-Path -Path $Lab -ChildPath "ISO")] = "AdminOnly"; $global:OZOCharAclMode[$Kept] = "LabFile"
            If ($Writer -eq "ISO") { $global:OZOCharAclMode[(Join-Path -Path $Lab -ChildPath "ISO")] = "Writer" }
            $InDownloads = Join-Path -Path $Root -ChildPath ("Users\tester\Downloads\" + $Label + ".iso")
            If ($Case -like "Downloads*") { [System.IO.File]::WriteAllText($InDownloads, "other") }
            If ($Key) { $KeyPath = Join-Path -Path $Root -ChildPath "key.pub"; [System.IO.File]::WriteAllText($KeyPath, (New-OZOTestKey)); & $script:UnderTest -Linux -PublicKeyPath $KeyPath } Else { & $script:UnderTest -AD }
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharResult -Label $Label -Level "Error"
            [System.IO.File]::ReadAllText($Kept) | Should -BeExactly "kept"
            If ($Case -like "Downloads*") { [System.IO.File]::ReadAllText($InDownloads) | Should -BeExactly "other" } Else { [System.IO.File]::Exists($InDownloads) | Should -BeFalse }
            @(Get-CharUnblocked | Where-Object { $_ -eq $Kept -or $_ -eq $InDownloads }).Count | Should -Be 0
            @(Get-CharPermissionCall | Where-Object { $_.Path -eq $Kept }).Count | Should -Be 0
            Assert-CharNotBuilt -Label $Label
        }
    }

    Describe "-WhatIf and -Confirm" {
        It "-WhatIf: builds, creates, unblocks and changes nothing, even with ISOs in Downloads, logs one Information result for each of the four ISOs, and exits with 0" {
            $Root = New-CharHost
            [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"), "earlier")
            $Before = Get-CharTree -Root $Root
            & $script:UnderTest -WhatIf
            $global:LASTEXITCODE | Should -Be 0
            Get-CharTree -Root $Root | Should -Be $Before
            Assert-CharOnlyInformation
            Assert-CharResult -Label $script:Labels -Level "Information"
            Assert-CharNotBuilt
            @(Get-CharPermissionCall).Count | Should -Be 0
            @(Get-CharUnblocked).Count | Should -Be 0
        }
        It "-Confirm, all declined: asks once per ISO, builds nothing, logs one Information result for each and exits with 0" {
            $Root = New-CharHost
            # Compare the lab folder and Downloads only; the child PowerShell writes its own start-up cache under the profile
            $Watched = @((Join-Path -Path $Root -ChildPath "ozo-lab"), (Join-Path -Path $Root -ChildPath "Users\tester\Downloads"))
            $Before = @($Watched | ForEach-Object { Get-CharTree -Root $_ })
            $Result = Invoke-CharChild -Root $Root -Lab (Join-Path -Path $Root -ChildPath "ozo-lab") -Arguments "-Confirm" -Mode Command -Answers @("n", "n", "n", "n")
            $Result.Prompts | Should -Be 4 -Because ($Result.Output + $Result.Errors)
            $Result.Stray | Should -BeNullOrEmpty -Because "the script writes nothing to the pipeline"
            $Result.ExitCode | Should -Be 0
            ForEach ($Label in $script:Labels) { [Regex]::Matches($Result.Output, ("(?m)^LOG Information: [^\r\n]*" + $Label)).Count | Should -Be 1 }
            [Regex]::Matches($Result.Output, "(?m)^LOG (Warning|Error):").Count | Should -Be 0
            $Result.Output | Should -Not -Match "DID "
            @($Watched | ForEach-Object { Get-CharTree -Root $_ }) | Should -Be $Before
        }
        It "-Confirm: a declined ISO doesn't change the exit code: <Case>" -ForEach @(
            @{ Case = "Yes to an ISO that exists and is skipped, No to the other: exit 0"; Skip = $true; Expected = 0; Level = "Information" }
            @{ Case = "Yes to an ISO that can't be built, No to the other: exit 1"; Skip = $false; Expected = 1; Level = "Error" }
        ) {
            $Root = New-CharHost -WithOscdimg $false
            $Existing = Join-Path -Path $Root -ChildPath "Users\tester\Downloads\OZO-AD-Lab-Windows-Client.iso"
            If ($Skip) { [System.IO.File]::WriteAllText($Existing, "earlier") }
            $Result = Invoke-CharChild -Root $Root -Lab (Join-Path -Path $Root -ChildPath "ozo-lab") -Arguments "-AD -Confirm" -Mode Command -Answers @("y", "n")
            $Result.Prompts | Should -Be 2 -Because ($Result.Output + $Result.Errors)
            $Result.Stray | Should -BeNullOrEmpty -Because "the script writes nothing to the pipeline"
            $Result.ExitCode | Should -Be $Expected
            [Regex]::Matches($Result.Output, ("(?m)^LOG " + $Level + ": [^\r\n]*OZO-AD-Lab-Windows-Client")).Count | Should -Be 1
            [Regex]::Matches($Result.Output, "(?m)^LOG Information: [^\r\n]*OZO-AD-Lab-Windows-Server").Count | Should -Be 1
            [Regex]::Matches($Result.Output, "(?m)^LOG [A-Za-z]+: [^\r\n]*OZO-AD-Lab-Windows-Server").Count | Should -Be 1
        }
    }

    Describe "Message levels" {
        It "a clean build of all four logs Information only: first and last, and one result per ISO in the order Client, Server, AlmaLinux, Debian; each ISO is built once" {
            $null = New-CharHost
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 0
            Assert-CharOnlyInformation
            Assert-CharResult -Label $script:Labels -Level "Information"
            # The build record is fed: each ISO began to build once, and every step names an ISO
            Assert-CharBuilt -Label $script:Labels -Times 1
            @(Get-CharBuildStep -Step "Source").Count | Should -Be 2
            @(Get-CharBuildStep | Where-Object { (Resolve-CharStepLabel -Text $_.Text) -eq "" }).Count | Should -Be 0
        }
        It "logs a failed ISO's result as an Error and the others' as Information, in the same order" {
            $null = New-CharHost
            $global:OZOCharFail.Oscdimg = 2
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 1
            Assert-CharFrame
            Assert-CharResult -Label $script:WindowsLabels -Level "Error"
            Assert-CharResult -Label $script:LinuxLabels -Level "Information"
            @(Get-CharLevel -Level "Error").Count | Should -Be 2
            # Nothing unfinished is left anywhere
            @(Get-ChildItem -LiteralPath $Env:SystemDrive -Recurse -Filter "OZO-AD-*" -Force).Count | Should -Be 0
        }
        It "warns <Count> time(s), before any ISO's result, and still builds with exit 0, when <Case>" -ForEach @(
            @{ Case = "other accounts can change the lab folder"; Lab = "Writer"; Mount = ""; Count = 1 }
            @{ Case = "other accounts can change the Mount folder (D25)"; Lab = ""; Mount = "Writer"; Count = 1 }
            @{ Case = "other accounts can change both"; Lab = "Writer"; Mount = "Writer"; Count = 2 }
        ) {
            $Root = New-CharHost
            If ($Lab -ne "") { $global:OZOCharAclMode[(Join-Path -Path $Root -ChildPath "ozo-lab")] = $Lab }
            If ($Mount -ne "") { $global:OZOCharAclMode[(Join-Path -Path $Root -ChildPath "ozo-lab\Mount")] = $Mount }
            & $script:UnderTest
            $global:LASTEXITCODE | Should -Be 0
            $Warnings = @(Get-CharLevel -Level "Warning")
            $Warnings.Count | Should -Be $Count
            ForEach ($Warning in $Warnings) { $global:OZOCharLog.IndexOf($Warning) | Should -BeLessThan $global:OZOCharLog.IndexOf((Get-CharResult -Label "OZO-AD-Lab-Windows-Client")) }
            Assert-CharResult -Label $script:Labels -Level "Information"
        }
        It "warns once, before any result, that -PublicKeyPath is ignored with -AD alone, and exits with 0" {
            $Root = New-CharHost
            & $script:UnderTest -AD -PublicKeyPath (Join-Path -Path $Root -ChildPath "missing.pub")
            $global:LASTEXITCODE | Should -Be 0
            $Warnings = @(Get-CharLevel -Level "Warning")
            $Warnings.Count | Should -Be 1
            $global:OZOCharLog.IndexOf($Warnings[0]) | Should -BeLessThan $global:OZOCharLog.IndexOf((Get-CharResult -Label "OZO-AD-Lab-Windows-Client"))
            Assert-CharResult -Label $script:WindowsLabels -Level "Information"
        }
        It "warns once, and uses the running account's Downloads folder, when the desktop account's can't be found, and exits with 0" {
            $Root = New-CharHost
            $global:OZOCharExplorers.Add([PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "Explorer.EXE"); OwnerSid = $script:OtherOperator })
            # The test account isn't the operator here, so it would count as another account that can change the lab and Mount folders; make them a real lab's
            $global:OZOCharAclMode[(Join-Path -Path $Root -ChildPath "ozo-lab")] = "AdminOnly"; $global:OZOCharAclMode[(Join-Path -Path $Root -ChildPath "ozo-lab\Mount")] = "AdminOnly"
            & $script:UnderTest -AD
            $global:LASTEXITCODE | Should -Be 0
            @(Get-CharLevel -Level "Warning").Count | Should -Be 1
            Get-CharSavedName -Folder (Join-Path -Path $Root -ChildPath "Users\tester\Downloads") | Should -Be @("OZO-AD-Lab-Windows-Client.iso", "OZO-AD-Lab-Windows-Server.iso")
        }
        It "logs a Linux ISO's warning about an ignored build file just before its result, and still builds it with exit 0" {
            $Root = New-CharHost
            [System.IO.File]::WriteAllText((Join-Path -Path $Root -ChildPath "ozo-lab\Builds\Debian\stray.txt"), "stray")
            & $script:UnderTest -Linux
            $global:LASTEXITCODE | Should -Be 0
            $Warnings = @(Get-CharLevel -Level "Warning")
            $Warnings.Count | Should -Be 1
            $Warnings[0].Message | Should -BeLike "*OZO-Linux-Lab-Debian*"
            $global:OZOCharLog.IndexOf($Warnings[0]) | Should -Be ($global:OZOCharLog.IndexOf((Get-CharResult -Label "OZO-Linux-Lab-Debian")) - 1)
            Assert-CharResult -Label $script:LinuxLabels -Level "Information"
        }
        It "refuses before building, with one Error, no result and exit 1, when <Case>" -ForEach @(
            @{ Case = "File Explorer runs as two accounts"; Setup = { ForEach ($Sid in @("S-1-5-19", "S-1-5-18")) { $global:OZOCharExplorers.Add([PSCustomObject]@{ Name = "explorer.exe"; ExecutablePath = (Join-Path -Path $Env:SystemRoot -ChildPath "Explorer.EXE"); OwnerSid = $Sid }) } }; Arguments = @{} }
            @{ Case = "a -PublicKeyPath file doesn't exist"; Setup = { }; Arguments = @{ PublicKeyPath = "missing.pub" } }
            @{ Case = "-PublicKeyPath is given a key, not a path"; Setup = { }; Arguments = @{ PublicKeyPath = "<key>" } }
            @{ Case = "-LabPath is on the network"; Setup = { }; Arguments = @{ LabPath = "\\server\share\ozo-lab" } }
        ) {
            $Root = New-CharHost
            . $Setup
            # A key generated now stands for "<key>"; generating it in the data would run at discovery
            If ($Arguments.PublicKeyPath -eq "<key>") { $Arguments = @{ PublicKeyPath = (New-OZOTestKey) } }
            & $script:UnderTest @Arguments
            Assert-CharRefused -Root $Root
        }
    }
}
