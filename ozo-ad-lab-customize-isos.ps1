#Requires -Version 5.1
#Requires -Modules @{ModuleName="OZOLogger";ModuleVersion="1.1.0"}
#Requires -RunAsAdministrator

<#PSScriptInfo
    .VERSION 1.1.0
    .GUID 107291d5-0444-4f57-b173-8578b222576b
    .AUTHOR Andy Lievertz <alievertz@onezeroone.dev>
    .COMPANYNAME One Zero One
    .COPYRIGHT Copyright (C) 2025-2026 Andy Lievertz. Released under the GNU General Public License, version 2 only (GPL-2.0-only).
    .TAGS
    .LICENSEURI https://github.com/onezeroone-dev/OZO-AD-Lab-Customize-ISOs/blob/main/LICENSE
    .PROJECTURI https://github.com/onezeroone-dev/OZO-AD-Lab-Customize-ISOs
    .ICONURI
    .EXTERNALMODULEDEPENDENCIES
    .REQUIREDSCRIPTS
    .EXTERNALSCRIPTDEPENDENCIES
    .RELEASENOTES https://github.com/onezeroone-dev/OZO-AD-Lab-Customize-ISOs/blob/main/CHANGELOG.md
#>

<#
    .SYNOPSIS
    Builds the two custom installer ISOs for the One Zero One Active Directory lab.
    .DESCRIPTION
    The ozo-ad-lab-customize-isos script builds OZO-AD-Lab-Client.iso and OZO-AD-Lab-Server.iso from the Windows evaluation ISOs and the OZO Lab release in the lab folder, and saves them in your Downloads folder. It is the customization operator's last step: hand the two ISOs to whoever installs the lab, who runs ozo-lab-implement-prerequisites -Installation and then ozo-lab-create-vms -AD. The ISOs contain Microsoft's evaluation software, so hand them only to people building the lab for the same organisation as you, and don't publish them.

    Run ozo-lab-implement-prerequisites -Customization first; it installs the Windows ADK Deployment Tools, extracts the OZO Lab release to C:\ozo-lab and downloads the evaluation ISOs into its ISO folder.

    For each ISO, the script copies the build folder (Builds\Windows Client or Builds\Windows Server, where the operator edits the answer file and build scripts) into a new staging folder in the lab's Mount folder that only administrators can change. It copies without following junctions or symbolic links, refuses a build folder that is, or holds, one (the operator can turn a build folder into a junction), and never writes, moves or deletes anything in the build folder. It then mounts the evaluation ISO without a drive letter at a folder in the lab's Mount folder (for example C:\ozo-lab\Mount\microsoft-windows-client-evaluation), so it never appears in File Explorer as a drive, and copies its contents into the staging folder, where the ISO's files replace any of the operator's files with the same name. It keeps only the Windows edition the lab uses (index 1 of the client evaluation ISO, index 2 of the server evaluation ISO) and creates the ISO with oscdimg. The staging folder is removed at the end, even after a failure, so the build needs no more disk space than earlier versions, which copied the evaluation ISO into the build folder.

    The ISOs are saved in the Downloads folder of the account signed in to the desktop, which may not be the elevated account running the script. Each ISO is given its own permissions (full control for that account, Administrators and SYSTEM) while it is still in the lab's ISO folder, and only then moved; the script refuses to save an ISO in a Downloads folder that is, or sits below, a junction or symbolic link. If File Explorer runs as more than one account in this session, the script can't tell whose Downloads folder to use, so it builds nothing, names the accounts and exits with 1. If accounts other than administrators and the operator can change the lab folder, as they can a C:\ozo-ad-lab from earlier versions, the script warns, but still builds.

    The mount point is always removed and the evaluation ISO always dismounted, even after a failure. A mount point or mounted evaluation ISO left by an interrupted earlier run is removed or dismounted first. The Mount folder must exist; ozo-lab-implement-prerequisites -Customization creates it. An ISO that already exists in your Downloads folder or the lab's ISO folder is reported as skipped and isn't built again; one in your Downloads folder is unblocked first, and if that fails, the failure is reported instead. An ISO is not built if its evaluation ISO, build folder or the Mount folder is missing, or if oscdimg.exe isn't installed.

    The script writes its messages through OZOLogger. It exits with 0 when every ISO it was asked to build was built or was skipped because it already existed, and 1 otherwise.
    .PARAMETER OZOADLabDir
    Specifies the lab folder that ozo-lab-implement-prerequisites -Customization creates. The alias is OZOLabDir. If you don't give it, the script uses $Env:SystemDrive\ozo-lab, or $Env:SystemDrive\ozo-ad-lab from earlier versions if only that folder exists. A folder you give is used exactly, without that fallback.
    .PARAMETER WhatIf
    Shows which ISOs the script would build, without building anything.
    .PARAMETER Confirm
    Prompts you for confirmation before building each ISO.
    .EXAMPLE
    ozo-ad-lab-customize-isos
    Builds both custom ISOs from the lab folder C:\ozo-lab, and saves them in your Downloads folder.
    .EXAMPLE
    ozo-ad-lab-customize-isos -OZOADLabDir "D:\ozo-lab"
    Builds both custom ISOs from the lab folder D:\ozo-lab.
    .EXAMPLE
    ozo-ad-lab-customize-isos -WhatIf
    Shows which ISOs the script would build, without building anything.
    .INPUTS
    None. You can't pipe objects to this script.
    .OUTPUTS
    None. The script writes its results through OZOLogger, and its exit code is 0 or 1.
    .LINK
    https://github.com/onezeroone-dev/OZO-AD-Lab-Customize-ISOs/blob/main/README.md
    .LINK
    https://onezeroone.dev/ozo-lab-part-ii-customize-the-installer-isos/
    .NOTES
    Run this script in an Administrator PowerShell session (Windows PowerShell 5.1 or PowerShell 7). It requires the OZOLogger 1.1.0 module and the Windows ADK Deployment Tools. The ISOs it builds contain Microsoft evaluation software, so Microsoft's licence terms for that software apply to them; don't publish them.

    Copyright (C) 2025-2026 Andy Lievertz. SPDX-License-Identifier: GPL-2.0-only. This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License version 2 as published by the Free Software Foundation. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See https://www.gnu.org/licenses/old-licenses/gpl-2.0.html for details.
#>

# Parameters
[CmdletBinding(SupportsShouldProcess = $true)] Param(
    [Parameter(Mandatory=$false,HelpMessage="Specifies the lab folder that ozo-lab-implement-prerequisites -Customization creates.")][Alias("OZOLabDir")][String]$OZOADLabDir = (Join-Path -Path $Env:SystemDrive -ChildPath "ozo-lab")
)

# CLASSES
# Main class
Class Main {
    # PROPERTIES: Strings
    [String] $downloadsDirectory = $null
    [String] $ozoADLabDirectory  = $null
    # PROPERTIES: PSCustomObjects
    [PSCustomObject] $ozoLogger = $null
    # PROPERTIES: PSCustomObject Lists
    [System.Collections.Generic.List[PSCustomObject]] $ozoISOs = @()
    # PROPERTIES: Int32s
    [Int32] $ExitCode = 0
    # METHODS: Constructor method
    Main($OZOADLabDir,$DirBound,$Cmdlet) {
        # Create a logger object
        $this.ozoLogger = (New-OZOLogger)
        # Log a process start message
        $this.ozoLogger.Write("Process starting.","Information")
        # Set the operator: the account the desktop is signed in as, which may not be the elevated account running this script; the ISOs go to its Downloads folder (D9)
        [String] $CurrentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        [String[]] $DesktopSids = [Main]::GetDesktopSids()
        # Determine if Explorer runs as more than one account in this session; then the operator is unknown, so refuse (the human, 2026-12-07)
        If ($DesktopSids.Count -gt 1) {
            # Several accounts; log the refusal naming each, set the exit code and build nothing
            $this.ozoLogger.Write(("Refusing to build the ISOs, because File Explorer runs as more than one account in this session: " + (@($DesktopSids | ForEach-Object { [Main]::GetAccountName($_) + " (" + $_ + ")" }) -join " and ") + ". The script can't tell which account the ISOs are for. Close the File Explorer windows of every account but yours, or sign out and back in, and run this script again."),"Error")
            $this.ExitCode = 1
            $this.ozoLogger.Write("Process complete.","Information")
            return
        }
        [String] $OperatorSid = ""
        # Determine if one desktop account was found
        If ($DesktopSids.Count -eq 1) { $OperatorSid = $DesktopSids[0] }
        $this.downloadsDirectory = (Join-Path -Path $Env:USERPROFILE -ChildPath "Downloads")
        # Determine if the desktop is signed in as another account than the one running the script
        If ([String]::IsNullOrEmpty($OperatorSid) -eq $false -And $OperatorSid -ne $CurrentSid) {
            # Desktop account differs; find its Downloads folder
            [String] $OperatorDownloads = [Main]::GetDownloadsDirectory($OperatorSid)
            [String] $OperatorName = [Main]::GetAccountName($OperatorSid)
            # Determine if its Downloads folder was found
            If ([String]::IsNullOrEmpty($OperatorDownloads) -eq $false -And (Test-Path -LiteralPath $OperatorDownloads -PathType Container) -eq $true) {
                # Downloads folder found; use it and log it
                $this.downloadsDirectory = $OperatorDownloads
                $this.ozoLogger.Write(("Saving the ISOs in " + $OperatorDownloads + ", the Downloads folder of " + $OperatorName + ", who is signed in to this desktop."),"Information")
            } Else {
                # Downloads folder not found; warn, and use the running account's
                $this.ozoLogger.Write(("Unable to find the Downloads folder of " + $OperatorName + ", who is signed in to this desktop, so saving the ISOs in " + $this.downloadsDirectory + "."),"Warning")
            }
        } Else {
            # Desktop account is the running account, or unknown; the running account is the operator
            $OperatorSid = $CurrentSid
        }
        # Choose the lab folder; an explicit -OZOADLabDir is used exactly
        $this.ozoADLabDirectory = [Main]::ResolveLabDir($DirBound,$OZOADLabDir,(Join-Path -Path $Env:SystemDrive -ChildPath "ozo-lab"),(Join-Path -Path $Env:SystemDrive -ChildPath "ozo-ad-lab"))
        # Determine if the folder from earlier versions is used
        If ($this.ozoADLabDirectory -ne $OZOADLabDir) {
            # Earlier folder is used; log it
            $this.ozoLogger.Write(("Using " + $this.ozoADLabDirectory + " from an earlier version of the lab, because " + $OZOADLabDir + " doesn't exist."),"Information")
        }
        # Determine if accounts other than administrators and the operator can change the lab folder, as they can a C:\ozo-ad-lab from earlier versions; warn, but keep building, for backwards compatibility
        [String[]] $Writers = [Main]::GetOtherWriters($this.ozoADLabDirectory,$OperatorSid)
        If ($Writers.Count -gt 0) {
            # Other accounts can change it; warn
            $this.ozoLogger.Write(($this.ozoADLabDirectory + " can be changed by " + ($Writers -join ", ") + ", not only by administrators and the operator, so another account could change the answer files and build scripts that go into the ISOs. To build from a folder that only administrators can change, run ozo-lab-implement-prerequisites -Customization, which creates C:\ozo-lab, and copy your changes into its Builds folder."),"Warning")
        }
        # Determine if ShouldProcess confirms building the client ISO
        If ($Cmdlet.ShouldProcess("OZO-AD-Lab-Client.iso","Build custom ISO")) {
            # ShouldProcess confirms; build the client ISO from the label, build folder, Downloads path, mount folder, output path, WIM folder, source index and source ISO
            $this.ozoISOs.Add(([OzoISO]::new(
                "OZO-AD-Lab-Client",
                [Main]::ResolveBuildDir((Join-Path -Path $this.ozoADLabDirectory -ChildPath "Builds"),"Windows Client","Client"),
                (Join-Path -Path $this.downloadsDirectory -ChildPath "OZO-AD-Lab-Client.iso"),
                (Join-Path -Path $this.ozoADLabDirectory  -ChildPath "Mount"),
                (Join-Path -Path $this.ozoADLabDirectory  -ChildPath "ISO\OZO-AD-Lab-Client.iso"),
                (Join-Path -Path $this.ozoADLabDirectory  -ChildPath "WIM\Windows Client"),
                1,
                (Join-Path -Path $this.ozoADLabDirectory -ChildPath "ISO\microsoft-windows-client-evaluation.iso"),
                $OperatorSid
            )))
        } Else {
            # ShouldProcess does not confirm; log it
            $this.ozoLogger.Write("OZO-AD-Lab-Client results: not built, because -WhatIf was used or the confirmation was declined.","Information")
        }
        # Determine if ShouldProcess confirms building the server ISO
        If ($Cmdlet.ShouldProcess("OZO-AD-Lab-Server.iso","Build custom ISO")) {
            # ShouldProcess confirms; build the server ISO from the label, build folder, Downloads path, mount folder, output path, WIM folder, source index and source ISO
            $this.ozoISOs.Add(([OzoISO]::new(
                "OZO-AD-Lab-Server",
                [Main]::ResolveBuildDir((Join-Path -Path $this.ozoADLabDirectory -ChildPath "Builds"),"Windows Server","Server"),
                (Join-Path -Path $this.downloadsDirectory -ChildPath "OZO-AD-Lab-Server.iso"),
                (Join-Path -Path $this.ozoADLabDirectory  -ChildPath "Mount"),
                (Join-Path -Path $this.ozoADLabDirectory  -ChildPath "ISO\OZO-AD-Lab-Server.iso"),
                (Join-Path -Path $this.ozoADLabDirectory  -ChildPath "WIM\Windows Server"),
                2,
                (Join-Path -Path $this.ozoADLabDirectory -ChildPath "ISO\microsoft-windows-server-evaluation.iso"),
                $OperatorSid
            )))
        } Else {
            # ShouldProcess does not confirm; log it
            $this.ozoLogger.Write("OZO-AD-Lab-Server results: not built, because -WhatIf was used or the confirmation was declined.","Information")
        }
        # Iterate over the ISOs; log each one's results and set the exit code
        ForEach ($ozoISO in $this.ozoISOs) {
            # Log the results for the current ISO
            $this.ozoLogger.Write(($ozoISO.CustomIsoLabel + " results: " + ($ozoISO.Messages -Join(";"))),"Information")
            # Determine if the ISO was neither built nor skipped because it already exists
            If ($ozoISO.Succeeded -eq $false -And $ozoISO.Skipped -eq $false) {
                # ISO was not built; set the exit code to 1
                $this.ExitCode = 1
            }
        }
        # Log a process end message
        $this.ozoLogger.Write("Process complete.","Information")
    }
    # METHODS: TestSidFormat static method
    static [Boolean] TestSidFormat([String]$Sid) {
        # Return whether the text is a SID made only of S-1- and digits and hyphens, so it is safe in a CIM filter
        return ($Sid -match '^S-1-[0-9-]+$')
    }
    # METHODS: GetDesktopSids static method
    static [String[]] GetDesktopSids() {
        # Try to read the owner SIDs of the Windows File Explorer processes in this session; only $Env:SystemRoot\explorer.exe counts, so a program named explorer.exe elsewhere can't pose as the desktop; never guess the desktop account
        [System.Collections.Generic.List[String]] $Sids = @()
        Try {
            [Int32] $SessionId = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
            [String] $ExplorerPath = (Join-Path -Path $Env:SystemRoot -ChildPath "explorer.exe")
            # Iterate over this session's explorer.exe processes; skip any that isn't Windows' own
            ForEach ($Explorer in @(Get-CimInstance -ClassName Win32_Process -Filter ("Name='explorer.exe' AND SessionId=" + $SessionId) -ErrorAction Stop)) {
                If ([String]::IsNullOrEmpty([String]$Explorer.ExecutablePath) -eq $true -Or [String]::Equals([String]$Explorer.ExecutablePath,$ExplorerPath,[System.StringComparison]::OrdinalIgnoreCase) -eq $false) { continue }
                $Owner = Invoke-CimMethod -InputObject $Explorer -MethodName GetOwnerSid -ErrorAction Stop
                # Determine if the owner couldn't be read; then the desktop account is unknown
                If ($null -eq $Owner -Or [Int32]$Owner.ReturnValue -ne 0 -Or [Main]::TestSidFormat([String]$Owner.Sid) -eq $false) {
                    return [String[]]@()
                }
                # Keep each owner once
                If ($Sids -notcontains [String]$Owner.Sid) { $Sids.Add([String]$Owner.Sid) }
            }
        } Catch {
            # Failure; the desktop account is unknown
            return [String[]]@()
        }
        # Return the owners
        return $Sids.ToArray()
    }
    # METHODS: GetDownloadsDirectory static method
    static [String] GetDownloadsDirectory([String]$Sid) {
        # Try to find the account's profile folder; the SID was checked to hold only digits and hyphens, so it is safe in the filter
        Try {
            # Determine if the SID isn't well formed
            If ([Main]::TestSidFormat($Sid) -eq $false) {
                # SID isn't well formed; return an empty string
                return ""
            }
            $UserProfile = @(Get-CimInstance -ClassName Win32_UserProfile -Filter ("SID='" + $Sid + "'") -ErrorAction Stop)
            # Determine if the profile wasn't found
            If ($UserProfile.Count -eq 0 -Or [String]::IsNullOrEmpty([String]$UserProfile[0].LocalPath) -eq $true) {
                # Profile wasn't found; return an empty string
                return ""
            }
            # Success; return its Downloads folder
            return (Join-Path -Path ([String]$UserProfile[0].LocalPath) -ChildPath "Downloads")
        } Catch {
            # Failure; return an empty string
            return ""
        }
    }
    # METHODS: GetAccountName static method
    static [String] GetAccountName([String]$Sid) {
        # Try to translate the SID to an account name
        Try {
            return (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid).Translate([System.Security.Principal.NTAccount]).Value
        } Catch {
            # Failure; return the SID itself
            return $Sid
        }
    }
    # METHODS: GetOtherWriters static method
    static [String[]] GetOtherWriters([String]$LabDir,[String]$OperatorSid) {
        # Set up the accounts found; read the lab folder's Allow entries, inherited ones included, because a folder from earlier versions inherits from the drive
        [System.Collections.Generic.List[String]] $Writers = @()
        Try {
            # Determine if the lab folder is missing; validation reports it
            If ((Test-Path -LiteralPath $LabDir -PathType Container) -eq $false) {
                return $Writers.ToArray()
            }
            $Acl = Get-Acl -LiteralPath $LabDir -ErrorAction Stop
            ForEach ($Rule in @($Acl.GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]))) {
                [String] $Sid = $Rule.IdentityReference.Value
                # Determine if the entry is a Deny entry, or for Administrators, SYSTEM, the operator, CREATOR OWNER (which only stands in for the creator of each new item) or OWNER RIGHTS (which limits an owner)
                If ([String]$Rule.AccessControlType -ne "Allow" -Or @("S-1-5-32-544","S-1-5-18","S-1-3-0","S-1-3-4",$OperatorSid) -contains $Sid) { continue }
                # Read the access mask as an unsigned number; generic rights read as negative numbers
                [Int64] $Mask = [Int64][BitConverter]::ToUInt32([BitConverter]::GetBytes([Int32]$Rule.FileSystemRights),0)
                # Determine if the entry grants any write right: WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL or GENERIC_WRITE
                If (($Mask -band [Int64]1343029590) -ne 0) {
                    # Entry grants write; keep the account's name once
                    [String] $Name = [Main]::GetAccountName($Sid)
                    If ($Writers -notcontains $Name) { $Writers.Add($Name) }
                }
            }
        } Catch {
            # Failure; an unreadable folder is reported by the build itself, so return what was found
            $null = $_
        }
        # Return the accounts
        return $Writers.ToArray()
    }
    # METHODS: ResolveBuildDir static method
    static [String] ResolveBuildDir([String]$BuildsDir,[String]$Name,[String]$EarlierName) {
        [String] $BuildDir = Join-Path -Path $BuildsDir -ChildPath $Name
        [String] $EarlierDir = Join-Path -Path $BuildsDir -ChildPath $EarlierName
        # Determine if only the folder with the earlier name exists, as in a lab folder made by an earlier version of the lab
        If ((Test-Path -LiteralPath $BuildDir) -eq $false -And (Test-Path -LiteralPath $EarlierDir -PathType Container) -eq $true) {
            # Only the earlier folder exists; return it
            return $EarlierDir
        }
        # Folder exists, or neither does; return it, so validation reports a missing one
        return $BuildDir
    }
    # METHODS: ResolveLabDir static method
    static [String] ResolveLabDir([Boolean]$Bound,[String]$Requested,[String]$DefaultDir,[String]$LegacyDir) {
        # Determine if the folder was given, or the requested folder exists; use it
        If ($Bound -eq $true -Or (Test-Path -LiteralPath $Requested -PathType Container) -eq $true) {
            # Folder was given or exists; return it
            return $Requested
        }
        # Determine if the requested folder is the default and only the earlier folder exists; use the earlier folder
        If ($Requested -eq $DefaultDir -And (Test-Path -LiteralPath $LegacyDir -PathType Container) -eq $true) {
            # Only the earlier folder exists; return it
            return $LegacyDir
        }
        # Neither exists; return the requested folder, so validation reports it
        return $Requested
    }
}

# OzoISO class
Class OzoISO {
    # PROPERTIES: Booleans
    [Boolean] $Mounted = $false
    [Boolean] $MountPointAdded = $false
    [Boolean] $Proceed = $true
    [Boolean] $Skipped = $false
    [Boolean] $StagingCreated = $false
    [Boolean] $Succeeded = $false
    [Boolean] $Validates = $true
    # PROPERTIES: Int16s
    [Int16] $sourceIndex = $null
    # PROPERTIES: Strings
    [String]  $customISOLabel      = $null
    [String]  $mountVolExePath     = $null
    [String]  $roboCopyExePath     = $null
    # PROPERTIES: Lists
    [System.Collections.Generic.List[String]] $Messages = @()
    # METHODS: Constructor method
    OzoISO($CustomISOLabel,$CustomISOBuildDir,$CustomISOMovePath,$CustomISOMountDir,$CustomISOOutputPath,$CustomWIMDir,$SourceIndex,$SourceISOPath,$OperatorSid) {
        # Set properties; mountvol.exe is called by its full path, because the script runs elevated
        $this.customISOLabel = $CustomISOLabel
        $this.mountVolExePath = (Join-Path -Path $Env:SystemRoot -ChildPath "System32\mountvol.exe")
        $this.roboCopyExePath = (Join-Path -Path $Env:SystemRoot -ChildPath "System32\Robocopy.exe")
        # Set the mount point: a folder named after the source ISO inside Mount, which keeps Mount's admin-only permissions and never shows up in Explorer as a drive
        [String] $MountPointPath = (Join-Path -Path $CustomISOMountDir -ChildPath ([System.IO.Path]::GetFileNameWithoutExtension($SourceISOPath)))
        # Set the oscdimg.exe path
        [String] $OscdImgExePath = (Join-Path -Path ${Env:ProgramFiles(x86)} -ChildPath "Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe")
        # Iterate over the places a custom ISO from an earlier run can be: the Downloads folder and the lab's ISO folder
        ForEach ($ExistingPath in @($CustomISOMovePath,$CustomISOOutputPath)) {
            # Determine if the custom ISO already exists there
            If ((Test-Path -LiteralPath $ExistingPath) -eq $true) {
                # Custom ISO exists; determine if it is in the Downloads folder and that folder holds a link, or it fails to unblock, since unblocking it again is harmless; the elevated unblock must never follow a link the operator planted
                If ($ExistingPath -eq $CustomISOMovePath -And ($this.TestDownloadsFolder($ExistingPath) -eq $false -Or $this.UnblockISO($ExistingPath,"which already exists from an earlier run","run {0}, or move or delete it and run this script again") -eq $false)) {
                    # Custom ISO can't be unblocked safely, or failed to unblock; return without recording it as skipped, so the run exits with 1
                    return
                }
                # Custom ISO exists and any copy in Downloads is unblocked; record it as skipped and return, so a rerun isn't a failure
                $this.Messages.Add(("Skipped, because " + $ExistingPath + " already exists; to build it again, move or delete it from your Downloads folder and from the lab's ISO folder"))
                $this.Skipped = $true
                return
            }
        }
        # Set the staging folder: a fresh folder for administrators only, inside Mount, so it is on the lab's volume and moving the WIM and the ISO out of it is a rename; the operator can change Builds, so this script builds a copy and never writes, moves or deletes anything in Builds (D9)
        [String] $StagingDir = (Join-Path -Path $CustomISOMountDir -ChildPath ($CustomISOLabel + ".staging"))
        # Determine if the Downloads folder or a folder above it is a link; refuse before building, since the ISO could never be saved there safely (PaulBlart F1)
        If ($this.TestDownloadsFolder($CustomISOMovePath) -eq $false) {
            # Link found; TestDownloadsFolder recorded it
            return
        }
        # Determine if ISO validates
        If ($this.ValidateISO($CustomISOBuildDir,$CustomISOMountDir,$OscdImgExePath,$SourceISOPath) -eq $true) {
            # ISO validates; try to build it, and release the source ISO and remove the staging folder in Finally, so a failure at any step never leaves a mount point, a mounted image or a staging copy
            Try {
                # Determine if the staging folder is ready, the operator's files copy into it, the mount point is ready and the source ISO mounts there
                If ($this.PrepareStaging($StagingDir) -eq $true -And $this.CopyBuildFiles($CustomISOBuildDir,$StagingDir) -eq $true -And $this.PrepareMountPoint($MountPointPath,$SourceISOPath) -eq $true -And $this.MountISO($SourceISOPath,$MountPointPath) -eq $true) {
                    # Source ISO mounted; copy its contents over the operator's files in the staging folder, so the ISO's files win on a name clash, then remove the mount point and dismount the ISO
                    [Boolean] $Copied = $this.CopyISO($MountPointPath,$StagingDir)
                    [Boolean] $Dismounted = $this.ReleaseISO($SourceISOPath,$MountPointPath)
                    # Determine if the contents were copied and the ISO released
                    If ($Copied -eq $true -And $Dismounted -eq $true) {
                        # Contents copied and ISO dismounted; determine if the install WIM moves to the WIM folder
                        If ($this.MoveWIM((Join-Path -Path $StagingDir -ChildPath "sources\install.wim"),$CustomWIMDir) -eq $true) {
                            # Install WIM moved; determine if the chosen index exports back to the staging folder
                            If ($this.ExportImage((Join-Path -Path $CustomWIMDir -ChildPath "install.wim"),$SourceIndex,(Join-Path -Path $StagingDir -ChildPath "sources\install.wim")) -eq $true) {
                                # Index exported; determine if the ISO is created
                                If ($this.CreateISO($CustomISOLabel,$StagingDir,$CustomISOOutputPath,$OscdImgExePath) -eq $true) {
                                    # ISO created; determine if it moves to the Downloads folder
                                    If ($this.MoveISO($CustomISOOutputPath,$CustomISOMovePath,$OperatorSid) -eq $true) {
                                        # ISO moved; report success
                                        $this.Messages.Add("Success")
                                        $this.Succeeded = $true
                                    }
                                }
                            }
                        }
                    }
                }
                # Success
            } Finally {
                # Determine if the mount point is still in place or the source ISO is still mounted
                If ($this.MountPointAdded -eq $true -Or $this.Mounted -eq $true) {
                    # Mount point or ISO is still in place; remove the mount point and dismount the ISO
                    $null = $this.ReleaseISO($SourceISOPath,$MountPointPath)
                }
                # Determine if this run created the staging folder
                If ($this.StagingCreated -eq $true) {
                    # Staging folder is this run's; remove it
                    $this.RemoveStaging($StagingDir)
                }
            }
        }
    }
    # METHODS: ValidateISO method
    Hidden [Boolean] ValidateISO($CustomISOBuildDir,$CustomISOMountDir,$OscdImgExePath,$SourceISOPath) {
        # Control variable
        [Boolean] $Return = $true
        # Determine if oscdimg.exe is not present
        If ((Test-Path -LiteralPath $OscdImgExePath) -eq $false) {
            # oscdimg.exe not found; record it
            $this.Messages.Add(($OscdImgExePath + " not found. Please see https://onezeroone.dev/ozo-lab-part-ii-customization-prerequisites/ for more information"))
            $Return = $false
        }
        # Determine if the source ISO does not exist
        If ((Test-Path -LiteralPath $SourceISOPath) -eq $false) {
            # Source ISO does not exist; record it
            $this.Messages.Add(($SourceISOPath + " does not exist"))
            $Return = $false
        }
        # Determine if the build folder does not exist
        If ((Test-Path -LiteralPath $CustomISOBuildDir) -eq $false) {
            # Build folder does not exist; record it
            $this.Messages.Add(($CustomISOBuildDir + " does not exist"))
            $Return = $false
        } Else {
            # Build folder exists; the operator can change it, so make sure it holds only ordinary files and folders, which this script copies without following links
            [String] $Link = ""
            Try {
                # Determine if the build folder or Builds is itself a reparse point, then find the first one inside; load-bearing, because the operator can empty a build folder and turn it into a junction (Implement-Prerequisites D22)
                ForEach ($Folder in @((Split-Path -Path $CustomISOBuildDir -Parent),$CustomISOBuildDir)) {
                    If ([OzoISO]::TestReparsePoint($Folder) -eq $true) { $Link = $Folder; break }
                }
                If ([String]::IsNullOrEmpty($Link) -eq $true) { $Link = [OzoISO]::FindReparsePoint($CustomISOBuildDir) }
            } Catch {
                # Failure; record it
                $this.Messages.Add(("Unable to check " + $CustomISOBuildDir + " for junctions and symbolic links with error " + $_))
                $Return = $false
            }
            # Determine if a reparse point was found
            If ([String]::IsNullOrEmpty($Link) -eq $false) {
                # Reparse point found; record it
                $this.Messages.Add(($Link + " is a junction or symbolic link (a reparse point); the build folder must hold only ordinary files and folders. Remove the link and run this script again"))
                $Return = $false
            }
        }
        # Determine if the Mount folder does not exist; this script doesn't create it, because ozo-lab-implement-prerequisites -Customization creates it for administrators only
        If ((Test-Path -LiteralPath $CustomISOMountDir -PathType Container) -eq $false) {
            # Mount folder does not exist; record it
            $this.Messages.Add(($CustomISOMountDir + " does not exist; run ozo-lab-implement-prerequisites -Customization, which creates it"))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: PrepareMountPoint method
    Hidden [Boolean] PrepareMountPoint($MountPointPath,$ISOPath) {
        # Try to make the mount point an empty folder, and the source ISO not mounted, cleaning up after an interrupted earlier run
        Try {
            # Determine if the mount point folder exists; checked without following it, because a mount point whose image is gone leads nowhere
            If ([OzoISO]::TestEntry($MountPointPath) -eq $true) {
                # Folder exists; determine if it is a mount point (a reparse point) left by an interrupted earlier run
                If ([OzoISO]::TestReparsePoint($MountPointPath) -eq $true) {
                    # Stale mount point; record it, and determine if it fails to be removed
                    $this.Messages.Add(("Found the mount point " + $MountPointPath + " left by an interrupted earlier run; removing it"))
                    If ($this.RemoveMountPoint($MountPointPath) -eq $false) {
                        # Mount point was not removed; RemoveMountPoint recorded it, so return false
                        return $false
                    }
                }
                # Determine if the folder isn't empty; mountvol needs an empty folder, and this script never deletes what it didn't create
                If (@(Get-ChildItem -LiteralPath $MountPointPath -Force -ErrorAction Stop).Count -gt 0) {
                    # Folder isn't empty; record it and return false
                    $this.Messages.Add(($MountPointPath + " isn't empty, so the evaluation ISO can't be mounted there; remove it and run this script again"))
                    return $false
                }
            } Else {
                # Folder doesn't exist; create it inside Mount, whose permissions it inherits
                $null = New-Item -ItemType Directory -Path $MountPointPath -ErrorAction Stop
            }
            # Determine if the source ISO is already mounted, by an interrupted earlier run or by someone opening it; mounting it again would fail
            If ((Get-DiskImage -ImagePath $ISOPath -ErrorAction Stop).Attached -eq $true) {
                # Source ISO is mounted; record it, and determine if it fails to dismount
                $this.Messages.Add(($ISOPath + " was already mounted; dismounting it"))
                $this.Mounted = $true
                If ($this.DismountISO($ISOPath) -eq $false) {
                    # ISO was not dismounted; DismountISO recorded it, so return false
                    return $false
                }
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to prepare the mount point " + $MountPointPath + " with error " + $_))
            return $false
        }
        # Mount point is an empty folder and the ISO isn't mounted; return true
        return $true
    }
    # METHODS: MountISO method
    Hidden [Boolean] MountISO($ISOPath,$MountPointPath) {
        # Control variable
        [Boolean] $Return = $true
        # Try to mount the ISO without a drive letter, then attach its volume at the mount point folder
        Try {
            Mount-DiskImage -ImagePath $ISOPath -NoDriveLetter -ErrorAction Stop
            # Success; record the mount, so it is undone even if a later step fails, and get the volume's name
            $this.Mounted = $true
            [String] $VolumeName = (Get-DiskImage -ImagePath $ISOPath -ErrorAction Stop | Get-Volume -ErrorAction Stop).Path
            # Determine if the volume name isn't a volume GUID path; it is passed to mountvol unquoted
            If ($VolumeName -notmatch '^\\\\\?\\Volume\{[0-9A-Fa-f-]+\}\\$') {
                # Volume name is unexpected; throw
                throw ("the volume name '" + $VolumeName + "' isn't a volume GUID path")
            }
            # Attach the volume at the mount point; quote the folder, which may contain spaces, and leave off its trailing backslash, which would escape the closing quote
            [Int32] $ExitCode = $this.InvokeMountVol(("""" + $MountPointPath.TrimEnd("\") + """ " + $VolumeName))
            # Determine if mountvol failed
            If ($ExitCode -ne 0) {
                # mountvol failed; throw
                throw ("mountvol exited with " + $ExitCode + " while attaching the volume at " + $MountPointPath)
            }
            # Success; record the mount point, so it is removed even if a later step fails
            $this.MountPointAdded = $true
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to mount " + $ISOPath + " at " + $MountPointPath + " with error " + $_))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: ReleaseISO method
    Hidden [Boolean] ReleaseISO($ISOPath,$MountPointPath) {
        # Control variable
        [Boolean] $Return = $true
        # Determine if the mount point is in place
        If ($this.MountPointAdded -eq $true) {
            # Mount point is in place; determine if it is removed
            If ($this.RemoveMountPoint($MountPointPath) -eq $true) {
                # Mount point removed; record it
                $this.MountPointAdded = $false
            } Else {
                # Mount point not removed; RemoveMountPoint recorded it
                $Return = $false
            }
        }
        # Try to delete the mount point's folder once the mount point is removed
        Try {
            # Determine if the mount point is removed and its folder is an ordinary folder that is still there
            If ($this.MountPointAdded -eq $false -And [OzoISO]::TestEntry($MountPointPath) -eq $true -And [OzoISO]::TestReparsePoint($MountPointPath) -eq $false) {
                # Folder is ordinary; delete it with .NET's non-recursive delete, which fails rather than delete anything inside it
                [System.IO.Directory]::Delete($MountPointPath)
            }
        } Catch {
            # Failure; record it, but don't fail the ISO, because an empty folder left in Mount is reused next time
            $this.Messages.Add(("Couldn't remove the folder " + $MountPointPath + " with error " + $_.Exception.Message))
        }
        # Determine if the ISO is mounted and fails to dismount
        If ($this.Mounted -eq $true -And $this.DismountISO($ISOPath) -eq $false) {
            # ISO not dismounted; DismountISO recorded it
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: RemoveMountPoint method
    Hidden [Boolean] RemoveMountPoint($MountPointPath) {
        # Control variable
        [Boolean] $Return = $true
        # Try to remove the mount point; this removes only the link to the volume, never the folder's contents
        Try {
            [Int32] $ExitCode = $this.InvokeMountVol(("""" + $MountPointPath.TrimEnd("\") + """ /D"))
            # Determine if mountvol failed
            If ($ExitCode -ne 0) {
                # mountvol failed; record it with the command to run
                $this.Messages.Add(("Failed to remove the mount point " + $MountPointPath + " (mountvol exited with " + $ExitCode + "); run mountvol """ + $MountPointPath.TrimEnd("\") + """ /D in an Administrator session"))
                $Return = $false
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to remove the mount point " + $MountPointPath + " with error " + $_))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: InvokeMountVol method
    Hidden [Int32] InvokeMountVol([String]$Arguments) {
        # Run mountvol, wait for it and return its exit code; Start-Process -Wait doesn't fail on a nonzero exit code
        $Process = Start-Process -Wait -NoNewWindow -PassThru -FilePath $this.mountVolExePath -ArgumentList $Arguments -ErrorAction Stop
        return $Process.ExitCode
    }
    # METHODS: TestEntry static method
    static [Boolean] TestEntry([String]$Path) {
        # Return whether the folder entry exists, reading its own attributes without following it; Test-Path follows a mount point and can miss one whose image is gone
        Try {
            $null = [System.IO.File]::GetAttributes($Path)
            return $true
        } Catch [System.IO.FileNotFoundException],[System.IO.DirectoryNotFoundException] {
            # Entry doesn't exist; return false
            return $false
        }
    }
    # METHODS: TestReparsePoint static method
    static [Boolean] TestReparsePoint([String]$Path) {
        # Return whether the item itself is a reparse point (a mount point, junction or symbolic link), without following it; load-bearing, because the operator can turn a build folder into a junction (Implement-Prerequisites D22)
        return (([System.IO.File]::GetAttributes($Path) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
    }
    # METHODS: FindReparsePoint static method
    static [String] FindReparsePoint([String]$Path) {
        # Return the first junction or symbolic link inside the folder, or an empty string, stopping at the first match because Windows PowerShell 5.1 follows junctions with -Recurse; load-bearing, because the operator can turn any folder under Builds into a junction (Implement-Prerequisites D22)
        $Link = Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction Stop | Where-Object { ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0 } | Select-Object -First 1
        # Determine if one was found
        If ($null -eq $Link) {
            # None found; return an empty string
            return ""
        }
        # Return its path
        return [String]$Link.FullName
    }
    # METHODS: NewAdminOnlySecurity static method
    static [System.Security.AccessControl.DirectorySecurity] NewAdminOnlySecurity() {
        # Build a protected ACL owned by Administrators that gives Administrators and SYSTEM full control
        $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
        $Administrators = New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList "S-1-5-32-544"
        $Security.SetOwner($Administrators)
        $Security.SetAccessRuleProtection($true,$false)
        # Iterate over Administrators and SYSTEM; give each full control
        ForEach ($Sid in @("S-1-5-32-544","S-1-5-18")) {
            $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid),"FullControl","ContainerInherit,ObjectInherit","None","Allow"))
        }
        # Return
        return $Security
    }
    # METHODS: TestAdminOnlyAcl static method
    static [Boolean] TestAdminOnlyAcl([Object]$Acl) {
        # Return true when inheritance is blocked and only Administrators and SYSTEM have entries
        If ([Boolean]$Acl.AreAccessRulesProtected -eq $false) { return $false }
        ForEach ($Rule in @($Acl.GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]))) {
            If (@("S-1-5-32-544","S-1-5-18") -notcontains $Rule.IdentityReference.Value) { return $false }
        }
        return $true
    }
    # METHODS: NewDirectoryWithSecurity static method
    static [Void] NewDirectoryWithSecurity([String]$Path,[System.Security.AccessControl.DirectorySecurity]$Security) {
        # Determine if the path already exists; the .NET methods return an existing folder without applying the ACL, so the folder must be new
        If ([System.IO.Directory]::Exists($Path) -eq $true -Or [System.IO.File]::Exists($Path) -eq $true) {
            throw ("'" + $Path + "' already exists")
        }
        # Determine if .NET Framework's CreateDirectory accepts an ACL (Windows PowerShell 5.1); .NET 6 and later moved that to FileSystemAclExtensions (PowerShell 7)
        If ($null -ne [System.IO.Directory].GetMethod("CreateDirectory",[Type[]]@([String],[System.Security.AccessControl.DirectorySecurity]))) {
            $null = [System.IO.Directory]::CreateDirectory($Path,$Security)
        } Else {
            # .NET 6 or later; look the type up by name, because .NET Framework doesn't have it and a class resolves type literals when the script is parsed
            $Extensions = "System.IO.FileSystemAclExtensions" -as [Type]
            $null = $Extensions::Create((New-Object -TypeName System.IO.DirectoryInfo -ArgumentList $Path),$Security)
        }
    }
    # METHODS: PrepareStaging method
    Hidden [Boolean] PrepareStaging($StagingDir) {
        # Try to create a fresh staging folder for administrators only, removing one left by an interrupted earlier run
        Try {
            # Determine if a staging folder is left over; checked without following it
            If ([OzoISO]::TestEntry($StagingDir) -eq $true) {
                # Determine if it is, or holds, a junction or symbolic link; this script never creates one, so leave it alone rather than delete through it elevated (keep this check; Implement-Prerequisites D22)
                If ([OzoISO]::TestReparsePoint($StagingDir) -eq $true -Or [String]::IsNullOrEmpty([OzoISO]::FindReparsePoint($StagingDir)) -eq $false) {
                    $this.Messages.Add(($StagingDir + " is, or holds, a junction or symbolic link, which this script never creates; remove it and run this script again"))
                    return $false
                }
                # Leftover is ordinary; remove it
                $this.Messages.Add(("Removing the staging folder " + $StagingDir + " left by an interrupted earlier run"))
                Remove-Item -LiteralPath $StagingDir -Recurse -Force -ErrorAction Stop
            }
            # Create the staging folder with its admin-only ACL in one step, so it is never open to other accounts
            [OzoISO]::NewDirectoryWithSecurity($StagingDir,[OzoISO]::NewAdminOnlySecurity())
            $this.StagingCreated = $true
            # Determine if the folder isn't admin-only; then another account changed it first
            If ([OzoISO]::TestAdminOnlyAcl((Get-Acl -LiteralPath $StagingDir -ErrorAction Stop)) -eq $false) {
                throw "it isn't restricted to administrators"
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to create the staging folder " + $StagingDir + " with error " + $_))
            return $false
        }
        # Staging folder is ready; return true
        return $true
    }
    # METHODS: CopyBuildFiles method
    Hidden [Boolean] CopyBuildFiles($BuildDir,$StagingDir) {
        # Try to copy the operator's answer file and build scripts into the staging folder with robocopy, which skips junctions (/XJ) and copies a symbolic link as a link instead of following it (/SL); the files take the staging folder's admin-only permissions; keep /XJ and /SL, because the operator can plant links in Builds (Implement-Prerequisites D22)
        Try {
            $Process = Start-Process -Wait -NoNewWindow -PassThru -FilePath $this.roboCopyExePath -ArgumentList ("""" + $BuildDir.TrimEnd("\") + """ """ + $StagingDir.TrimEnd("\") + """ /E /XJ /SL /R:0 /W:0 /NP /NJH /NJS /NFL /NDL") -ErrorAction Stop
            # Determine if robocopy failed; exit codes 0 to 7 are success, 8 and above mean some files weren't copied
            If ($Process.ExitCode -ge 8) {
                $this.Messages.Add(("robocopy exited with " + $Process.ExitCode + " while copying " + $BuildDir + " to " + $StagingDir))
                return $false
            }
            # Determine if the copy holds a junction or symbolic link, which the operator or another account could have put in Builds after it was checked; load-bearing, because /SL copies a symbolic link as a link (Implement-Prerequisites D22)
            [String] $Link = [OzoISO]::FindReparsePoint($StagingDir)
            If ([String]::IsNullOrEmpty($Link) -eq $false) {
                $this.Messages.Add(($Link + " is a junction or symbolic link (a reparse point) copied from " + $BuildDir + "; remove the link and run this script again"))
                return $false
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to copy " + $BuildDir + " to " + $StagingDir + " with error " + $_))
            return $false
        }
        # Files copied; return true
        return $true
    }
    # METHODS: RemoveStaging method
    Hidden [Void] RemoveStaging($StagingDir) {
        # Try to remove the staging folder; it is admin-only and was checked for junctions and symbolic links, and the source ISO is dismounted first
        Try {
            # Determine if it is still there and ordinary
            If ([OzoISO]::TestEntry($StagingDir) -eq $true -And [OzoISO]::TestReparsePoint($StagingDir) -eq $false) {
                Remove-Item -LiteralPath $StagingDir -Recurse -Force -ErrorAction Stop
            }
            $this.StagingCreated = $false
        } Catch {
            # Failure; record it, but don't fail the ISO, because the next run removes it
            $this.Messages.Add(("Couldn't remove the staging folder " + $StagingDir + " with error " + $_.Exception.Message + "; the next run removes it, or remove it yourself"))
        }
    }
    # METHODS: CopyISO method
    Hidden [Boolean] CopyISO($MountPointPath,$TargetPath) {
        # Control variable
        [Boolean] $Return = $true
        # Try to copy the source ISO's contents to the build folder; list them with -LiteralPath, because the lab folder may contain [ or ]
        Try {
            [String[]] $Items = @(Get-ChildItem -LiteralPath $MountPointPath -Force -ErrorAction Stop | ForEach-Object { $_.FullName })
            # Determine if the mounted volume is empty
            If ($Items.Count -eq 0) {
                # Volume is empty; throw
                throw ($MountPointPath + " is empty")
            }
            Copy-Item -Force -Recurse -LiteralPath $Items -Destination $TargetPath -ErrorAction Stop
            # Success
        } Catch {
            # Failure; record it
            $this.Messages.Add("Failed to copy source ISO")
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: MoveWIM method
    Hidden [Boolean] MoveWIM($SourcePath,$TargetPath) {
        # Control variable
        [Boolean] $Return = $true
        # Try to move the WIM
        Try {
            Move-Item -Force -LiteralPath $SourcePath -Destination $TargetPath -ErrorAction Stop
            # Success
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to move " + $SourcePath + " to " + $TargetPath))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: DismountISO method
    Hidden [Boolean] DismountISO($ISOPath) {
        # Control variable
        [Boolean] $Return = $true
        # Try to dismount the ISO
        Try {
            Dismount-DiskImage -ImagePath $ISOPath -ErrorAction Stop
            # Success; record that the ISO is no longer mounted
            $this.Mounted = $false
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to dismount " + $ISOPath + " with error " + $_ + "; close any window or program using its files, then run this script again, which dismounts it first"))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: ExportImage method
    Hidden [Boolean] ExportImage($ImagePath,$ImageIndex,$ExportedWIMPath) {
        # Control variable
        [Boolean] $Return = $true
        # Determine if the target WIM exists; this run moved the install WIM away, so a file there isn't this run's
        If ((Test-Path -LiteralPath $ExportedWIMPath) -eq $true) {
            # Target exists; Export-WindowsImage would append to it, so record it and return false without deleting it
            $this.Messages.Add(("Not exporting Index " + $ImageIndex.ToString() + ", because " + $ExportedWIMPath + " already exists and Export-WindowsImage would append to it; remove it and run this script again"))
            return $false
        }
        # Try to export the index
        Try {
            Export-WindowsImage -SourceImagePath $ImagePath -SourceIndex $ImageIndex -DestinationImagePath $ExportedWIMPath -ErrorAction Stop
            # Success
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to export Index " + $ImageIndex.ToString() + " from " + $ImagePath + " with error " + $_))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: CreateISO method
    Hidden [Boolean] CreateISO($CustomISOLabel,$CustomISOBuildDir,$CustomISOOutputPath,$OscdImgExePath) {
        # Control variable
        [Boolean] $Return = $true
        # Set the oscdimg arguments: the label, the UEFI boot file, the build folder and the output path
        [String] $labl = $CustomISOLabel
        [String] $esbp = (Join-Path -Path $CustomISOBuildDir -ChildPath "efi\microsoft\boot\efisys.bin")
        [String] $cibd = $CustomISOBuildDir
        [String] $ciop = $CustomISOOutputPath
        # Try to create the ISO; quote the paths, which may contain spaces
        Try {
            $Process = Start-Process -Wait -NoNewWindow -PassThru -FilePath $OscdimgExePath -ArgumentList ("-u2 -udfver102 -t -l" + $labl + " -b""" + $esbp + """ """ + $cibd + """ """ + $ciop + """") -ErrorAction Stop
            # Determine if oscdimg failed
            If ($Process.ExitCode -ne 0) {
                # oscdimg failed; record the exit code
                $this.Messages.Add(("oscdimg failed with exit code " + $Process.ExitCode + " while creating " + $ciop))
                $Return = $false
            }
            # Success
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to create the custom ISO with error " + $_))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: MoveISO method
    Hidden [Boolean] MoveISO($CustomISOOutputPath,$CustomISOMovePath,$OperatorSid) {
        # Unblock the ISO and give it its final permissions while it is still in the lab's ISO folder, which only administrators can change, then move it; nothing is ever set by path after the move, because the operator can change Downloads and could put a link there (PaulBlart F1); each method records its own failure
        If ($this.UnblockISO($CustomISOOutputPath,"before moving it to your Downloads folder","delete it and run this script again") -eq $false -Or $this.SecureISO($CustomISOOutputPath,$OperatorSid) -eq $false -Or $this.TestDownloadsFolder($CustomISOMovePath) -eq $false) {
            return $false
        }
        # Try to move the ISO to the Downloads folder; the move fails rather than replace a file that appeared there, and a move on one volume keeps the permissions just set
        Try {
            Move-Item -LiteralPath $CustomISOOutputPath -Destination $CustomISOMovePath -ErrorAction Stop
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to move the custom ISO from " + $CustomISOOutputPath + " to " + $CustomISOMovePath + " with error " + $_))
            return $false
        }
        # Success; return true
        return $true
    }
    # METHODS: SecureISO method
    Hidden [Boolean] SecureISO($Path,$OperatorSid) {
        # Try to give the ISO its own protected permissions: full control for the operator, Administrators and SYSTEM, and nothing inherited
        Try {
            $Security = New-Object -TypeName System.Security.AccessControl.FileSecurity
            $Security.SetAccessRuleProtection($true,$false)
            # Iterate over the operator, Administrators and SYSTEM; give each full control
            ForEach ($Sid in @(@($OperatorSid,"S-1-5-32-544","S-1-5-18") | Where-Object { [String]::IsNullOrEmpty($_) -eq $false } | Select-Object -Unique)) {
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid),"FullControl","Allow"))
            }
            Set-Acl -LiteralPath $Path -AclObject $Security -ErrorAction Stop
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to set the permissions of " + $Path + " with error " + $_ + "; delete it and run this script again"))
            return $false
        }
        # Success; return true
        return $true
    }
    # METHODS: TestDownloadsFolder method
    Hidden [Boolean] TestDownloadsFolder($MovePath) {
        # Return false, and record why, when the Downloads folder or any folder above it is a junction or symbolic link (a reparse point), read without following it; an elevated move or unblock through it could reach another folder
        $Folder = [System.IO.Directory]::GetParent($MovePath)
        Try {
            # Iterate from the Downloads folder up to the root
            While ($null -ne $Folder) {
                # Determine if this folder exists and is a reparse point
                If ([OzoISO]::TestEntry($Folder.FullName) -eq $true -And [OzoISO]::TestReparsePoint($Folder.FullName) -eq $true) {
                    $this.Messages.Add(($Folder.FullName + " is a junction or symbolic link (a reparse point), so the ISO isn't saved in " + (Split-Path -Path $MovePath -Parent) + "; make it an ordinary folder and run this script again"))
                    return $false
                }
                $Folder = $Folder.Parent
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to check the Downloads folder " + (Split-Path -Path $MovePath -Parent) + " with error " + $_))
            return $false
        }
        # No link; return true
        return $true
    }
    # METHODS: UnblockISO method
    Hidden [Boolean] UnblockISO($ISOPath,$Context,$Remedy) {
        # Control variable
        [Boolean] $Return = $true
        # Try to unblock the ISO
        Try {
            Unblock-File -LiteralPath $ISOPath -ErrorAction Stop
            # Success
        } Catch {
            # Failure; record it with the context and the remedy, whose {0} becomes the exact Unblock-File command, with any single quote in the path doubled
            [String] $Command = ("Unblock-File -LiteralPath '" + $ISOPath.Replace("'","''") + "'")
            $this.Messages.Add(("Failed to unblock " + $ISOPath + ", " + $Context + ", with error " + $_ + "; " + ($Remedy -f $Command)))
            $Return = $false
        }
        # Return
        return $Return
    }
}

# MAIN
# Determine if the script was run rather than dot-sourced; the tests dot-source it to load the classes without building anything
If ($MyInvocation.InvocationName -ne ".") {
    # Create a Main object, and exit with 1 if any ISO was not built, or 0 otherwise
    $ozoMain = [Main]::new($OZOADLabDir,$PSBoundParameters.ContainsKey("OZOADLabDir"),$PSCmdlet)
    exit $ozoMain.ExitCode
}
