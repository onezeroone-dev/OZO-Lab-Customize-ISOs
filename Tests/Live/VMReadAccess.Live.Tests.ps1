# Live tests (tag HyperV): a Hyper-V VM can start from an ISO rebuilt after it was attached, when the ISO has the script's permissions (D26). They repeat the 2026-12-19 experiment with a throwaway Generation 2 VM named "OZO ISO ACL Test <8 hex>" (no disk, no network) and a tiny ISO in a new, uniquely named temp folder, and remove only that VM and that folder. They run only when asked for, with $Env:OZO_LIVE_TESTS set to 1, and skip with that reason otherwise. Once asked for, they need Hyper-V and an account that can manage it (a member of Hyper-V Administrators is enough; no elevation), and fail, naming what is missing, without them; to leave them out of a run of the whole Tests\Live folder, add -ExcludeTagFilter HyperV. They never touch a lab VM or the lab folder.
BeforeAll {
    # Import the OZOLogger, OZO and OZOFiles modules at the exact versions the script requires, from their repositories' tags; the classes call their functions, and the tiny-ISO helper
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestISO.ps1")
    # Load the opt-in and requirement check shared by the live tests
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOLiveTest.ps1")
    # Load the script's classes from a copy without its #Requires lines, so the session needn't be elevated
    $Text = Get-Content -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1") -Raw
    $Copy = Join-Path -Path $TestDrive -ChildPath "ozo-lab-customize-isos.ps1"
    Set-Content -LiteralPath $Copy -Value ($Text -replace '(?m)^#Requires .*\r?$', '') -Encoding Ascii
    . $Copy
    # Control variable; no missing requirement means the tests can run, once asked for
    $script:Missing = $null
    # Determine if the live tests weren't asked for
    If ($script:OZOLiveAsked -eq $false) {
        # Live tests weren't asked for; check and create nothing, so each test skips
    # ElseIf determine if the Hyper-V PowerShell module is missing
    } ElseIf ($null -eq (Get-Module -ListAvailable -Name Hyper-V)) {
        # Module is missing; record the requirement
        $script:Missing = "the Hyper-V PowerShell module (turn on the Hyper-V feature, with its management tools)"
    } Else {
        # Module is installed; try to get the Hyper-V host, which fails if this account can't manage Hyper-V
        Try {
            $null = Get-VMHost -ErrorAction Stop
            # Success
        } Catch {
            # Failure; record the requirement
            $script:Missing = ("an account that can manage Hyper-V, such as a member of Hyper-V Administrators (" + $_.Exception.Message + ")")
        }
    }
    # Set the operator to the running account, so the test keeps full control of the ISO it gives the script's permissions
    $script:Operator = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    # Create the tiny ISO's bytes; nothing is created yet that AfterAll would remove
    $script:Bytes = New-OZOTestISO
    $script:VMId = $null
    $script:Folder = $null
    # Determine if the tests were asked for and can run
    If ($script:OZOLiveAsked -eq $true -and $null -eq $script:Missing) {
        # Tests can run; set a unique VM name
        [String] $Hex = [Guid]::NewGuid().ToString("N").Substring(0, 8)
        $script:VMName = ("OZO ISO ACL Test " + $Hex)
        # Determine if a VM with that name already exists; stop rather than touch a VM the tests didn't create
        If ($null -ne (Get-VM -Name $script:VMName -ErrorAction SilentlyContinue)) { throw ("A VM named " + $script:VMName + " already exists; run the tests again") }
        # Create the test's own temp folder and write the ISO in it
        $script:Folder = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ("OZO-ISO-ACL-Test-" + $Hex)
        $null = New-Item -ItemType Directory -Path $script:Folder -ErrorAction Stop
        $script:ISO = Join-Path -Path $script:Folder -ChildPath "test.iso"
        [System.IO.File]::WriteAllBytes($script:ISO, $script:Bytes)
        # Create the VM in that folder with no disk; keep its ID, so AfterAll removes only this VM; remove its network adapter
        $VM = New-VM -Name $script:VMName -Generation 2 -NoVHD -MemoryStartupBytes 128MB -Path $script:Folder -ErrorAction Stop
        $script:VMId = $VM.Id
        Get-VMNetworkAdapter -VM $VM | Remove-VMNetworkAdapter -ErrorAction Stop
        # Attach the ISO; Hyper-V gives this VM its own read entry on this first ISO only
        Add-VMDvdDrive -VM $VM -Path $script:ISO -ErrorAction Stop
    }
    # Reset-LiveISO function; deletes the attached ISO and writes a new one at the same path, as a rebuild does, with 1.0.2's permissions or the script's
    Function Reset-LiveISO {
        # Parameters
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes only the ISO in the test''s own temp folder.')]
        [CmdletBinding()]
        Param ([ValidateSet("1.0.2", "Script")][String]$Permissions)
        # Delete the ISO and write a new one at the same path, which drops the VM's own read entry
        [System.IO.File]::Delete($script:ISO)
        [System.IO.File]::WriteAllBytes($script:ISO, $script:Bytes)
        # Determine if the script's permissions were asked for
        If ($Permissions -eq "Script") {
            # Script's permissions; call the script's own SecureISO method
            $Base = [OzoISOBase]::new()
            If ($Base.SecureISO($script:ISO, $script:Operator) -eq $false) { throw ("SecureISO failed: " + ($Base.Messages -join "; ")) }
        } Else {
            # 1.0.2's permissions; give full control to the operator, Administrators and SYSTEM only, and protect the list
            $Security = New-Object -TypeName System.Security.AccessControl.FileSecurity
            $Security.SetAccessRuleProtection($true, $false)
            ForEach ($Sid in @($script:Operator, "S-1-5-32-544", "S-1-5-18")) { $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid), "FullControl", "Allow")) }
            Set-Acl -LiteralPath $script:ISO -AclObject $Security -ErrorAction Stop
        }
    }
    # Stop-LiveVM function; turns the test's VM off if it is running
    Function Stop-LiveVM {
        # Parameters
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it stops only the test''s own VM.')]
        [CmdletBinding()]
        Param ()
        # Get the test's VM by its ID; determine if it is not off, and turn it off
        $VM = Get-VM -Id $script:VMId -ErrorAction Stop
        If ($VM.State -ne "Off") { Stop-VM -VM $VM -TurnOff -Force -ErrorAction Stop }
    }
}

AfterAll {
    # Determine if the tests created a VM; remove only that VM, by its ID, turning it off first
    If ($null -ne $script:VMId) {
        $VM = Get-VM -Id $script:VMId -ErrorAction SilentlyContinue
        If ($null -ne $VM) {
            If ($VM.State -ne "Off") { Stop-VM -VM $VM -TurnOff -Force -ErrorAction Continue }
            Remove-VM -VM $VM -Force -ErrorAction Continue
        }
    }
    # Determine if the tests created a folder whose name is still the test's own and it exists; remove only that folder
    If ($null -ne $script:Folder -and (Split-Path -Path $script:Folder -Leaf) -match '^OZO-ISO-ACL-Test-[0-9a-f]{8}$' -and (Test-Path -LiteralPath $script:Folder) -eq $true) {
        Remove-Item -LiteralPath $script:Folder -Recurse -Force -ErrorAction Continue
    }
}

Describe "Live: a VM reads an ISO rebuilt after it was attached (D26)" -Tag "HyperV" {
    BeforeEach {
        # Skip unless asked for; once asked for, fail and name anything missing
        Assert-OZOLiveRequirement -Missing $script:Missing
    }
    AfterEach {
        # Determine if the tests created their VM; turn it off after each test
        If ($null -ne $script:VMId) { Stop-LiveVM }
    }
    It "control: the VM can't start from a rebuilt ISO with 1.0.2's permissions (Access is denied, 0x80070005)" {
        # Rebuild the ISO with 1.0.2's permissions
        Reset-LiveISO -Permissions "1.0.2"
        $Failure = $null
        # Try to start the VM, which must fail
        Try {
            Start-VM -VM (Get-VM -Id $script:VMId) -ErrorAction Stop
            # Success; Failure stays null and the test fails below
        } Catch {
            # Failure; keep the error to check
            $Failure = $_
        }
        $Failure | Should -Not -BeNullOrEmpty
        # Hyper-V reports HResult 0x80131500 for every failure, so match the error ID or the message, never the HResult
        ($Failure.FullyQualifiedErrorId -like "AccessDenied,*" -or $Failure.Exception.Message -match "0x80070005") | Should -BeTrue
    }
    It "the VM starts from a rebuilt ISO with the script's permissions" {
        # Rebuild the ISO with the script's permissions; Hyper-V's VMs must have read (FR)
        Reset-LiveISO -Permissions "Script"
        $Sddl = (Get-Acl -LiteralPath $script:ISO).GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
        $Sddl | Should -BeLike "*(A;;FR;;;S-1-5-83-0)*"
        # Start the VM; it must start and be running
        { Start-VM -VM (Get-VM -Id $script:VMId) -ErrorAction Stop } | Should -Not -Throw
        (Get-VM -Id $script:VMId).State | Should -Be "Running"
    }
}
