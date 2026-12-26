# Live tests: mount a real, tiny ISO at a folder, the way the script mounts each evaluation ISO in the lab's Mount folder, and check staging and links. They run only when asked for, with $Env:OZO_LIVE_TESTS set to 1, and skip with that reason otherwise. Once asked for, a missing requirement fails each test that needs it and names the requirement: every test here needs an elevated session, and the mount tests also need the Windows ADK's oscdimg.exe. They never touch the lab folder: everything happens under the Pester TestDrive.
BeforeAll {
    # Load the opt-in and requirement check shared by the live tests
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOLiveTest.ps1")
    # Determine whether the session is elevated and oscdimg.exe is installed; list what each group of tests is missing
    $script:Elevated = (New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $script:Oscdimg = Join-Path -Path ${Env:ProgramFiles(x86)} -ChildPath "Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe"
    $script:StagingMissing = [System.Collections.Generic.List[String]]::new()
    # Determine if the session isn't elevated; every test needs it
    If ($script:Elevated -eq $false) { $script:StagingMissing.Add("an elevated session (Run as Administrator)") }
    $script:MountMissing = [System.Collections.Generic.List[String]]::new($script:StagingMissing)
    # Determine if oscdimg.exe is missing; the mount tests need it
    If ((Test-Path -LiteralPath $script:Oscdimg) -eq $false) { $script:MountMissing.Add(("the Windows ADK Deployment Tools' oscdimg.exe at " + $script:Oscdimg)) }
    # The mount tests mount an ISO only when they were asked for and nothing they need is missing; AfterAll cleans up only then
    $script:MountReady = ($script:OZOLiveAsked -eq $true -and $script:MountMissing.Count -eq 0)
    # Import the OZOLogger, OZO and OZOFiles modules at the exact versions the script requires, from their repositories' tags; the classes call their functions
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    # Load the script's classes from a copy without its #Requires lines, so OZOLogger needn't be installed
    $Text = Get-Content -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1") -Raw
    $Copy = Join-Path -Path $TestDrive -ChildPath "ozo-lab-customize-isos.ps1"
    Set-Content -LiteralPath $Copy -Value ($Text -replace '(?m)^#Requires .*\r?$', '') -Encoding Ascii
    . $Copy
    # Lay out a fake lab with a space and brackets in its path, and build a tiny ISO with one file in it
    $script:Lab = Join-Path -Path $TestDrive -ChildPath "live lab [1]"
    $script:Mount = Join-Path -Path $script:Lab -ChildPath "Mount"
    $script:ISO = Join-Path -Path $script:Lab -ChildPath "ISO\live-test.iso"
    $script:MountPoint = Join-Path -Path $script:Mount -ChildPath "live-test"
    ForEach ($Folder in @("Mount", "ISO", "Source", "Builds")) { $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:Lab -ChildPath $Folder) -Force }
    Set-Content -LiteralPath (Join-Path -Path $script:Lab -ChildPath "Source\hello.txt") -Value "hello"
    # An existing custom ISO where the Downloads copy goes makes the constructor skip the build, so the test can call the mount methods on their own; one only in the lab's ISO folder would be a kept ISO, which the constructor tries to save instead
    $script:Existing = Join-Path -Path $script:Lab -ChildPath "ISO\existing.iso"
    Set-Content -LiteralPath $script:Existing -Value "existing"
    # The operator is the running account, as in VMReadAccess.Live.Tests.ps1
    $script:Operator = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    If ($script:MountReady -eq $true) {
        $Process = Start-Process -Wait -NoNewWindow -PassThru -FilePath $script:Oscdimg -ArgumentList ("-u2 -udfver102 -lLIVETEST """ + (Join-Path -Path $script:Lab -ChildPath "Source") + """ """ + $script:ISO + """")
        If ($Process.ExitCode -ne 0) { throw ("oscdimg failed with exit code " + $Process.ExitCode) }
    }
    # New-LiveISO function; returns an OzoISO object whose constructor skipped the build
    Function New-LiveISO {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only creates an object in memory, because the constructor skips the build.')]
        [CmdletBinding()]
        Param ()
        [OzoISO]::new("Live", (Join-Path -Path $script:Lab -ChildPath "Builds"), $script:Existing, $script:Mount, (Join-Path -Path $script:Lab -ChildPath "absent.iso"), $script:Lab, 1, $script:ISO, $script:Operator)
    }
}

AfterAll {
    # Remove any mount point and dismount the image, whatever the tests left
    If ($script:MountReady -eq $true) {
        $null = & (Join-Path -Path $Env:SystemRoot -ChildPath "System32\mountvol.exe") $script:MountPoint /D 2>&1
        Dismount-DiskImage -ImagePath $script:ISO -ErrorAction SilentlyContinue | Out-Null
    }
}

Describe "Live: setup" {
    It "loads the script's classes, so even a run that wasn't asked for proves the file works" {
        [OzoISO] -as [Type] | Should -Not -BeNullOrEmpty
    }
}

Describe "Live: mounting an ISO at a folder" {
    BeforeEach {
        # Skip unless asked for; once asked for, fail and name anything missing
        Assert-OZOLiveRequirement -Missing $script:MountMissing
    }
    It "mounts without a drive letter at the folder, shows the ISO's files there, then removes the mount point and dismounts" {
        $ISOObject = New-LiveISO
        $ISOObject.Skipped | Should -BeTrue
        $ISOObject.PrepareMountPoint($script:MountPoint, $script:ISO) | Should -BeTrue
        $ISOObject.MountISO($script:ISO, $script:MountPoint) | Should -BeTrue
        $ISOObject.Messages -join ";" | Should -Not -Match "Failed"
        [OzoISO]::TestReparsePoint($script:MountPoint) | Should -BeTrue
        Get-Content -LiteralPath (Join-Path -Path $script:MountPoint -ChildPath "hello.txt") | Should -Be "hello"
        (Get-DiskImage -ImagePath $script:ISO | Get-Volume).DriveLetter | Should -BeNullOrEmpty
        # The mount point folder inherits Mount's permissions and adds none of its own
        @((Get-Acl -LiteralPath $script:MountPoint).Access | Where-Object { $_.IsInherited -eq $false }).Count | Should -Be 0
        $ISOObject.ReleaseISO($script:ISO, $script:MountPoint) | Should -BeTrue
        [OzoISO]::TestEntry($script:MountPoint) | Should -BeFalse
        (Get-DiskImage -ImagePath $script:ISO).Attached | Should -BeFalse
    }
    It "removes a stale mount point whose image was dismounted, and an image left mounted, then mounts again" {
        # Leave a mount point behind, as a run killed after mounting would, then dismount the image under it
        $First = New-LiveISO
        $First.PrepareMountPoint($script:MountPoint, $script:ISO) | Should -BeTrue
        $First.MountISO($script:ISO, $script:MountPoint) | Should -BeTrue
        Dismount-DiskImage -ImagePath $script:ISO -ErrorAction Stop | Out-Null
        [OzoISO]::TestEntry($script:MountPoint) | Should -BeTrue
        [OzoISO]::TestReparsePoint($script:MountPoint) | Should -BeTrue
        # Mount the image again with a drive letter, as someone opening it in Explorer would
        Mount-DiskImage -ImagePath $script:ISO -ErrorAction Stop | Out-Null
        $Second = New-LiveISO
        $Second.PrepareMountPoint($script:MountPoint, $script:ISO) | Should -BeTrue
        ($Second.Messages -join ";") | Should -Match "left by an interrupted earlier run"
        ($Second.Messages -join ";") | Should -Match "was already mounted"
        [OzoISO]::TestReparsePoint($script:MountPoint) | Should -BeFalse
        (Get-DiskImage -ImagePath $script:ISO).Attached | Should -BeFalse
        $Second.MountISO($script:ISO, $script:MountPoint) | Should -BeTrue
        $Second.ReleaseISO($script:ISO, $script:MountPoint) | Should -BeTrue
        [OzoISO]::TestEntry($script:MountPoint) | Should -BeFalse
    }
}

Describe "Live: staging and links (D9)" {
    BeforeEach {
        # Skip unless asked for; once asked for, fail and name anything missing
        Assert-OZOLiveRequirement -Missing $script:StagingMissing
    }
    It "removes only the junction, never its target or the target's files, when mountvol /D is given a junction (PaulBlart)" {
        $Target = Join-Path -Path $TestDrive -ChildPath "junction target"
        $null = New-Item -ItemType Directory -Path $Target -Force
        Set-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") -Value "keep"
        $Link = Join-Path -Path $script:Mount -ChildPath "junction-test"
        $null = New-Item -ItemType Junction -Path $Link -Target $Target
        $Process = Start-Process -Wait -NoNewWindow -PassThru -FilePath (Join-Path -Path $Env:SystemRoot -ChildPath "System32\mountvol.exe") -ArgumentList ("""" + $Link + """ /D")
        # Whatever mountvol reports, the target and its file must survive
        Get-Content -LiteralPath (Join-Path -Path $Target -ChildPath "keep.txt") | Should -Be "keep"
        # Record what mountvol did with the junction itself, for the knowledge file
        Write-Information -InformationAction Continue -MessageData ("mountvol /D on a junction exited with " + $Process.ExitCode + "; the junction " + $(If ([OzoISO]::TestEntry($Link)) { "still exists" } Else { "was removed" }))
        If ([OzoISO]::TestEntry($Link)) { [System.IO.Directory]::Delete($Link) }
    }
    It "creates the staging folder for administrators only, owned by Administrators, and removes it" {
        $Staging = Join-Path -Path $script:Mount -ChildPath "Live.staging"
        $ISOObject = New-LiveISO
        $ISOObject.PrepareStaging($Staging) | Should -BeTrue
        $Acl = Get-Acl -LiteralPath $Staging
        Test-OZOAdminOnlyAcl -AclObject $Acl -RequireAdminOwner | Should -BeTrue
        $Acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value | Should -Be "S-1-5-32-544"
        $ISOObject.RemoveStaging($Staging)
        [OzoISO]::TestEntry($Staging) | Should -BeFalse
    }
    It "copies a build folder with robocopy without following a junction in it" {
        $Build = Join-Path -Path $script:Lab -ChildPath "Builds\Robo"
        $Elsewhere = Join-Path -Path $TestDrive -ChildPath "robo elsewhere"
        $null = New-Item -ItemType Directory -Path $Build, $Elsewhere -Force
        Set-Content -LiteralPath (Join-Path -Path $Build -ChildPath "Autounattend.xml") -Value "xml"
        Set-Content -LiteralPath (Join-Path -Path $Elsewhere -ChildPath "secret.txt") -Value "secret"
        $null = New-Item -ItemType Junction -Path (Join-Path -Path $Build -ChildPath "link") -Target $Elsewhere
        $Staging = Join-Path -Path $script:Mount -ChildPath "Robo.staging"
        $ISOObject = New-LiveISO
        $ISOObject.PrepareStaging($Staging) | Should -BeTrue
        $ISOObject.CopyBuildFiles($Build, $Staging) | Should -BeTrue
        Get-Content -LiteralPath (Join-Path -Path $Staging -ChildPath "Autounattend.xml") | Should -Be "xml"
        Test-Path -LiteralPath (Join-Path -Path $Staging -ChildPath "link") | Should -BeFalse
        $ISOObject.RemoveStaging($Staging)
        [System.IO.Directory]::Delete((Join-Path -Path $Build -ChildPath "link"))
        Get-Content -LiteralPath (Join-Path -Path $Elsewhere -ChildPath "secret.txt") | Should -Be "secret"
    }
}
