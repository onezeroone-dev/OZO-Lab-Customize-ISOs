#Requires -Version 5.1
#Requires -Modules @{ModuleName="OZO";RequiredVersion="1.11.0"},@{ModuleName="OZOLogger";RequiredVersion="1.2.1"},@{ModuleName="OZOFiles";RequiredVersion="1.4.0"}
#Requires -RunAsAdministrator

<#PSScriptInfo
    .VERSION 1.2.1
    .GUID d9101d79-f7b2-4b87-9b79-d9c03f0ddcc8
    .AUTHOR Andy Lievertz <alievertz@onezeroone.dev>
    .COMPANYNAME One Zero One
    .COPYRIGHT Copyright (C) 2025-2026 Andy Lievertz. Released under the GNU General Public License, version 3 only (GPL-3.0-only).
    .TAGS Hyper-V Lab ActiveDirectory ADK AlmaLinux Debian ISO
    .LICENSEURI https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/blob/main/LICENSE
    .PROJECTURI https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs
    .ICONURI
    .EXTERNALMODULEDEPENDENCIES
    .REQUIREDSCRIPTS
    .EXTERNALSCRIPTDEPENDENCIES
    .RELEASENOTES https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/blob/main/CHANGELOG.md
#>

<#
    .SYNOPSIS
    Builds the custom installer ISOs for the One Zero One Active Directory and Linux labs.
    .DESCRIPTION
    The ozo-lab-customize-isos script builds four ISOs from the installer ISOs and the OZO Lab release in the lab folder, and saves them in your Downloads folder: OZO-AD-Lab-Windows-Client.iso and OZO-AD-Lab-Windows-Server.iso for the Active Directory lab, and OZO-Linux-Lab-AlmaLinux.iso and OZO-Linux-Lab-Debian.iso for the Linux lab. Use -AD or -Linux to build only one lab's ISOs. It is the customization operator's last step: hand the ISOs, except Linux ISOs built with your SSH key (-PublicKeyPath), to whoever installs the lab, who runs ozo-lab-implement-prerequisites -Installation and then ozo-lab-create-vms. The ISOs erase the first disk of the computer that starts from them, so use them only in the lab VMs. Don't publish them. The Windows ISOs contain Microsoft's evaluation software, so hand them only to people building the lab for the same organisation as you.

    Run ozo-lab-implement-prerequisites -Customization first; it installs the Windows ADK Deployment Tools, extracts the OZO Lab release to C:\ozo-lab and downloads the installer ISOs into its ISO folder.

    The script writes its messages through OZOLogger, and exits with 0 when every ISO it was asked to build was built, saved from an earlier run or skipped because it already existed, and 1 otherwise. The NOTES section describes how each ISO is built, where it is saved and what the script does when something goes wrong.
    .PARAMETER LabPath
    Specifies the lab folder that ozo-lab-implement-prerequisites -Customization creates. The aliases are OZOLabDir and OZOADLabDir. If you don't give it, the script uses $Env:SystemDrive\ozo-lab, or $Env:SystemDrive\ozo-ad-lab from earlier versions if only that folder exists. A folder you give is used exactly, without that fallback; a relative path starts from PowerShell's current location. It must be on this computer, not on the network.
    .PARAMETER AD
    Builds the two Windows ISOs for the Active Directory lab. With neither -AD nor -Linux, or with both, the script builds all four ISOs.
    .PARAMETER Linux
    Builds the AlmaLinux and Debian ISOs for the Linux lab. With neither -AD nor -Linux, or with both, the script builds all four ISOs.
    .PARAMETER PublicKeyPath
    Specifies the full path of an SSH public key file, on this computer, to add to the Linux ISOs, or several paths separated by commas, such as your own key file and a colleague's. The VMs installed from them then accept those keys for root, so whoever holds any of the private keys controls every one of them; don't hand those ISOs out. A file can hold up to 10 keys in OpenSSH format, one per line, of type Ed25519, ECDSA or RSA (at least 2048 bits; 3072 or more is better), and all the files together can hold up to 10 different keys; with several files, each different key is added once, and a single file is used as it is, repeats included. Their comments aren't kept: every key gets the same comment, ozo-lab-operator. If any file can't be used, or the files together hold more than 10 different keys, no ISO is built, the script says why, and the exit code is 1. powershell.exe -File and pwsh -File pass a,b as one path, so start the script with -Command to give several. If a Linux ISO already exists, it isn't built, and the script names the file to delete. To add, change or revoke a key, delete the ISOs, run this script again and install the VMs again. With -AD only, this parameter is ignored, and the script says so.
    .PARAMETER WhatIf
    Shows which ISOs the script would build, without building anything. It doesn't check whether they already exist.
    .PARAMETER Confirm
    Prompts you for confirmation once for each ISO, before building it or checking whether it already exists. An ISO you decline isn't built, which isn't a failure.
    .EXAMPLE
    ozo-lab-customize-isos
    Builds all four custom ISOs from the lab folder C:\ozo-lab, and saves them in your Downloads folder.
    .EXAMPLE
    ozo-lab-customize-isos -LabPath "D:\ozo-lab"
    Builds all four custom ISOs from the lab folder D:\ozo-lab.
    .EXAMPLE
    ozo-lab-customize-isos -AD
    Builds only the two Windows ISOs.
    .EXAMPLE
    ozo-lab-customize-isos -Linux -PublicKeyPath "C:\Users\you\.ssh\id_ed25519.pub"
    Builds only the two Linux ISOs, and adds your SSH public key to them.
    .EXAMPLE
    ozo-lab-customize-isos -Linux -PublicKeyPath "C:\Users\you\.ssh\id_ed25519.pub","C:\Users\you\.ssh\colleague.pub"
    Builds only the two Linux ISOs, and adds the keys from both files to them.
    .EXAMPLE
    ozo-lab-customize-isos -WhatIf
    Shows which ISOs the script would build, without building anything.
    .INPUTS
    None. You can't pipe objects to this script.
    .OUTPUTS
    None. The script writes its results through OZOLogger, and its exit code is 0 or 1.
    .LINK
    https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/blob/main/README.md
    .LINK
    https://onezeroone.dev/ozo-lab-part-ii-customize-the-installer-isos/
    .NOTES
    Run this script in an Administrator PowerShell session (Windows PowerShell 5.1 or PowerShell 7). It requires exactly version 1.11.0 of the OZO module, version 1.2.1 of the OZOLogger module and version 1.4.0 of the OZOFiles module, and refuses to start with any other version, even a newer one; the exact versions can be installed beside others. For the Windows ISOs, it also requires the Windows ADK Deployment Tools. The Windows ISOs it builds contain Microsoft evaluation software, so Microsoft's licence terms for that software apply to them; don't publish them.

    For each Windows ISO, the script copies the build folder (Builds\Windows Client or Builds\Windows Server, where the operator edits the answer file and build scripts) into a new staging folder in the lab's Mount folder that only administrators can change. It copies without following junctions or symbolic links, refuses a build folder that is, or holds, one (the operator can turn a build folder into a junction), and never writes, moves or deletes anything in the build folder. It then mounts the evaluation ISO without a drive letter at a folder in the lab's Mount folder (for example C:\ozo-lab\Mount\microsoft-windows-client-evaluation), so it never appears in File Explorer as a drive, and copies its contents into the staging folder, where the ISO's files replace any of the operator's files with the same name. It keeps only the Windows edition the lab uses (index 1 of the client evaluation ISO, index 2 of the server evaluation ISO) and creates the ISO with oscdimg. The staging folder is removed at the end, even after a failure, so the build needs no more disk space than earlier versions, which copied the evaluation ISO into the build folder.

    For each Linux ISO, the script copies the build folder (Builds\AlmaLinux or Builds\Debian, where the operator edits the kickstart or preseed file) into a staging folder in the same way, then copies the installer ISO there and checks that it is exactly the version this script was written for (AlmaLinux 10.3 or Debian 13.8.0); it can't customize any other. It adds the kickstart or preseed file to the copy, replaces the boot menu with one that starts installing after 60 seconds, and checks that nothing else changed. It needs neither the ADK nor any other tool. Files in the build folder that the ISO doesn't use are ignored, with a warning. The ISOs are for UEFI VMs, such as Hyper-V's Generation 2 VMs.

    The ISOs are saved in the Downloads folder of the account signed in to the desktop, which may not be the elevated account running the script. Each ISO is given its own permissions (full control for that account, Administrators and SYSTEM, and read only for Hyper-V's virtual machines, so a VM can start from an ISO rebuilt after it was attached) while it is still in the lab's ISO folder, and only then moved; the script refuses to save an ISO in a Downloads folder that is, or sits below, a junction or symbolic link. If the desktop account isn't the one running the script and its Downloads folder is itself a junction or symbolic link, or can't be checked for one, the script builds nothing, names the folder and exits with 1. If File Explorer runs as more than one account in this session, the script can't tell whose Downloads folder to use, so it builds nothing, names the accounts and exits with 1. If accounts other than administrators and the operator can change the lab folder, as they can a C:\ozo-ad-lab from earlier versions, the script warns, but still builds. It also warns, and still builds, if they can change the Mount folder, because one of them could replace it with a link during a build and redirect the script's elevated writes; ozo-lab-implement-prerequisites -Customization creates a lab folder without this risk.

    The mount point is always removed and the evaluation ISO always dismounted, even after a failure. A mount point or mounted evaluation ISO left by an interrupted earlier run is removed or dismounted first. The Mount folder must exist; ozo-lab-implement-prerequisites -Customization creates it. An ISO that already exists in your Downloads folder is unblocked, reported as skipped and not built again; if it can't be unblocked, the failure is reported instead. If Windows has marked it as downloaded from the internet or another computer, the script warns that this run didn't build or check it. It is skipped by its name alone; the script doesn't check what is in it. If a folder there, or a link to one, has the ISO's name, the ISO is not built or saved. An ISO is not built if its installer ISO, build folder or the Mount folder is missing, and a Windows ISO is not built if oscdimg.exe isn't installed. When an ISO can't be built, the script goes on to the next one, and an unfinished ISO is removed.

    A finished ISO that can't be saved in your Downloads folder is kept in the lab's ISO folder, and the script says where it is and why. The next run tries again to save it, without building it again, so it doesn't have any changes made since to the build folder. That run refuses if accounts other than administrators can change the lab folder or its ISO folder, or if your Downloads folder already has an ISO with that name.

    The script writes its messages through OZOLogger. It exits with 0 when every ISO it was asked to build was built, was saved from an earlier run, or was skipped because it already existed, and 1 otherwise, including when an unexpected error stops it. With -WhatIf, nothing is built. An ISO that isn't built because you used -WhatIf, or declined it at the -Confirm prompt, isn't a failure: the script says so, and it doesn't make the exit code 1.

    Copyright (C) 2025-2026 Andy Lievertz. SPDX-License-Identifier: GPL-3.0-only. This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, version 3 only. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See https://www.gnu.org/licenses/gpl-3.0.html for details.
#>

# Parameters
[CmdletBinding(SupportsShouldProcess = $true)] Param(
    [Parameter(Mandatory=$false,HelpMessage="Specifies the lab folder that ozo-lab-implement-prerequisites -Customization creates.")][Alias("OZOLabDir","OZOADLabDir")][String]$LabPath = (Join-Path -Path $Env:SystemDrive -ChildPath "ozo-lab"),
    [Parameter(Mandatory=$false,HelpMessage="Builds the two Windows ISOs for the Active Directory lab.")][Switch]$AD,
    [Parameter(Mandatory=$false,HelpMessage="Builds the AlmaLinux and Debian ISOs for the Linux lab.")][Switch]$Linux,
    [Parameter(Mandatory=$false,HelpMessage="Specifies the full path of an SSH public key file to add to the Linux ISOs, or several paths separated by commas.")][String[]]$PublicKeyPath
)

# CLASSES
# Main class
Class Main {
    # PROPERTIES: Strings
    [String] $downloadsDirectory = $null
    [String] $labDirectory       = $null
    # PROPERTIES: PSCustomObjects
    [PSCustomObject] $ozoLogger = $null
    # PROPERTIES: PSCustomObject Lists
    [System.Collections.Generic.List[PSCustomObject]] $ozoISOs = @()
    # PROPERTIES: Int32s
    [Int32] $ExitCode = 0
    # METHODS: Constructor method
    Main($LabPath,$DirBound,$AD,$Linux,$PublicKeyPath,$KeyBound,$Cmdlet) {
        # Create a logger object
        $this.ozoLogger = (New-OZOLogger)
        # Log a process start message
        $this.ozoLogger.Write("Process starting.","Information")
        # Set which labs to build ISOs for: both, unless only one was asked for
        [Boolean] $BuildAD = ($AD -eq $true -Or $Linux -eq $false)
        [Boolean] $BuildLinux = ($Linux -eq $true -Or $AD -eq $false)
        # Determine if a public key file was given but no Linux ISO is to be built; say that it is ignored, without its path, which could be a pasted key
        If ($BuildLinux -eq $false -And $KeyBound -eq $true) {
            # Only Windows ISOs are to be built; warn that the key is ignored
            $this.ozoLogger.Write("Ignoring -PublicKeyPath, because only the Windows ISOs are to be built, and they don't take an SSH key.","Warning")
        }
        # Determine if public key files were given and Linux ISOs are to be built; read each once, before any ISO is started, so none can be changed after it was checked
        [OzoPublicKey] $PublicKey = $null
        If ($BuildLinux -eq $true -And $KeyBound -eq $true) {
            # Public key files were given; set their paths, as an array even for one
            [String[]] $KeyPaths = @($PublicKeyPath)
            # Determine if no path at all was given, as from an empty list; count it as one empty path, which is refused as an empty path always was
            If ($KeyPaths.Count -eq 0) { $KeyPaths = @("") }
            # Create lists for the resolved paths and each file's keys
            [System.Collections.Generic.List[String]] $FullPaths = @()
            [System.Collections.Generic.List[Object]] $Keys = @()
            # Set the name that a refusal gives; it changes as each file is resolved
            [String] $KeyName = ""
            # Try to resolve, read and check each key file, then merge their keys
            Try {
                # Iterate over the paths; resolve, read and check each in turn, so the first that fails is the one named
                For ([Int32] $Index = 0; $Index -lt $KeyPaths.Count; $Index++) {
                    # Name the file without its path until the path is resolved, because an unresolved one could be a pasted key
                    $KeyName = "The public key file given with -PublicKeyPath"
                    # Determine if several paths were given; name the file by its place among them
                    If ($KeyPaths.Count -gt 1) { $KeyName = "Public key file " + ($Index + 1) + " of " + $KeyPaths.Count + " given with -PublicKeyPath" }
                    # Resolve the path; name the file by it from here on
                    [String] $KeyPath = [Main]::ResolveKeyPath($KeyPaths[$Index],$Cmdlet)
                    $KeyName = "The public key file " + $KeyPath
                    # Read and check the file; keep its keys and path for the merge and the log
                    $Keys.Add([OzoPublicKey]::new([Main]::ReadKeyFile($KeyPath)))
                    $FullPaths.Add($KeyPath)
                }
                # Determine if several files were given; a refusal from here on is about all of them
                If ($KeyPaths.Count -gt 1) { $KeyName = "The public key files given with -PublicKeyPath" }
                # Merge the files' keys into one set for the ISOs; one file's set is used as it is
                $PublicKey = [OzoPublicKey]::Merge($Keys.ToArray())
                # Success; iterate over the files; log each one's path, fingerprints and any warnings
                For ([Int32] $Index = 0; $Index -lt $FullPaths.Count; $Index++) {
                    $this.ozoLogger.Write(("Using the public key file " + $FullPaths[$Index] + ": " + ($Keys[$Index].Fingerprints -join ", ")),"Information")
                    # Iterate over the key file's warnings; log each one
                    ForEach ($Warning in $Keys[$Index].Warnings) { $this.ozoLogger.Write(("The public key file " + $FullPaths[$Index] + ": " + $Warning),"Warning") }
                }
            } Catch {
                # Failure; show only a reason that this script wrote, because another error's text could hold the file's content
                [String] $Reason = "it couldn't be read"
                # Determine if the reason is one that this script wrote
                If ($_.Exception -is [System.IO.InvalidDataException]) { $Reason = $_.Exception.Message }
                # Log the refusal, set the exit code and build nothing
                $this.ozoLogger.Write(($KeyName + " can't be used: " + $Reason + ". No ISO was built."),"Error")
                $this.ExitCode = 1
                $this.ozoLogger.Write("Process complete.","Information")
                return
            }
        }
        # Set the operator: the account the desktop is signed in as, which may not be the elevated account running this script; the ISOs go to its Downloads folder (D9)
        [String] $CurrentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        # Get the accounts File Explorer runs as in this session; the module function counts only Windows' own explorer.exe, returns none when any owner can't be read, and never guesses; @() keeps an empty result an array
        [String[]] $DesktopSids = @(Get-OZODesktopUserSid)
        # Determine if Explorer runs as more than one account in this session; then the operator is unknown, so refuse (the human, 2026-12-07)
        If ($DesktopSids.Count -gt 1) {
            # Several accounts; log the refusal naming each, set the exit code and build nothing
            $this.ozoLogger.Write(("Refusing to build the ISOs, because File Explorer runs as more than one account in this session: " + (@($DesktopSids | ForEach-Object { (Resolve-OZOAccountName -Sid $_) + " (" + $_ + ")" }) -join " and ") + ". The script can't tell which account the ISOs are for. Close the File Explorer windows of every account but yours, or sign out and back in, and run this script again."),"Error")
            $this.ExitCode = 1
            $this.ozoLogger.Write("Process complete.","Information")
            return
        }
        [String] $OperatorSid = ""
        # Determine if one desktop account was found
        If ($DesktopSids.Count -eq 1) { $OperatorSid = $DesktopSids[0] }
        # Set the Downloads folder to the running account's, unless another is found below
        $this.downloadsDirectory = (Join-Path -Path $Env:USERPROFILE -ChildPath "Downloads")
        # Determine if the desktop is signed in as another account than the one running the script
        If ([String]::IsNullOrEmpty($OperatorSid) -eq $false -And $OperatorSid -ne $CurrentSid) {
            # Desktop account differs; get its name and find its Downloads folder
            [String] $OperatorName = (Resolve-OZOAccountName -Sid $OperatorSid)
            [String] $OperatorDownloads = ""
            [String] $Refusal = ""
            # Try to find its Downloads folder; the module function returns only an ordinary folder, and refuses one that is a link, or can't be checked for one, with an error whose target is the folder (the human, 2026-12-16: refuse a linked Downloads folder)
            Try {
                $OperatorDownloads = [String](Get-OZOUserDownloadsPath -Sid $OperatorSid -ErrorAction Stop)
                # Success
            } Catch {
                # Failure; get the error's ID, without the function name that follows it
                [String] $ErrorId = ([String]$_.FullyQualifiedErrorId -split ",")[0]
                # Determine if the folder was refused as a link
                If ($ErrorId -eq "OZODownloadsPathIsLink") {
                    # Folder is a link; keep the reason and the folder, so the message can name it
                    $Refusal = "is a junction or symbolic link (a reparse point)"
                    $OperatorDownloads = [String]$_.TargetObject
                # ElseIf determine if the folder was refused because it can't be checked for a link
                } ElseIf ($ErrorId -eq "OZODownloadsPathUnchecked") {
                    # Folder can't be checked; keep the reason and the folder, so the message can name it
                    $Refusal = "can't be checked for a junction or symbolic link"
                    $OperatorDownloads = [String]$_.TargetObject
                } Else {
                    # Another failure; treat the folder as not found, so the warning below follows
                    $OperatorDownloads = ""
                }
            }
            # Determine if the module function refused the folder; an elevated run must never write into, or look through, a link in another account's folder
            If ([String]::IsNullOrEmpty($Refusal) -eq $false) {
                # Folder was refused; log the refusal naming it, set the exit code and build nothing
                $this.ozoLogger.Write(("Refusing to build the ISOs, because " + $OperatorDownloads + ", the Downloads folder of " + $OperatorName + ", who is signed in to this desktop, " + $Refusal + ". An elevated run could follow a link in another account's folder anywhere, such as to a system folder or another computer. Make it an ordinary folder and run this script again. No ISO was built."),"Error")
                $this.ExitCode = 1
                $this.ozoLogger.Write("Process complete.","Information")
                return
            }
            # Determine if its Downloads folder was found
            If ([String]::IsNullOrEmpty($OperatorDownloads) -eq $false) {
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
        # Determine if the lab folder was given; resolve it to a full path first, because .NET and other programs don't know PowerShell's location or drives
        If ($DirBound -eq $true) {
            [String] $GivenPath = $LabPath
            [String] $Reason = ""
            # Determine if it is on the network, before anything touches it, or wasn't resolved, or leads to the network once resolved
            If ([Main]::TestNetworkPath($GivenPath) -eq $true) {
                # Path is on the network; set the reason
                $Reason = "it must be on this computer, not on the network"
            } Else {
                # Path isn't on the network; resolve it
                $LabPath = [Main]::ResolveFilePath($GivenPath,$Cmdlet)
                If ([String]::IsNullOrEmpty($LabPath) -eq $true) {
                    # Path wasn't resolved; set the reason
                    $Reason = "it isn't the path of a folder on a drive that exists"
                } ElseIf ([Main]::TestNetworkPath($LabPath) -eq $true) {
                    # Path leads to the network; set the reason
                    $Reason = "it must be on this computer, not on the network"
                }
            }
            # Determine if there is a reason not to use it
            If ([String]::IsNullOrEmpty($Reason) -eq $false) {
                # Path can't be used; log the refusal, set the exit code and build nothing
                $this.ozoLogger.Write(("The lab folder '" + $GivenPath + "', given with -LabPath, can't be used, because " + $Reason + ". No ISO was built."),"Error")
                $this.ExitCode = 1
                $this.ozoLogger.Write("Process complete.","Information")
                return
            }
        }
        # Choose the lab folder; an explicit -LabPath is used exactly
        $this.labDirectory = [Main]::ResolveLabDir($DirBound,$LabPath,(Join-Path -Path $Env:SystemDrive -ChildPath "ozo-lab"),(Join-Path -Path $Env:SystemDrive -ChildPath "ozo-ad-lab"))
        # Determine if the folder from earlier versions is used
        If ($this.labDirectory -ne $LabPath) {
            # Earlier folder is used; log it
            $this.ozoLogger.Write(("Using " + $this.labDirectory + " from an earlier version of the lab, because " + $LabPath + " doesn't exist."),"Information")
        }
        # Determine if accounts other than administrators and the operator can change the lab folder, as they can a C:\ozo-ad-lab from earlier versions; warn, but keep building, for backwards compatibility
        [String[]] $Writers = [Main]::GetOtherWriters($this.labDirectory,$OperatorSid)
        If ($Writers.Count -gt 0) {
            # Other accounts can change it; warn
            $this.ozoLogger.Write(($this.labDirectory + " can be changed by " + ($Writers -join ", ") + ", not only by administrators and the operator, so another account could change the answer files and build scripts that go into the ISOs. To build from a folder that only administrators can change, run ozo-lab-implement-prerequisites -Customization, which creates C:\ozo-lab, and copy your changes into its Builds folder."),"Warning")
        }
        # Determine if accounts other than administrators and the operator can change the Mount folder, as they can in a C:\ozo-ad-lab from earlier versions; warn, but keep building, for backwards compatibility (an accepted risk, D25)
        [String] $MountDirectory = Join-Path -Path $this.labDirectory -ChildPath "Mount"
        [String[]] $MountWriters = [Main]::GetOtherWriters($MountDirectory,$OperatorSid)
        If ($MountWriters.Count -gt 0) {
            # Other accounts can change it; warn, naming the risk and the fix
            $this.ozoLogger.Write(($MountDirectory + " can be changed by " + ($MountWriters -join ", ") + ", not only by administrators and the operator. The script builds anyway, but while an ISO is being built, another account on this computer could replace Mount with a junction or symbolic link and redirect this script's elevated writes and deletions to a folder of its choosing. To remove this risk, run ozo-lab-implement-prerequisites -Customization, which creates C:\ozo-lab with a Mount folder that only administrators can change, and copy your changes into its Builds folder."),"Warning")
        }
        # Determine if the Windows ISOs are to be built
        If ($BuildAD -eq $true) {
            # Determine if ShouldProcess confirms building the client ISO
            If ($Cmdlet.ShouldProcess("OZO-AD-Lab-Windows-Client.iso","Build custom ISO")) {
                # ShouldProcess confirms; build the client ISO from the label, build folder, Downloads path, mount folder, output path, WIM folder, source index and source ISO
                $this.ozoISOs.Add(([OzoISO]::new(
                    "OZO-AD-Lab-Windows-Client",
                    [Main]::ResolveBuildDir((Join-Path -Path $this.labDirectory -ChildPath "Builds"),"Windows Client","Client"),
                    (Join-Path -Path $this.downloadsDirectory -ChildPath "OZO-AD-Lab-Windows-Client.iso"),
                    (Join-Path -Path $this.labDirectory -ChildPath "Mount"),
                    (Join-Path -Path $this.labDirectory -ChildPath "ISO\OZO-AD-Lab-Windows-Client.iso"),
                    (Join-Path -Path $this.labDirectory -ChildPath "WIM\Windows Client"),
                    1,
                    (Join-Path -Path $this.labDirectory -ChildPath "ISO\microsoft-windows-client-evaluation.iso"),
                    $OperatorSid
                )))
            } Else {
                # ShouldProcess does not confirm; log it
                $this.ozoLogger.Write("OZO-AD-Lab-Windows-Client results: not built, because -WhatIf was used or the confirmation was declined.","Information")
            }
            # Determine if ShouldProcess confirms building the server ISO
            If ($Cmdlet.ShouldProcess("OZO-AD-Lab-Windows-Server.iso","Build custom ISO")) {
                # ShouldProcess confirms; build the server ISO from the label, build folder, Downloads path, mount folder, output path, WIM folder, source index and source ISO
                $this.ozoISOs.Add(([OzoISO]::new(
                    "OZO-AD-Lab-Windows-Server",
                    [Main]::ResolveBuildDir((Join-Path -Path $this.labDirectory -ChildPath "Builds"),"Windows Server","Server"),
                    (Join-Path -Path $this.downloadsDirectory -ChildPath "OZO-AD-Lab-Windows-Server.iso"),
                    (Join-Path -Path $this.labDirectory -ChildPath "Mount"),
                    (Join-Path -Path $this.labDirectory -ChildPath "ISO\OZO-AD-Lab-Windows-Server.iso"),
                    (Join-Path -Path $this.labDirectory -ChildPath "WIM\Windows Server"),
                    2,
                    (Join-Path -Path $this.labDirectory -ChildPath "ISO\microsoft-windows-server-evaluation.iso"),
                    $OperatorSid
                )))
            } Else {
                # ShouldProcess does not confirm; log it
                $this.ozoLogger.Write("OZO-AD-Lab-Windows-Server results: not built, because -WhatIf was used or the confirmation was declined.","Information")
            }
        }
        # Determine if the Linux ISOs are to be built
        If ($BuildLinux -eq $true) {
            # Iterate over the Linux ISOs' definitions
            ForEach ($Definition in [OzoLinuxISO]::GetDefinitions()) {
                # Determine if ShouldProcess confirms building this ISO
                If ($Cmdlet.ShouldProcess(($Definition.Label + ".iso"),"Build custom ISO")) {
                    # ShouldProcess confirms; build the ISO
                    $this.ozoISOs.Add(([OzoLinuxISO]::new($Definition,$this.labDirectory,$this.downloadsDirectory,$OperatorSid,$PublicKey)))
                } Else {
                    # ShouldProcess does not confirm; log it
                    $this.ozoLogger.Write(($Definition.Label + " results: not built, because -WhatIf was used or the confirmation was declined."),"Information")
                }
            }
        }
        # Iterate over the ISOs; log each one's warnings and results, and set the exit code
        ForEach ($ozoISO in $this.ozoISOs) {
            # Iterate over the warnings
            ForEach ($Warning in $ozoISO.Warnings) { $this.ozoLogger.Write(($ozoISO.CustomIsoLabel + ": " + $Warning),"Warning") }
            [String] $Level = "Information"
            # Determine if the ISO was neither built, saved nor skipped
            If ($ozoISO.Succeeded -eq $false -And $ozoISO.Skipped -eq $false) {
                # ISO was not built; log its results as an error and set the exit code to 1
                $Level = "Error"
                $this.ExitCode = 1
            }
            # Log the results for the current ISO
            $this.ozoLogger.Write(($ozoISO.CustomIsoLabel + " results: " + ($ozoISO.Messages -Join(";"))),$Level)
        }
        # Log a process end message
        $this.ozoLogger.Write("Process complete.","Information")
    }
    # METHODS: GetOtherWriters static method
    static [String[]] GetOtherWriters([String]$LabDir,[String]$OperatorSid) {
        # Set up the accounts found
        [System.Collections.Generic.List[String]] $Writers = @()
        # Try to find them
        Try {
            # Determine if the lab folder is missing; validation reports it
            If ((Test-Path -LiteralPath $LabDir -PathType Container) -eq $false) {
                # Lab folder is missing; return no account
                return $Writers.ToArray()
            }
            # Iterate over the accounts that can change it, other than the operator; keep each account's name once
            ForEach ($Sid in [OzoISOBase]::GetWriterSids($LabDir)) {
                # Determine if this account is the operator
                If ($Sid -eq $OperatorSid) { continue }
                [String] $Name = (Resolve-OZOAccountName -Sid $Sid)
                # Determine if the name isn't in the list yet
                If ($Writers -notcontains $Name) { $Writers.Add($Name) }
            }
        } Catch {
            # Failure; an unreadable folder is reported by the build itself, so return what was found
            $null = $_
        }
        # Return the accounts
        return $Writers.ToArray()
    }
    # METHODS: ResolveFilePath static method
    static [String] ResolveFilePath([String]$Path,[System.Management.Automation.PSCmdlet]$Cmdlet) {
        # Return the full file system path of a file or folder, which needn't exist, from a path that can be relative to PowerShell's location or on a PowerShell drive; or an empty string if it isn't one
        # Determine if the path is blank; PowerShell would resolve it to the current location
        If ([String]::IsNullOrWhiteSpace($Path) -eq $true) { return "" }
        # Try to resolve it
        Try {
            [System.Management.Automation.ProviderInfo] $Provider = $null
            [System.Management.Automation.PSDriveInfo] $Drive = $null
            [String] $FullPath = $Cmdlet.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$Provider,[ref]$Drive)
            # Determine if it is a file system path
            If ($Provider.Name -eq "FileSystem") { return $FullPath }
        } Catch {
            # Failure, as when the drive doesn't exist; it isn't a file system path
            $null = $_
        }
        # Path isn't a file system path; return an empty string
        return ""
    }
    # METHODS: TestNetworkPath static method
    static [Boolean] TestNetworkPath([String]$Path) {
        # Return whether the path is a network (UNC) or device path, or starts with the letter of a network drive, without touching what it leads to
        return ($Path -match '(^|::)[\\/]{2}' -Or ($Path -match '^[A-Za-z]:' -And [System.IO.DriveInfo]::new($Path.Substring(0,1)).DriveType -eq [System.IO.DriveType]::Network))
    }
    # METHODS: ResolveKeyPath static method
    static [String] ResolveKeyPath([String]$Path,[System.Management.Automation.PSCmdlet]$Cmdlet) {
        # Determine if the path is empty, as from a variable that isn't set; refuse it, rather than build without a key
        If ([String]::IsNullOrEmpty($Path) -eq $true) { [OzoPublicKey]::Refuse("the path is empty") }
        # Determine if it looks like a key rather than a path
        If ($Path -match '^\s*(ssh-|ecdsa-sha2-|sk-)[^ ]+ |(^|\s)AAAA[A-Za-z0-9+/]{8}|-----|PuTTY-User|[\r\n]|[A-Za-z0-9+/=]{100}') { [OzoPublicKey]::Refuse("-PublicKeyPath takes the path of a file, not the key itself") }
        # Determine if it is a network (UNC) or device path; reading one would send the elevated account's credentials to that computer, so refuse it before anything touches it
        If ([Main]::TestNetworkPath($Path) -eq $true) { [OzoPublicKey]::Refuse("the file must be on this computer, not on the network") }
        [String] $FullPath = [Main]::ResolveFilePath($Path,$Cmdlet)
        # Determine if it wasn't resolved, or leads to another computer through a drive
        If ([String]::IsNullOrEmpty($FullPath) -eq $true) { [OzoPublicKey]::Refuse("the path isn't valid") }
        If ([Main]::TestNetworkPath($FullPath) -eq $true) { [OzoPublicKey]::Refuse("the file must be on this computer, not on the network") }
        # Return
        return $FullPath
    }
    # METHODS: ReadKeyFile static method
    static [Byte[]] ReadKeyFile([String]$Path) {
        # Determine if the file doesn't exist
        If ([System.IO.File]::Exists($Path) -eq $false) { [OzoPublicKey]::Refuse("the file doesn't exist") }
        # Read at most one byte more than a key file may have, so OzoPublicKey refuses a longer one
        [Byte[]] $Buffer = [System.Array]::CreateInstance([Byte],16385)
        [Int32] $Count = 0
        # Open the file only to read it; another program may have it open
        $Stream = [System.IO.File]::Open($Path,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::ReadWrite)
        # Try to read the file, and close it in Finally
        Try {
            [Int32] $Read = 0
            # Iterate until the buffer is full or the file ends
            While ($Count -lt $Buffer.Length -And ($Read = $Stream.Read($Buffer,$Count,$Buffer.Length - $Count)) -gt 0) { $Count += $Read }
        } Finally {
            $Stream.Dispose()
        }
        # Return
        [Byte[]] $Bytes = [System.Array]::CreateInstance([Byte],$Count)
        [Array]::Copy($Buffer,$Bytes,$Count)
        return $Bytes
    }
    # METHODS: ResolveBuildDir static method
    static [String] ResolveBuildDir([String]$BuildsDir,[String]$Name,[String]$EarlierName) {
        # Set the folder's path, and its path under the earlier name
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

# OzoISOBase class; what the Windows and Linux ISOs share: the staging folder, the link checks, and saving the finished ISO
Class OzoISOBase {
    # PROPERTIES: Booleans
    [Boolean] $Prepared = $false
    [Boolean] $Published = $false
    [Boolean] $Skipped = $false
    [Boolean] $StagingCreated = $false
    [Boolean] $Succeeded = $false
    # PROPERTIES: Strings
    [String] $customISOLabel  = $null
    [String] $roboCopyExePath = $null
    # PROPERTIES: Lists
    [System.Collections.Generic.List[String]] $Messages = @()
    [System.Collections.Generic.List[String]] $Warnings = @()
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
        # Return whether the item itself is a reparse point (a mount point, junction or symbolic link), without following it; the module function reads the item's own attributes and throws the original error if it doesn't exist or can't be read; load-bearing, because the operator can turn a build folder into a junction (Implement-Prerequisites D22)
        return (@(Get-OZOReparsePoint -LiteralPath $Path -ErrorAction Stop).Count -gt 0)
    }
    # METHODS: FindReparsePoint static method
    static [String] FindReparsePoint([String]$Path) {
        # Return the first junction or symbolic link that is the folder or is inside it, or an empty string; the module function never enters a link, stops at the first match and throws if a folder can't be listed; load-bearing, because the operator can turn any folder under Builds into a junction (Implement-Prerequisites D22)
        [String] $Link = (Get-OZOReparsePoint -LiteralPath $Path -Recurse -ErrorAction Stop | Select-Object -First 1)
        # Determine if none was found; a [String] method can return $null, so return an empty string, as earlier versions did
        If ([String]::IsNullOrEmpty($Link) -eq $true) { return "" }
        # Return its path
        return $Link
    }
    # METHODS: GetWriterSids static method
    static [String[]] GetWriterSids([String]$Path) {
        # Return the SID of each account other than Administrators and SYSTEM that a file or folder's permissions allow to change it, inherited entries and a non-admin owner included, because a folder from earlier versions inherits from the drive; throws if the permissions can't be read (Get-Acl stops); the module function counts the same write rights as earlier versions, and also a non-admin owner, who can change the permissions
        return [String[]]@(Get-OZOAclWriter -AclObject (Get-Acl -LiteralPath $Path -ErrorAction Stop) | ForEach-Object { [String]$_.Sid })
    }
    # METHODS: FlushFile static method
    static [Void] FlushFile([String]$Path) {
        # Make Windows write a file that another program created to the disk; others may have it open, as an antivirus scanner may
        $Stream = [System.IO.File]::Open($Path,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Write,[System.IO.FileShare]::ReadWrite)
        # Try to write it, and close it in Finally
        Try {
            $Stream.Flush($true)
        } Finally {
            $Stream.Dispose()
        }
    }
    # METHODS: TestISOName method
    Hidden [Boolean] TestISOName($MovePath) {
        # Return false, and record why, when a folder, or a junction or symbolic link to one, has the ISO's name in the Downloads folder; it isn't an ISO, and the ISO can't be saved there; its own attributes are read without following it, so it doesn't matter where a link leads, or whether its target still exists
        Try {
            # Determine if there is nothing with that name, or it isn't a folder
            If ([OzoISOBase]::TestEntry($MovePath) -eq $false -Or ([System.IO.File]::GetAttributes($MovePath) -band [System.IO.FileAttributes]::Directory) -eq 0) { return $true }
            # Determine if the folder is a link
            If ([OzoISOBase]::TestReparsePoint($MovePath) -eq $true) {
                # Folder is a link; record it
                $this.Messages.Add(("Not built or saved, because " + $MovePath + " is a junction or symbolic link to a folder, not an ISO; rename or delete the link and run this script again"))
            } Else {
                # Folder isn't a link; record it
                $this.Messages.Add(("Not built or saved, because " + $MovePath + " is a folder, not an ISO; move, rename or delete the folder and run this script again"))
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to check " + $MovePath + " with error " + $_))
        }
        # Folder has the ISO's name, or the check failed; return false
        return $false
    }
    # METHODS: TestExistingISO method
    Hidden [Boolean] TestExistingISO($MovePath,$OutputPath,$OperatorSid) {
        # Set whether the ISO is in each place an earlier run can have left it: the Downloads folder and the lab's ISO folder
        [Boolean] $InDownloads = (Test-Path -LiteralPath $MovePath)
        [Boolean] $InLab = (Test-Path -LiteralPath $OutputPath)
        # Determine if it is in both; an interrupted move between drives leaves both, with an incomplete ISO in Downloads, and this script never replaces or chooses between them
        If ($InDownloads -eq $true -And $InLab -eq $true) {
            # Both exist; record it without marking it skipped, so the run exits with 1
            $this.Messages.Add(("Not saved, because " + $OutputPath + " is waiting to be moved to your Downloads folder, but " + $MovePath + " already exists and may be older or incomplete; delete the one you don't want and run this script again"))
        } ElseIf ($InLab -eq $true) {
            # Only the kept ISO exists; try again to save it
            $this.SaveKeptISO($OutputPath,$MovePath,$OperatorSid)
        } ElseIf ($InDownloads -eq $true -And $this.TestDownloadsFolder($MovePath) -eq $true) {
            # ISO exists in Downloads, and the folder isn't a link that the elevated unblock could follow; determine if the ISO is marked as downloaded, before unblocking it removes the mark; this script's own ISOs never are, so warn, but carry on, because a colleague may have built it (D16)
            If ((Test-OZOZoneIdentifier -LiteralPath $MovePath) -eq $true) {
                # ISO is marked; record a warning
                $this.Warnings.Add(($MovePath + " already exists and is marked as downloaded from the internet or another computer. This run didn't build or check it, so use it only if you trust where it came from"))
            }
            # Determine if the ISO is unblocked, which is harmless to repeat
            If ($this.UnblockISO($MovePath,"which already exists from an earlier run","run {0}, or move or delete it and run this script again") -eq $true) {
                # ISO is unblocked; record it as skipped, so a rerun isn't a failure
                $this.Messages.Add(("Skipped, because " + $MovePath + " already exists; to build it again, move or delete it"))
                $this.Skipped = $true
            }
        }
        # Return whether it exists; one that couldn't be saved or unblocked isn't marked skipped, so the run exits with 1
        return ($InDownloads -eq $true -Or $InLab -eq $true)
    }
    # METHODS: SaveKeptISO method
    Hidden [Void] SaveKeptISO($OutputPath,$MovePath,$OperatorSid) {
        # Determine if the kept ISO is safe to move; TestKeptISO records why not
        If ($this.TestKeptISO($OutputPath,$OperatorSid) -eq $false) { return }
        # ISO is safe; determine if it moves to the Downloads folder
        $this.Published = $true
        If ($this.MoveISO($OutputPath,$MovePath,$OperatorSid) -eq $true) {
            # ISO moved; report success, and what it may hold, because this run didn't build it
            $this.Messages.Add(("Success; saved the ISO that an earlier run built and kept in " + (Split-Path -Path $OutputPath -Parent) + ". It doesn't have any changes made since then, and a Linux ISO holds root's SSH key if that run was given one; to build it again, delete " + $MovePath + " and run this script again"))
            $this.Succeeded = $true
        }
        # Determine if it wasn't moved; ReportKeptISO records where it is
        $this.ReportKeptISO($OutputPath,$false)
    }
    # METHODS: TestKeptISO method
    Hidden [Boolean] TestKeptISO($OutputPath,$OperatorSid) {
        # An ISO in the lab's ISO folder is always finished, because PublishISO renames it there only once it is complete, and only administrators can put one there. Check that this holds before anything elevated touches it: a link planted in its place could turn the unblock, the permissions or the move onto another file (load-bearing; Implement-Prerequisites D22)
        [String] $Reason = ""
        [String] $ISODir = (Split-Path -Path $OutputPath -Parent)
        [String] $LabDir = (Split-Path -Path $ISODir -Parent)
        [String] $MountDir = (Join-Path -Path $LabDir -ChildPath "Mount")
        Try {
            # Determine if the ISO, the ISO folder or Mount is a link; with a link to another drive, PublishISO would copy, and an interrupted copy is incomplete
            ForEach ($Path in @($OutputPath,$ISODir,$MountDir)) {
                If ([OzoISOBase]::TestEntry($Path) -eq $true -And [OzoISOBase]::TestReparsePoint($Path) -eq $true) { $Reason = ($Path + " is a junction or symbolic link (a reparse point)"); break }
            }
            # Determine if it isn't a file
            If ([String]::IsNullOrEmpty($Reason) -eq $true -And [System.IO.File]::Exists($OutputPath) -eq $false) { $Reason = "it isn't a file" }
            # Determine if nothing is wrong so far
            If ([String]::IsNullOrEmpty($Reason) -eq $true) {
                # Set the accounts that can change the ISO; the operator can if an earlier run already unblocked it and gave it its final permissions
                [String[]] $FileSids = [OzoISOBase]::GetWriterSids($OutputPath)
                $this.Prepared = ($FileSids -contains $OperatorSid)
                # Determine if anyone but administrators can change the folders, or anyone but administrators and the operator can change the ISO
                [String[]] $Others = @(@([OzoISOBase]::GetWriterSids($LabDir)) + @([OzoISOBase]::GetWriterSids($ISODir)) + @($FileSids | Where-Object { $_ -ne $OperatorSid }) | Select-Object -Unique)
                If ($Others.Count -gt 0) { $Reason = ("it, or the folder it's in, can be changed by " + (@($Others | ForEach-Object { (Resolve-OZOAccountName -Sid $_) }) -join ", ")) }
            }
        } Catch {
            # Failure; never move an ISO that couldn't be checked
            $Reason = ("it couldn't be checked, with error " + $_)
        }
        # Determine if there is a reason not to move it
        If ([String]::IsNullOrEmpty($Reason) -eq $false) {
            # ISO isn't safe to move; record it
            $this.Messages.Add(("Not saved in your Downloads folder: " + $OutputPath + " already exists, but this script won't move it, because " + $Reason + "; delete it and run this script again to build it"))
            return $false
        }
        # ISO is safe to move; return true
        return $true
    }
    # METHODS: TestBuildFolder method
    Hidden [Boolean] TestBuildFolder($BuildDir) {
        # Control variable
        [Boolean] $Return = $true
        # The operator can change the build folder, so make sure it holds only ordinary files and folders, which this script copies without following links
        [String] $Link = ""
        Try {
            # Determine if the build folder or Builds is itself a reparse point, then find the first one inside; load-bearing, because the operator can empty a build folder and turn it into a junction (Implement-Prerequisites D22)
            ForEach ($Folder in @((Split-Path -Path $BuildDir -Parent),$BuildDir)) {
                If ([OzoISOBase]::TestReparsePoint($Folder) -eq $true) { $Link = $Folder; break }
            }
            # Determine if neither is one; search the build folder
            If ([String]::IsNullOrEmpty($Link) -eq $true) { $Link = [OzoISOBase]::FindReparsePoint($BuildDir) }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Unable to check " + $BuildDir + " for junctions and symbolic links with error " + $_))
            $Return = $false
        }
        # Determine if a reparse point was found
        If ([String]::IsNullOrEmpty($Link) -eq $false) {
            # Reparse point found; record it
            $this.Messages.Add(($Link + " is a junction or symbolic link (a reparse point); the build folder must hold only ordinary files and folders. Remove the link and run this script again"))
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: TestMountFolder method
    Hidden [Boolean] TestMountFolder($MountDir) {
        # Determine if the Mount folder does not exist; this script doesn't create it, because ozo-lab-implement-prerequisites -Customization creates it for administrators only
        If ((Test-Path -LiteralPath $MountDir -PathType Container) -eq $false) {
            # Mount folder does not exist; record it
            $this.Messages.Add(($MountDir + " does not exist; run ozo-lab-implement-prerequisites -Customization, which creates it"))
            return $false
        }
        # Mount folder exists; return true
        return $true
    }
    # METHODS: PrepareStaging method
    Hidden [Boolean] PrepareStaging($StagingDir) {
        # Try to create a fresh staging folder for administrators only, removing one left by an interrupted earlier run
        Try {
            # Determine if a staging folder is left over; checked without following it
            If ([OzoISOBase]::TestEntry($StagingDir) -eq $true) {
                # Determine if it is, or holds, a junction or symbolic link; this script never creates one, so leave it alone rather than delete through it elevated (keep this check; Implement-Prerequisites D22)
                If ([String]::IsNullOrEmpty([OzoISOBase]::FindReparsePoint($StagingDir)) -eq $false) {
                    # Staging folder is, or holds, a link; record it
                    $this.Messages.Add(($StagingDir + " is, or holds, a junction or symbolic link, which this script never creates; remove it and run this script again"))
                    return $false
                }
                # Leftover is ordinary; remove it
                $this.Messages.Add(("Removing the staging folder " + $StagingDir + " left by an interrupted earlier run"))
                Remove-Item -LiteralPath $StagingDir -Recurse -Force -ErrorAction Stop
            }
            # Create the staging folder with its admin-only ACL, owned by Administrators, in one step, so it is never open to other accounts; the module function throws if anything is already there, if Mount or a folder above it is a link, or if the new folder's entries or owner aren't the ones asked for, so a folder another account made in the moment after the removal is never used (OZOFiles review #5); the operator already confirmed this ISO, so the function doesn't ask again, and -WhatIf never reaches here
            $null = New-OZODirectoryWithSecurity -LiteralPath $StagingDir -Security (New-OZOAdminOnlyDirectorySecurity) -WhatIf:$false -Confirm:$false -ErrorAction Stop
            # Determine if the folder isn't admin-only or isn't owned by Administrators or SYSTEM, which means another account changed it first
            If ((Test-OZOAdminOnlyAcl -AclObject (Get-Acl -LiteralPath $StagingDir -ErrorAction Stop) -RequireAdminOwner) -eq $false) {
                # Folder isn't admin-only or admin-owned; throw, leaving it in place, because this script can't trust it
                throw "it isn't restricted to administrators, or isn't owned by Administrators or SYSTEM (any other owner could change its permissions); it was left in place, so check who changed it, delete it and run this script again"
            }
            # Folder is admin-only and admin-owned; mark it as created, so the clean-up removes it
            $this.StagingCreated = $true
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
                # robocopy failed; record it
                $this.Messages.Add(("robocopy exited with " + $Process.ExitCode + " while copying " + $BuildDir + " to " + $StagingDir))
                return $false
            }
            # Determine if the copy holds a junction or symbolic link, which the operator or another account could have put in Builds after it was checked; load-bearing, because /SL copies a symbolic link as a link (Implement-Prerequisites D22)
            [String] $Link = [OzoISOBase]::FindReparsePoint($StagingDir)
            If ([String]::IsNullOrEmpty($Link) -eq $false) {
                # Link found; record it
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
            If ([OzoISOBase]::TestEntry($StagingDir) -eq $true -And [OzoISOBase]::TestReparsePoint($StagingDir) -eq $false) {
                # Folder is there and ordinary; remove it
                Remove-Item -LiteralPath $StagingDir -Recurse -Force -ErrorAction Stop
            }
            $this.StagingCreated = $false
        } Catch {
            # Failure; record it, but don't fail the ISO, because the next run removes it
            $this.Messages.Add(("Couldn't remove the staging folder " + $StagingDir + " with error " + $_.Exception.Message + "; the next run removes it, or remove it yourself"))
        }
    }
    # METHODS: RemoveISO method
    Hidden [Boolean] RemoveISO($Path) {
        # Try to remove an unfinished ISO, which may not be there
        Try {
            # Determine if it is there; checked without following it
            If ([OzoISOBase]::TestEntry($Path) -eq $true) {
                # ISO is there; remove it
                Remove-Item -LiteralPath $Path -Force -ErrorAction Stop
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to remove the unfinished ISO " + $Path + " with error " + $_ + "; delete it and run this script again"))
            return $false
        }
        # ISO isn't there; return true
        return $true
    }
    # METHODS: PublishISO method
    Hidden [Boolean] PublishISO($PartialPath,$CustomISOOutputPath) {
        # Try to move the finished ISO to the lab's ISO folder; the move fails if a file, folder or link with the ISO's name appeared there (Move-Item would move the ISO into a folder or junction; PaulBlart F1), and is a rename, because Mount and ISO are on one volume, so an interrupted run never leaves part of an ISO there (keep it so; the next run saves what it finds there)
        Try {
            [System.IO.File]::Move($PartialPath,$CustomISOOutputPath)
            # Success; record it, so the run reports where the ISO is if it can't be saved in the Downloads folder
            $this.Published = $true
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to move the finished ISO from " + $PartialPath + " to " + $CustomISOOutputPath + " with error " + $_))
            return $false
        }
        # Success; return true
        return $true
    }
    # METHODS: ReportKeptISO method
    Hidden [Void] ReportKeptISO($CustomISOOutputPath,$HasKey) {
        # Determine if the finished ISO is in the lab's ISO folder because it couldn't be saved in the Downloads folder
        If ($this.Published -eq $true -And $this.Succeeded -eq $false -And (Test-Path -LiteralPath $CustomISOOutputPath) -eq $true) {
            # ISO wasn't saved; record where it is, after the message that says why; with a key, the next run refuses an ISO that already exists, so say how to save this one
            [String] $Remedy = "run this script again to save it without building it again"
            If ($HasKey -eq $true) { $Remedy = "run this script again without -PublicKeyPath to save it, with the key already in it, without building it again; a Linux ISO that doesn't exist yet would be built without the key" }
            $this.Messages.Add(("Kept the finished ISO as " + $CustomISOOutputPath + ", because it couldn't be saved in your Downloads folder; once the problem is fixed, " + $Remedy))
        }
    }
    # METHODS: MoveISO method
    Hidden [Boolean] MoveISO($CustomISOOutputPath,$CustomISOMovePath,$OperatorSid) {
        # Determine if the ISO doesn't move: unblock it and give it its final permissions while it is still in the lab's ISO folder, which only administrators can change, then move it; nothing is ever set by path after the move, because the operator can change Downloads and could put a link there (PaulBlart F1). Leave out both when an earlier run already did them, because the operator can change the ISO since then. Each method records its own failure
        If (($this.Prepared -eq $false -And ($this.UnblockISO($CustomISOOutputPath,"before moving it to your Downloads folder","run this script again") -eq $false -Or $this.SecureISO($CustomISOOutputPath,$OperatorSid) -eq $false)) -Or $this.TestDownloadsFolder($CustomISOMovePath) -eq $false) {
            # ISO can't be moved safely; return false
            return $false
        }
        # Try to move the ISO to the Downloads folder; the move fails if a file, folder or link with the ISO's name appeared there (Move-Item would move the ISO into a folder or junction; PaulBlart F1), and a move on one volume keeps the permissions just set
        Try {
            [System.IO.File]::Move($CustomISOOutputPath,$CustomISOMovePath)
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
        # Try to give the ISO its own protected permissions: full control for the operator, Administrators and SYSTEM, read only for Hyper-V's VMs, and nothing inherited
        Try {
            # Create an empty permission list; protect it, so it inherits nothing
            $Security = New-Object -TypeName System.Security.AccessControl.FileSecurity
            $Security.SetAccessRuleProtection($true,$false)
            # Iterate over the operator, Administrators and SYSTEM; give each full control
            ForEach ($Sid in @(@($OperatorSid,"S-1-5-32-544","S-1-5-18") | Where-Object { [String]::IsNullOrEmpty($_) -eq $false } | Select-Object -Unique)) {
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid),"FullControl","Allow"))
            }
            # Iterate over Hyper-V's VMs (NT VIRTUAL MACHINE\Virtual Machines) and Hyper-V's capability SID; give each read only (FR, as Hyper-V writes when an ISO is attached), so a VM can start from an ISO rebuilt after it was attached (D26)
            ForEach ($Sid in @("S-1-5-83-0","S-1-15-3-1024-2268835264-3721307629-241982045-173645152-1490879176-104643441-2915960892-1612460704")) {
                $Security.AddAccessRule((New-Object -TypeName System.Security.AccessControl.FileSystemAccessRule -ArgumentList (New-Object -TypeName System.Security.Principal.SecurityIdentifier -ArgumentList $Sid),"Read","Allow"))
            }
            # Set the permissions
            Set-Acl -LiteralPath $Path -AclObject $Security -ErrorAction Stop
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to set the permissions of " + $Path + " with error " + $_ + "; run this script again"))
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
                If ([OzoISOBase]::TestEntry($Folder.FullName) -eq $true -And [OzoISOBase]::TestReparsePoint($Folder.FullName) -eq $true) {
                    # Folder is a link; record it
                    $this.Messages.Add(($Folder.FullName + " is a junction or symbolic link (a reparse point), so the ISO isn't saved in " + (Split-Path -Path $MovePath -Parent) + "; make it an ordinary folder and run this script again"))
                    return $false
                }
                # Folder isn't a link; go up to the one above it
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

# OzoISO class; builds one Windows ISO
Class OzoISO : OzoISOBase {
    # PROPERTIES: Booleans
    [Boolean] $Mounted = $false
    [Boolean] $MountPointAdded = $false
    # PROPERTIES: Strings
    [String] $mountVolExePath = $null
    # METHODS: Constructor method
    OzoISO($CustomISOLabel,$CustomISOBuildDir,$CustomISOMovePath,$CustomISOMountDir,$CustomISOOutputPath,$CustomWIMDir,$SourceIndex,$SourceISOPath,$OperatorSid) {
        # Turn off confirmation prompts for everything this constructor calls, cleanup included; Main has already asked about this ISO, and a No to a later prompt would skip that step without an error
        $ConfirmPreference = "None"
        # Set properties; mountvol.exe is called by its full path, because the script runs elevated
        $this.customISOLabel = $CustomISOLabel
        $this.mountVolExePath = (Join-Path -Path $Env:SystemRoot -ChildPath "System32\mountvol.exe")
        $this.roboCopyExePath = (Join-Path -Path $Env:SystemRoot -ChildPath "System32\Robocopy.exe")
        # Set the mount point: a folder named after the source ISO inside Mount, which keeps Mount's admin-only permissions and never shows up in Explorer as a drive
        [String] $MountPointPath = (Join-Path -Path $CustomISOMountDir -ChildPath ([System.IO.Path]::GetFileNameWithoutExtension($SourceISOPath)))
        # Set the oscdimg.exe path
        [String] $OscdImgExePath = (Join-Path -Path ${Env:ProgramFiles(x86)} -ChildPath "Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe")
        # Determine if a folder has the custom ISO's name in Downloads; TestISOName records it
        If ($this.TestISOName($CustomISOMovePath) -eq $false) { return }
        # Determine if a custom ISO from an earlier run exists
        If ($this.TestExistingISO($CustomISOMovePath,$CustomISOOutputPath,$OperatorSid) -eq $true) {
            # Custom ISO exists, and TestExistingISO saved it, skipped it or recorded why not
            return
        }
        # Set the staging folder: a fresh folder for administrators only, inside Mount, so it is on the lab's volume and moving the WIM and the ISO out of it is a rename; the operator can change Builds, so this script builds a copy and never writes, moves or deletes anything in Builds (D9)
        [String] $StagingDir = (Join-Path -Path $CustomISOMountDir -ChildPath ($CustomISOLabel + ".staging"))
        # Set the path that the ISO is created at: in Mount, not ISO, because the next run takes an ISO in the ISO folder for a finished one and saves it
        [String] $PartialPath = (Join-Path -Path $CustomISOMountDir -ChildPath ($CustomISOLabel + ".partial.iso"))
        # Determine if the Downloads folder or a folder above it is a link; refuse before building, since the ISO could never be saved there safely (PaulBlart F1)
        If ($this.TestDownloadsFolder($CustomISOMovePath) -eq $false) {
            # Link found; TestDownloadsFolder recorded it
            return
        }
        # Determine if the ISO validates
        If ($this.ValidateISO($CustomISOBuildDir,$CustomISOMountDir,$OscdImgExePath,$SourceISOPath) -eq $true) {
            # ISO validates; try to build it, and release the source ISO and remove the staging folder in Finally, so a failure at any step never leaves a mount point, a mounted image or a staging copy
            Try {
                # Determine if the staging folder is ready, no unfinished ISO is left over, the operator's files copy into it, the mount point is ready and the source ISO mounts there
                If ($this.PrepareStaging($StagingDir) -eq $true -And $this.RemoveISO($PartialPath) -eq $true -And $this.CopyBuildFiles($CustomISOBuildDir,$StagingDir) -eq $true -And $this.PrepareMountPoint($MountPointPath,$SourceISOPath) -eq $true -And $this.MountISO($SourceISOPath,$MountPointPath) -eq $true) {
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
                                If ($this.CreateISO($CustomISOLabel,$StagingDir,$PartialPath,$OscdImgExePath) -eq $true) {
                                    # ISO created; determine if it moves to the lab's ISO folder, and then to the Downloads folder
                                    If ($this.PublishISO($PartialPath,$CustomISOOutputPath) -eq $true -And $this.MoveISO($CustomISOOutputPath,$CustomISOMovePath,$OperatorSid) -eq $true) {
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
                # Remove an unfinished ISO, and record where a finished one is if it couldn't be saved in the Downloads folder
                $null = $this.RemoveISO($PartialPath)
                $this.ReportKeptISO($CustomISOOutputPath,$false)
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
            # Build folder exists; determine if it is, or holds, a link, which TestBuildFolder records
            If ($this.TestBuildFolder($CustomISOBuildDir) -eq $false) { $Return = $false }
        }
        # Determine if the Mount folder does not exist; TestMountFolder records it
        If ($this.TestMountFolder($CustomISOMountDir) -eq $false) { $Return = $false }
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
    # METHODS: CopyISO method
    Hidden [Boolean] CopyISO($MountPointPath,$TargetPath) {
        # Control variable
        [Boolean] $Return = $true
        # Try to copy the source ISO's contents to the staging folder; list them with -LiteralPath, because the lab folder may contain [ or ]
        Try {
            [String[]] $Items = @(Get-ChildItem -LiteralPath $MountPointPath -Force -ErrorAction Stop | ForEach-Object { $_.FullName })
            # Determine if the mounted volume is empty
            If ($Items.Count -eq 0) {
                # Volume is empty; throw
                throw ($MountPointPath + " is empty")
            }
            # Copy the contents
            Copy-Item -Force -Recurse -LiteralPath $Items -Destination $TargetPath -ErrorAction Stop
            # Success
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to copy source ISO with error " + $_))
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
            $this.Messages.Add(("Failed to move " + $SourcePath + " to " + $TargetPath + " with error " + $_))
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
        # Determine if the target WIM exists; this is a safety net, because MoveWIM leaves nothing there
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
        # Set the oscdimg arguments: the label, the UEFI boot file, the staging folder and the output path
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
            } Else {
                # oscdimg succeeded; make Windows write the ISO to the disk, because an ISO in the lab's ISO folder counts as finished, so it must survive a power cut
                [OzoISOBase]::FlushFile($ciop)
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
}

# OzoLinuxISO class; builds one Linux ISO
Class OzoLinuxISO : OzoISOBase {
    # METHODS: Constructor method
    OzoLinuxISO([Hashtable]$Definition,[String]$LabDirectory,[String]$DownloadsDirectory,[String]$OperatorSid,[OzoPublicKey]$PublicKey) {
        # Turn off confirmation prompts for everything this constructor calls, cleanup included; Main has already asked about this ISO, and a No to a later prompt would skip that step without an error
        $ConfirmPreference = "None"
        # Set properties
        $this.customISOLabel = $Definition.Label
        $this.roboCopyExePath = (Join-Path -Path $Env:SystemRoot -ChildPath "System32\Robocopy.exe")
        # Set the paths
        [String] $BuildDir = (Join-Path -Path (Join-Path -Path $LabDirectory -ChildPath "Builds") -ChildPath $Definition.BuildFolder)
        [String] $MountDir = (Join-Path -Path $LabDirectory -ChildPath "Mount")
        [String] $SourcePath = (Join-Path -Path (Join-Path -Path $LabDirectory -ChildPath "ISO") -ChildPath $Definition.SourceName)
        [String] $OutputPath = (Join-Path -Path (Join-Path -Path $LabDirectory -ChildPath "ISO") -ChildPath ($Definition.Label + ".iso"))
        [String] $MovePath = (Join-Path -Path $DownloadsDirectory -ChildPath ($Definition.Label + ".iso"))
        [String] $StagingDir = (Join-Path -Path $MountDir -ChildPath ($Definition.Label + ".staging"))
        # Determine if a folder has the ISO's name in Downloads; TestISOName records it
        If ($this.TestISOName($MovePath) -eq $false) { return }
        # Determine if a key was given; then an ISO that already exists is a failure rather than a skip, because it may lack the key
        If ($null -ne $PublicKey) {
            # Key was given; iterate over the places a custom ISO from an earlier run can be
            [Boolean] $Exists = $false
            ForEach ($ExistingPath in @($MovePath,$OutputPath)) {
                # Determine if the custom ISO already exists there
                If ((Test-Path -LiteralPath $ExistingPath) -eq $true) {
                    # Custom ISO exists; record which file to delete
                    $this.Messages.Add(("Not built, because " + $ExistingPath + " already exists and may not have the key given with -PublicKeyPath; delete it and run this script again"))
                    $Exists = $true
                }
            }
            # Determine if one existed
            If ($Exists -eq $true) { return }
        } ElseIf ($this.TestExistingISO($MovePath,$OutputPath,$OperatorSid) -eq $true) {
            # Custom ISO exists, and TestExistingISO saved it, skipped it or recorded why not
            return
        }
        # Determine if the Downloads folder is, or is below, a link, or the ISO doesn't validate; each method records why
        If ($this.TestDownloadsFolder($MovePath) -eq $false -Or $this.ValidateISO($BuildDir,$MountDir,$SourcePath) -eq $false) { return }
        # Try to build the ISO, and remove the staging folder in Finally, so a failure at any step never leaves a partial ISO
        Try {
            # Determine if the staging folder is ready and the operator's files copy into it; everything after this reads the copy, which the operator can't change
            [String] $StagedBuildDir = (Join-Path -Path $StagingDir -ChildPath "Build")
            If ($this.PrepareStaging($StagingDir) -eq $true -And $this.CopyBuildFiles($BuildDir,$StagedBuildDir) -eq $true -And $this.CheckBuildFiles($Definition,$BuildDir,$StagedBuildDir,$PublicKey) -eq $true) {
                # Files are ready; determine if the ISO is created, moves to the lab's ISO folder, and then to the Downloads folder
                [String] $PartialPath = (Join-Path -Path $StagingDir -ChildPath ($Definition.Label + ".iso"))
                If ($this.CreateISO($Definition,$SourcePath,$PartialPath,$StagedBuildDir,$PublicKey) -eq $true -And $this.PublishISO($PartialPath,$OutputPath) -eq $true -And $this.MoveISO($OutputPath,$MovePath,$OperatorSid) -eq $true) {
                    # ISO moved; report success
                    $this.Messages.Add("Success")
                    $this.Succeeded = $true
                }
            }
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to build the ISO with error " + $_))
        } Finally {
            # Record where a finished ISO is if it couldn't be saved in the Downloads folder
            $this.ReportKeptISO($OutputPath,($null -ne $PublicKey))
            # Determine if this run created the staging folder
            If ($this.StagingCreated -eq $true) {
                # Staging folder is this run's; remove it, and any partial ISO in it
                $this.RemoveStaging($StagingDir)
            }
        }
    }
    # METHODS: GetDefinitions static method
    static [Hashtable[]] GetDefinitions() {
        # Return one table per Linux ISO; SHA256 pins the exact source ISO, and everything else is true only of that ISO. To move to a new version: check the distribution's GPG signature on its checksum file, change this table, test that both ISOs boot and install, and release
        # Files maps each archive entry to its file in the build folder. MenuPaths is the boot menu the firmware reads, and MenuCount the number of copies of it on the ISO. ArchivePaths is the file that is pointed at the archive: one that nothing reads, on UEFI or BIOS. Primary and Joliet are the ISO's two directory trees. <ROOTKEY> in Menu becomes the boot parameter that tells the installer a key is in the archive
        return [Hashtable[]]@(
            @{
                Label        = "OZO-Linux-Lab-AlmaLinux"
                SourceName   = "almalinux.iso"
                SourceTitle  = "AlmaLinux-10.3-x86_64-boot.iso"
                SHA256       = "d842df0dca98a3bf79c84cfcce49505ba7a7f56f03dcb02639b8377410154f4d"
                BuildFolder  = "AlmaLinux"
                Files        = [Ordered]@{ "ks.cfg" = "ozo-linux-lab-almalinux-10-vm.cfg" }
                MenuCount    = 2
                MenuPaths    = @{ Primary = @("EFI","BOOT","GRUB.CFG;1"); Joliet = @("EFI","BOOT","grub.cfg") }
                ArchivePaths = @{ Primary = @("BOOT","GRUB2","I386_PC","CONFIG.H;1"); Joliet = @("boot","grub2","i386-pc","config.h") }
                # ip= and nameserver= give the installer the address the kickstart gives the VM, so it reaches the repositories when OZO Lab NAT has no DHCP (the AD lab's domain controller is off)
                # initrdefi loads two RAM disks, which the kernel unpacks into one: the installer's, then the archive with ks.cfg and any key file, which the ISO lists under the name of config.h, a GRUB header for building BIOS modules that nothing reads
                Menu         = @(
                    "set default=0",
                    "set timeout_style=menu",
                    "set timeout=60",
                    "insmod efi_gop",
                    "insmod efi_uga",
                    "insmod all_video",
                    "set gfxpayload=keep",
                    "search --no-floppy --set=root -l 'AlmaLinux-10-3-x86_64-dvd'",
                    "menuentry 'Erase disk and install OZO Linux Lab AlmaLinux (turn VM off to stop)' {",
                    "`tlinuxefi /images/pxeboot/vmlinuz inst.stage2=hd:LABEL=AlmaLinux-10-3-x86_64-dvd inst.ks=file:/ks.cfg ip=172.16.1.3::172.16.1.1:255.255.255.0:::none nameserver=1.1.1.1<ROOTKEY> quiet",
                    "`tinitrdefi /images/pxeboot/initrd.img /boot/grub2/i386-pc/config.h",
                    "}"
                )
            },
            @{
                Label        = "OZO-Linux-Lab-Debian"
                SourceName   = "debian.iso"
                SourceTitle  = "debian-13.8.0-amd64-netinst.iso"
                SHA256       = "3770c7a54890f7574a68a8b402e553806a81d6bccfb379554caad3a9a857931e"
                BuildFolder  = "Debian"
                Files        = [Ordered]@{ "preseed.cfg" = "ozo-linux-lab-debian-13-vm.cfg" }
                MenuCount    = 1
                MenuPaths    = @{ Primary = @("BOOT","GRUB","GRUB.CFG;1"); Joliet = @("boot","grub","grub.cfg") }
                ArchivePaths = @{ Primary = @("ISOLINUX","WIN32_LO.INI;1"); Joliet = @("isolinux","win32-loader.ini") }
                Menu         = @(
                    "set default=0",
                    "set timeout_style=menu",
                    "set timeout=60",
                    "insmod efi_gop",
                    "insmod efi_uga",
                    "insmod all_video",
                    "set gfxpayload=keep",
                    "menuentry 'Erase disk and install OZO Linux Lab Debian (turn VM off to stop)' {",
                    "`tlinux /install.amd/vmlinuz priority=critical vga=788<ROOTKEY> --- quiet",
                    "`tinitrd /install.amd/initrd.gz /isolinux/win32-loader.ini",
                    "}"
                )
            }
        )
    }
    # METHODS: GetMenu static method
    static [Byte[]] GetMenu([Hashtable]$Definition,[Boolean]$HasKey) {
        # Return the boot menu's bytes, with the boot parameter only when a key is in the archive; with the parameter and no key, the install refuses
        [String] $RootKey = ""
        # Determine if a key is in the archive
        If ($HasKey -eq $true) { $RootKey = " ozo.rootkey=1" }
        # Return
        return [System.Text.Encoding]::ASCII.GetBytes((($Definition.Menu -join "`n") + "`n").Replace("<ROOTKEY>",$RootKey))
    }
    # METHODS: ValidateISO method
    Hidden [Boolean] ValidateISO([String]$BuildDir,[String]$MountDir,[String]$SourcePath) {
        # Control variable
        [Boolean] $Return = $true
        # Determine if the source ISO does not exist
        If ((Test-Path -LiteralPath $SourcePath -PathType Leaf) -eq $false) {
            # Source ISO does not exist; record it
            $this.Messages.Add(($SourcePath + " does not exist; run ozo-lab-implement-prerequisites -Customization, which downloads it"))
            $Return = $false
        }
        # Determine if the build folder does not exist, as in a lab folder made by an earlier version of the lab
        If ((Test-Path -LiteralPath $BuildDir -PathType Container) -eq $false) {
            # Build folder does not exist; record it, and how to get it
            $this.Messages.Add(($BuildDir + " does not exist, because the lab folder is from an earlier version of the lab; move the lab folder aside, run ozo-lab-implement-prerequisites -Customization, which creates a new one, and copy any changes you made in Builds into it"))
            $Return = $false
        } ElseIf ($this.TestBuildFolder($BuildDir) -eq $false) {
            # Build folder is, or holds, a link, and TestBuildFolder recorded it
            $Return = $false
        }
        # Determine if the Mount folder does not exist; TestMountFolder records it
        If ($this.TestMountFolder($MountDir) -eq $false) { $Return = $false }
        # Return
        return $Return
    }
    # METHODS: CheckBuildFiles method
    Hidden [Boolean] CheckBuildFiles([Hashtable]$Definition,[String]$BuildDir,[String]$StagedBuildDir,[OzoPublicKey]$PublicKey) {
        # Control variable
        [Boolean] $Return = $true
        # Iterate over the files that go into the archive; check each one's staged copy, and name the original in messages
        ForEach ($Name in @($Definition.Files.Values)) {
            [String] $Original = (Join-Path -Path $BuildDir -ChildPath $Name)
            [String] $Staged = (Join-Path -Path $StagedBuildDir -ChildPath $Name)
            # Determine if the file is missing
            If ([System.IO.File]::Exists($Staged) -eq $false) {
                # File is missing; record it
                $this.Messages.Add(($Original + " does not exist; copy it from the OZO Lab release, and run this script again"))
                $Return = $false
                continue
            }
            [Byte[]] $Bytes = [System.IO.File]::ReadAllBytes($Staged)
            # Determine if the file is empty, starts with a byte-order mark or has a carriage return; each breaks the installer, and Notepad can add the last two
            If ($Bytes.Length -eq 0) {
                # File is empty; record it
                $this.Messages.Add(($Original + " is empty; copy it from the OZO Lab release, and run this script again"))
                $Return = $false
            } ElseIf ($Bytes.Length -ge 2 -And (($Bytes[0] -eq 0xEF -And $Bytes[1] -eq 0xBB) -Or ($Bytes[0] -eq 0xFF -And $Bytes[1] -eq 0xFE) -Or ($Bytes[0] -eq 0xFE -And $Bytes[1] -eq 0xFF))) {
                # File starts with a byte-order mark; record it
                $this.Messages.Add(($Original + " starts with a byte-order mark, which the Linux installer can't read; save it as UTF-8 without a byte-order mark (BOM), and run this script again"))
                $Return = $false
            } ElseIf ([Array]::IndexOf($Bytes,[Byte]13) -ge 0) {
                # File has a carriage return; record it
                $this.Messages.Add(($Original + " has Windows line endings (CRLF), which the Linux installer can't read; save it with Linux line endings (LF), and run this script again"))
                $Return = $false
            } ElseIf ($null -ne $PublicKey -And [System.Text.Encoding]::GetEncoding(28591).GetString($Bytes).Contains("/ozo-root-keys.cfg") -eq $false) {
                # Key was given and the file doesn't handle one, as in an earlier OZO Lab release; record it
                $this.Messages.Add(($Original + " doesn't add an SSH key, because it is from an earlier OZO Lab release or was changed; copy it from the current release, or run this script again without -PublicKeyPath"))
                $Return = $false
            }
        }
        # Iterate over the other files in the build folder; warn that each is ignored, so a stray copy never reaches the ISO unnoticed
        ForEach ($File in @(Get-ChildItem -LiteralPath $StagedBuildDir -Recurse -Force -File -ErrorAction Stop)) {
            [String] $Relative = $File.FullName.Substring($StagedBuildDir.TrimEnd("\").Length + 1)
            # Determine if the file isn't in the archive
            If (@($Definition.Files.Values) -notcontains $Relative) {
                # File isn't in the archive; record a warning
                $this.Warnings.Add(("Ignoring " + (Join-Path -Path $BuildDir -ChildPath $Relative) + ", which the ISO doesn't use"))
            }
        }
        # Return
        return $Return
    }
    # METHODS: CreateISO method
    Hidden [Boolean] CreateISO([Hashtable]$Definition,[String]$SourcePath,[String]$PartialPath,[String]$StagedBuildDir,[OzoPublicKey]$PublicKey) {
        # Set the archive's entries: the build files, then the key file if a key was given
        [System.Collections.Specialized.OrderedDictionary] $Entries = [Ordered]@{}
        # Iterate over the build files
        ForEach ($Name in @($Definition.Files.Keys)) {
            $Entries.Add($Name,[System.IO.File]::ReadAllBytes((Join-Path -Path $StagedBuildDir -ChildPath $Definition.Files[$Name])))
        }
        # Determine if a key was given
        If ($null -ne $PublicKey) { $Entries.Add("ozo-root-keys.cfg",$PublicKey.GetBytes()) }
        [Byte[]] $Archive = [OzoISOPatch]::NewArchive($Entries)
        [Byte[]] $Menu = [OzoLinuxISO]::GetMenu($Definition,($null -ne $PublicKey))
        # Set the streams
        [System.IO.FileStream] $Source = $null
        [System.IO.FileStream] $Target = $null
        # Try to copy the source ISO, hashing it as it is copied, then customize and check the copy
        Try {
            $Source = [System.IO.File]::Open($SourcePath,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::Read)
            $Target = [System.IO.File]::Open($PartialPath,[System.IO.FileMode]::CreateNew,[System.IO.FileAccess]::ReadWrite,[System.IO.FileShare]::None)
            [String] $Hash = [OzoISOPatch]::CopyWithHash($Source,$Target)
            # Determine if the source ISO isn't exactly the pinned one; there is deliberately no way around this
            If ($Hash -ne $Definition.SHA256) {
                # Source ISO is another file; record it
                $this.Messages.Add(($SourcePath + " isn't " + $Definition.SourceTitle + ", the only version this script can customize (its SHA-256 is " + $Hash + " instead of " + $Definition.SHA256 + "); replace it with that version, or delete it and run ozo-lab-implement-prerequisites -Customization, which downloads it"))
                return $false
            }
            # Customize the copy, make Windows write it to the disk, close it, then open it again and check it; an ISO in the lab's ISO folder counts as finished, so it must survive a power cut
            [OzoISOPatch] $Patch = [OzoISOPatch]::new($Target)
            $Patch.Apply($Definition,$Menu,$Archive)
            $Target.Flush($true)
            $Target.Dispose()
            $Target = [System.IO.File]::Open($PartialPath,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::Read)
            $Patch.Stream = $Target
            $Patch.Verify($Definition,$Menu,$Archive)
        } Catch {
            # Failure; record it
            $this.Messages.Add(("Failed to customize a copy of " + $SourcePath + " with error " + $_))
            return $false
        } Finally {
            # Iterate over the streams; close each one that was opened
            ForEach ($Stream in @($Source,$Target)) {
                If ($null -ne $Stream) { $Stream.Dispose() }
            }
        }
        # Determine if a key was added
        If ($null -ne $PublicKey) {
            # Key was added; record its fingerprint
            $this.Messages.Add(("Added root's SSH key " + ($PublicKey.Fingerprints -join ", ")))
        }
        # Success; return true
        return $true
    }
}

# OzoISOPatch class; customizes an ISO in a stream, in place: adds an archive after its end, points an unused file at the archive and replaces the boot menu; it logs nothing, and throws on anything unexpected
Class OzoISOPatch {
    # PROPERTIES: Int32s
    [Int32] $BlockSize = 16777216
    # PROPERTIES: Int64s
    [Int64] $OriginalLength = 0
    # PROPERTIES: Streams
    [System.IO.Stream] $Stream = $null
    # PROPERTIES: PSCustomObject Lists
    [System.Collections.Generic.List[PSCustomObject]] $Writes = @()
    # METHODS: Constructor method
    OzoISOPatch([System.IO.Stream]$Stream) {
        # Set properties
        $this.Stream = $Stream
        $this.OriginalLength = $Stream.Length
    }
    # METHODS: CopyWithHash static method
    static [String] CopyWithHash([System.IO.Stream]$Source,[System.IO.Stream]$Target) {
        # Copy a stream and return the SHA-256 of what was copied
        [Byte[]] $Block = [System.Array]::CreateInstance([Byte],4194304)
        [Int32] $Count = 0
        $SHA256 = [System.Security.Cryptography.SHA256]::Create()
        # Try to copy and hash, and dispose of the hash in Finally
        Try {
            # Iterate over the blocks
            While (($Count = $Source.Read($Block,0,$Block.Length)) -gt 0) {
                $Target.Write($Block,0,$Count)
                $null = $SHA256.TransformBlock($Block,0,$Count,$null,0)
            }
            $null = $SHA256.TransformFinalBlock($Block,0,0)
            # Return the hash
            return [BitConverter]::ToString($SHA256.Hash).Replace("-","").ToLowerInvariant()
        } Finally {
            $SHA256.Dispose()
        }
    }
    # METHODS: NewArchive static method
    static [Byte[]] NewArchive([System.Collections.Specialized.OrderedDictionary]$Entries) {
        # Return a cpio archive in the newc format, which the Linux kernel unpacks, from the file names and their bytes
        $Archive = New-Object -TypeName System.IO.MemoryStream
        [Int32] $Inode = 0
        # Iterate over the files and the trailer that ends the archive
        ForEach ($Name in (@($Entries.Keys) + "TRAILER!!!")) {
            $Inode++
            [Byte[]] $Data = @()
            [Int32] $Mode = 0
            # Determine if this is a file rather than the trailer; a file is a regular one that root can write and everyone can read (octal 100644)
            If ($Entries.Contains($Name) -eq $true) {
                $Data = $Entries[$Name]
                $Mode = 0x81A4
            }
            # Write the header: the inode, mode, owner, group, links, time, size, four device numbers, the name's length with its ending zero, and an unused checksum
            [String] $Header = "070701"
            # Iterate over the header's fields; write each as 8 hexadecimal digits
            ForEach ($Field in @($Inode,$Mode,0,0,1,0,$Data.Length,0,0,0,0,($Name.Length + 1),0)) { $Header += $Field.ToString("X8") }
            [Byte[]] $HeaderBytes = [System.Text.Encoding]::ASCII.GetBytes($Header + $Name + "`0")
            # Write the header and then the data, each padded with zeros to 4 bytes
            ForEach ($Part in @($HeaderBytes,$Data)) {
                $Archive.Write($Part,0,$Part.Length)
                # Iterate until the length is a multiple of 4
                While ($Archive.Length % 4 -ne 0) { $Archive.WriteByte(0) }
            }
        }
        # Return
        return $Archive.ToArray()
    }
    # METHODS: Apply method
    [Void] Apply([Hashtable]$Definition,[Byte[]]$Menu,[Byte[]]$Archive) {
        # Find everything first, so nothing is written unless everything is as expected
        $this.Writes.Clear()
        [Hashtable] $Volumes = $this.GetVolumes()
        # Determine if the ISO is cut short
        If ($this.OriginalLength % 2048 -ne 0 -Or $this.OriginalLength -lt $Volumes.Primary.Sectors * 2048) { throw "the ISO is cut short" }
        # Find the boot menu and the file to point at the archive, in both directory trees
        $MenuRecords = $this.FindRecords($Volumes,$Definition.MenuPaths)
        $ArchiveRecords = $this.FindRecords($Volumes,$Definition.ArchivePaths)
        # Find every copy of the boot menu; one can be inside a boot image that no directory lists
        [Byte[]] $OldMenu = $this.ReadAt($MenuRecords.Primary.Offset,$MenuRecords.Primary.Size)
        [Int64[]] $MenuOffsets = $this.FindAll($OldMenu)
        # Determine if the number of copies isn't as expected, or the one in the directory isn't one of them
        If ($MenuOffsets.Count -ne $Definition.MenuCount) { throw ("the ISO has " + $MenuOffsets.Count + " copies of its boot menu instead of " + $Definition.MenuCount) }
        If ($MenuOffsets -notcontains $MenuRecords.Primary.Offset) { throw "the ISO's boot menu isn't where its directory says" }
        [Byte[]] $NewMenu = [OzoISOPatch]::PadMenu($Menu,$OldMenu.Length)
        # Iterate over the copies of the boot menu; replace each one
        ForEach ($MenuOffset in $MenuOffsets) { $this.WriteAt($MenuOffset,$NewMenu) }
        # Add the archive after the end of the ISO, padded with zeros to a whole sector
        [Int64] $ArchiveSector = $this.OriginalLength / 2048
        [Byte[]] $Padding = [System.Array]::CreateInstance([Byte],((2048 - ($Archive.Length % 2048)) % 2048))
        $null = $this.Stream.Seek(0,[System.IO.SeekOrigin]::End)
        $this.Stream.Write($Archive,0,$Archive.Length)
        $this.Stream.Write($Padding,0,$Padding.Length)
        # Iterate over the two directory trees; set the file's start and size, and the volume's size
        ForEach ($Tree in @("Primary","Joliet")) {
            $this.WriteAt(($ArchiveRecords[$Tree].RecordOffset + 2),[Byte[]]([OzoISOPatch]::NewBothEndian($ArchiveSector) + [OzoISOPatch]::NewBothEndian($Archive.Length)))
            $this.WriteAt(($Volumes[$Tree].Offset + 80),[OzoISOPatch]::NewBothEndian($this.Stream.Length / 2048))
        }
        $this.Stream.Flush()
    }
    # METHODS: Verify method
    [Void] Verify([Hashtable]$Definition,[Byte[]]$Menu,[Byte[]]$Archive) {
        # Determine if anything but the recorded places differs from the source ISO: with their original bytes put back, the ISO must have the pinned hash
        If ($this.GetOriginalHash() -ne $Definition.SHA256) { throw "the customized ISO differs from the original in an unexpected place" }
        # Find everything again
        [Hashtable] $Volumes = $this.GetVolumes()
        $MenuRecords = $this.FindRecords($Volumes,$Definition.MenuPaths)
        $ArchiveRecords = $this.FindRecords($Volumes,$Definition.ArchivePaths)
        # Determine if the ISO's length or its volume sizes are wrong
        [Int64] $Expected = $this.OriginalLength + $Archive.Length + ((2048 - ($Archive.Length % 2048)) % 2048)
        If ($this.Stream.Length -ne $Expected -Or $Volumes.Primary.Sectors * 2048 -ne $Expected -Or $Volumes.Joliet.Sectors * 2048 -ne $Expected) { throw "the customized ISO has the wrong size" }
        # Determine if the archive is wrong
        If ($ArchiveRecords.Primary.Offset -ne $this.OriginalLength -Or $ArchiveRecords.Primary.Size -ne $Archive.Length -Or [OzoISOPatch]::TestEqual($this.ReadAt($ArchiveRecords.Primary.Offset,$ArchiveRecords.Primary.Size),$Archive) -eq $false) { throw "the customized ISO's archive is wrong" }
        # Determine if the boot menu is wrong, where the directory says it is or in number
        [Byte[]] $NewMenu = [OzoISOPatch]::PadMenu($Menu,$MenuRecords.Primary.Size)
        If ([OzoISOPatch]::TestEqual($this.ReadAt($MenuRecords.Primary.Offset,$MenuRecords.Primary.Size),$NewMenu) -eq $false -Or $this.FindAll($NewMenu).Count -ne $Definition.MenuCount) { throw "the customized ISO's boot menu is wrong" }
    }
    # METHODS: GetOriginalHash method
    [String] GetOriginalHash() {
        # Return the SHA-256 of the ISO as it was: its original length, with the original bytes of each write put back in memory
        [Byte[]] $Block = [System.Array]::CreateInstance([Byte],$this.BlockSize)
        $SHA256 = [System.Security.Cryptography.SHA256]::Create()
        # Try to hash, and dispose of the hash in Finally
        Try {
            # Iterate over the blocks
            For ([Int64] $Offset = 0; $Offset -lt $this.OriginalLength; $Offset += $Block.Length) {
                [Int32] $Count = [Math]::Min([Int64]$Block.Length,$this.OriginalLength - $Offset)
                $this.ReadInto($Offset,$Block,$Count)
                # Iterate over the writes; put back the original bytes of each that falls in this block, in part or whole
                ForEach ($Write in $this.Writes) {
                    [Int64] $From = [Math]::Max([Int64]$Write.Offset,$Offset)
                    [Int64] $To = [Math]::Min([Int64]$Write.Offset + $Write.Original.Length,$Offset + $Count)
                    If ($From -lt $To) { [Array]::Copy($Write.Original,$From - $Write.Offset,$Block,$From - $Offset,$To - $From) }
                }
                $null = $SHA256.TransformBlock($Block,0,$Count,$null,0)
            }
            $null = $SHA256.TransformFinalBlock($Block,0,0)
            # Return the hash
            return [BitConverter]::ToString($SHA256.Hash).Replace("-","").ToLowerInvariant()
        } Finally {
            $SHA256.Dispose()
        }
    }
    # METHODS: GetVolumes method
    [Hashtable] GetVolumes() {
        # Return the primary and Joliet volumes; their descriptors are a list that starts at sector 16 and ends with type 255
        [Hashtable] $Volumes = @{}
        [Int32] $Type = 0
        # Iterate over the descriptors
        For ([Int32] $Sector = 16; $Type -ne 255; $Sector++) {
            [Byte[]] $Descriptor = $this.ReadAt(2048 * $Sector,2048)
            # Determine if this isn't a volume descriptor
            If ([System.Text.Encoding]::ASCII.GetString($Descriptor,1,5) -cne "CD001") { throw "the file isn't an ISO" }
            $Type = $Descriptor[0]
            [String] $Tree = ""
            # Determine if it is the primary one, or a supplementary one with one of Joliet's three escape sequences
            If ($Type -eq 1) {
                # Descriptor is the primary one
                $Tree = "Primary"
            } ElseIf ($Type -eq 2 -And $Descriptor[88] -eq 0x25 -And $Descriptor[89] -eq 0x2F -And @(0x40,0x43,0x45) -contains $Descriptor[90]) {
                # Descriptor is Joliet's
                $Tree = "Joliet"
            }
            # Determine if it is either
            If ([String]::IsNullOrEmpty($Tree) -eq $false) {
                # It is; determine if it is the second of its kind, or its sectors aren't 2,048 bytes
                If ($Volumes.ContainsKey($Tree) -eq $true -Or [BitConverter]::ToUInt16($Descriptor,128) -ne 2048) { throw "the ISO's volume descriptors aren't as expected" }
                $Volumes[$Tree] = [PSCustomObject]@{
                    Offset     = [Int64]2048 * $Sector
                    Sectors    = [OzoISOPatch]::ReadBothEndian($Descriptor,80)
                    RootOffset = [OzoISOPatch]::ReadBothEndian($Descriptor,158) * 2048
                    RootSize   = [OzoISOPatch]::ReadBothEndian($Descriptor,166)
                }
            }
        }
        # Determine if either is missing
        If ($Volumes.Count -ne 2) { throw "the ISO doesn't have both a primary and a Joliet directory tree" }
        # Return
        return $Volumes
    }
    # METHODS: FindRecords method
    [Hashtable] FindRecords([Hashtable]$Volumes,[Hashtable]$Paths) {
        # Return a file's record in each directory tree
        [Hashtable] $Records = @{
            Primary = $this.FindRecord($Volumes.Primary,$Paths.Primary,[System.Text.Encoding]::ASCII)
            Joliet  = $this.FindRecord($Volumes.Joliet,$Paths.Joliet,[System.Text.Encoding]::BigEndianUnicode)
        }
        # Determine if the two lead to different places
        If ($Records.Primary.Offset -ne $Records.Joliet.Offset -Or $Records.Primary.Size -ne $Records.Joliet.Size) { throw ("the ISO's two directory trees disagree about " + ($Paths.Joliet -join "/")) }
        # Return
        return $Records
    }
    # METHODS: FindRecord method
    [PSCustomObject] FindRecord([PSCustomObject]$Volume,[String[]]$Path,[System.Text.Encoding]$Encoding) {
        # Return where a file's directory record is, and the offset and size that the record gives for the file, following the path down from the root folder
        [Int64] $RecordOffset = 0
        [Int64] $Offset = $Volume.RootOffset
        [Int64] $Size = $Volume.RootSize
        # Iterate over the path's folders and file
        For ([Int32] $Index = 0; $Index -lt $Path.Count; $Index++) {
            # Determine if the folder's size isn't believable
            If ($Size -le 0 -Or $Size % 2048 -ne 0 -Or $Size -gt 1048576) { throw ("the ISO's folder that holds " + $Path[$Index] + " has an unexpected size") }
            [Byte[]] $Folder = $this.ReadAt($Offset,$Size)
            [Int32] $Found = -1
            [Int32] $Position = 0
            # Iterate over the folder's records
            While ($Position -lt $Folder.Length) {
                [Int32] $Length = $Folder[$Position]
                # Determine if there are no more records in this sector; a record never crosses into the next sector, so go there
                If ($Length -eq 0) {
                    $Position += 2048 - ($Position % 2048)
                    continue
                }
                # Determine if the record is damaged
                If ($Length -lt 34 -Or ($Position % 2048) + $Length -gt 2048 -Or 33 + $Folder[$Position + 32] -gt $Length) { throw ("the ISO's folder that holds " + $Path[$Index] + " is damaged") }
                # Determine if the record is the one wanted
                If ($Encoding.GetString($Folder,$Position + 33,$Folder[$Position + 32]) -ceq $Path[$Index]) {
                    # Record is the one wanted; determine if it is the second
                    If ($Found -ge 0) { throw ("the ISO lists " + ($Path -join "/") + " twice") }
                    $Found = $Position
                }
                $Position += $Length
            }
            # Determine if the record is missing
            If ($Found -lt 0) { throw ("the ISO doesn't have " + ($Path -join "/")) }
            # Determine if the record is of the wrong kind: a file among the folders or a folder at the end, or a file in several pieces or with extended attributes
            [Boolean] $IsFolder = (($Folder[$Found + 25] -band 2) -ne 0)
            If ($IsFolder -ne ($Index -lt $Path.Count - 1) -Or ($Folder[$Found + 25] -band 0x80) -ne 0 -Or $Folder[$Found + 1] -ne 0) { throw ("the ISO's record of " + ($Path -join "/") + " isn't as expected") }
            # Follow the record
            $RecordOffset = $Offset + $Found
            $Offset = [OzoISOPatch]::ReadBothEndian($Folder,$Found + 2) * 2048
            $Size = [OzoISOPatch]::ReadBothEndian($Folder,$Found + 10)
        }
        # Return
        return [PSCustomObject]@{ RecordOffset = $RecordOffset; Offset = $Offset; Size = $Size }
    }
    # METHODS: FindAll method
    [Int64[]] FindAll([Byte[]]$Pattern) {
        # Return the offset of every copy of the pattern; each block becomes a string of one character per byte, which IndexOf searches far faster than a loop in PowerShell would
        [System.Collections.Generic.List[Int64]] $Offsets = @()
        # Determine if the pattern is empty or too long to search for
        If ($Pattern.Length -eq 0 -Or $Pattern.Length -gt $this.BlockSize) { throw "the ISO's boot menu has an unexpected size" }
        [System.Text.Encoding] $Latin1 = [System.Text.Encoding]::GetEncoding(28591)
        [String] $Wanted = $Latin1.GetString($Pattern)
        [Byte[]] $Block = [System.Array]::CreateInstance([Byte],$this.BlockSize)
        [Int64] $Offset = 0
        # Iterate over the blocks, which overlap by one byte less than the pattern, so a copy across two blocks is found once
        While ($Offset + $Pattern.Length -le $this.Stream.Length) {
            [Int32] $Count = [Math]::Min([Int64]$Block.Length,$this.Stream.Length - $Offset)
            $this.ReadInto($Offset,$Block,$Count)
            [String] $Text = $Latin1.GetString($Block,0,$Count)
            [Int32] $Index = $Text.IndexOf($Wanted,[StringComparison]::Ordinal)
            # Iterate over the copies in this block
            While ($Index -ge 0) {
                $Offsets.Add($Offset + $Index)
                $Index = $Text.IndexOf($Wanted,$Index + 1,[StringComparison]::Ordinal)
            }
            # Go to the next block
            $Offset += $Count - $Pattern.Length + 1
        }
        # Return
        return $Offsets.ToArray()
    }
    # METHODS: ReadAt method
    [Byte[]] ReadAt([Int64]$Offset,[Int64]$Count) {
        # Return bytes from the ISO
        # Determine if the bytes run past either end of the ISO
        If ($Offset -lt 0 -Or $Count -lt 0 -Or $Offset + $Count -gt $this.Stream.Length) { throw "the ISO is cut short" }
        [Byte[]] $Bytes = [System.Array]::CreateInstance([Byte],$Count)
        $this.ReadInto($Offset,$Bytes,$Count)
        return $Bytes
    }
    # METHODS: ReadInto method
    [Void] ReadInto([Int64]$Offset,[Byte[]]$Bytes,[Int32]$Count) {
        # Fill a byte array from the ISO; one read may return less than it was asked for
        $this.Stream.Position = $Offset
        [Int32] $Done = 0
        # Iterate until every byte is read
        While ($Done -lt $Count) {
            [Int32] $Read = $this.Stream.Read($Bytes,$Done,$Count - $Done)
            # Determine if the ISO ends early
            If ($Read -le 0) { throw "the ISO is cut short" }
            $Done += $Read
        }
    }
    # METHODS: WriteAt method
    [Void] WriteAt([Int64]$Offset,[Byte[]]$Bytes) {
        # Overwrite bytes inside the original ISO, recording what they were
        # Determine if the bytes run past the end of the original ISO
        If ($Offset + $Bytes.Length -gt $this.OriginalLength) { throw "the ISO is cut short" }
        $this.Writes.Add([PSCustomObject]@{ Offset = $Offset; Original = $this.ReadAt($Offset,$Bytes.Length) })
        $this.Stream.Position = $Offset
        $this.Stream.Write($Bytes,0,$Bytes.Length)
    }
    # METHODS: PadMenu static method
    static [Byte[]] PadMenu([Byte[]]$Menu,[Int64]$Length) {
        # Return the menu, padded at its end with newlines to the length of the one it replaces
        # Determine if the menu is too long
        If ($Menu.Length -gt $Length) { throw "the new boot menu is longer than the one it replaces" }
        [Byte[]] $Padded = [System.Text.Encoding]::ASCII.GetBytes([String]::new([Char]10,[Int32]$Length))
        [Array]::Copy($Menu,$Padded,$Menu.Length)
        # Return
        return $Padded
    }
    # METHODS: ReadBothEndian static method
    static [Int64] ReadBothEndian([Byte[]]$Bytes,[Int32]$Index) {
        # Return a number that an ISO stores twice: least significant byte first, then most significant byte first
        [Byte[]] $Number = $Bytes[$Index..($Index + 7)]
        [Byte[]] $Reversed = $Number[7..4]
        # Determine if the two differ
        If ([BitConverter]::ToUInt32($Number,0) -ne [BitConverter]::ToUInt32($Reversed,0)) { throw "the ISO is damaged" }
        # Return
        return [Int64][BitConverter]::ToUInt32($Number,0)
    }
    # METHODS: NewBothEndian static method
    static [Byte[]] NewBothEndian([Int64]$Number) {
        # Return the 8 bytes that an ISO stores a number as
        [Byte[]] $Bytes = [BitConverter]::GetBytes([UInt32]$Number)
        # Return
        return [Byte[]]($Bytes + $Bytes[3..0])
    }
    # METHODS: TestEqual static method
    static [Boolean] TestEqual([Byte[]]$First,[Byte[]]$Second) {
        # Return whether two byte arrays are the same
        [System.Text.Encoding] $Latin1 = [System.Text.Encoding]::GetEncoding(28591)
        return [String]::Equals($Latin1.GetString($First),$Latin1.GetString($Second),[StringComparison]::Ordinal)
    }
}

# OzoPublicKey class; checks the bytes of an OpenSSH public key file and rebuilds each key from its type and data alone, so nothing else in the file can reach an ISO; it throws InvalidDataException with a line number and a fixed reason, never the file's content, and passes no content to a cmdlet, because module logging would write it to the event log
Class OzoPublicKey {
    # PROPERTIES: Lists
    [System.Collections.Generic.List[String]] $Fingerprints = @()
    [System.Collections.Generic.List[String]] $Lines        = @()
    [System.Collections.Generic.List[String]] $Warnings     = @()
    # METHODS: Constructor method
    OzoPublicKey([Byte[]]$Bytes) {
        # Determine if the file is too long
        If ($Bytes.Length -gt 16384) { [OzoPublicKey]::Refuse("it is longer than 16 KB, so it isn't a public key file") }
        # Determine if the file is UTF-16, as Windows PowerShell 5.1 writes; otherwise read one character per byte, since the parts that are used must be ASCII
        [String] $Text = ""
        If ($Bytes.Length -ge 2 -And $Bytes[0] -eq 0xFF -And $Bytes[1] -eq 0xFE) {
            # File is UTF-16; read it without its byte-order mark
            $Text = [System.Text.Encoding]::Unicode.GetString($Bytes,2,$Bytes.Length - 2)
        } ElseIf ($Bytes.Length -ge 3 -And $Bytes[0] -eq 0xEF -And $Bytes[1] -eq 0xBB -And $Bytes[2] -eq 0xBF) {
            # File is UTF-8 with a byte-order mark; leave the mark out
            $Text = [System.Text.Encoding]::GetEncoding(28591).GetString($Bytes,3,$Bytes.Length - 3)
        } Else {
            # File has no byte-order mark; read all of it
            $Text = [System.Text.Encoding]::GetEncoding(28591).GetString($Bytes)
        }
        # Iterate over the lines, which can end with LF, CRLF or CR
        [Int32] $Number = 0
        ForEach ($Line in [System.Text.RegularExpressions.Regex]::Split($Text,"\r\n|\r|\n")) {
            $Number++
            # Determine if the line is blank or a comment
            If ($Line -match '^[ \t]*(#|\z)') { continue }
            # Line isn't blank or a comment; add its key
            $this.AddKey($Line,("line " + $Number))
        }
        # Determine if there are no keys
        If ($this.Lines.Count -eq 0) { [OzoPublicKey]::Refuse("it has no public key in it") }
    }
    # METHODS: Constructor method for several key files
    OzoPublicKey([OzoPublicKey[]]$Keys) {
        # Iterate over the key files, each already checked; keep each key once, and leave each file's warnings with that file
        ForEach ($Key in $Keys) {
            # Iterate over this file's keys; equal lines are equal keys, since each holds only the type, standard base64 and the same comment
            For ([Int32] $Index = 0; $Index -lt $Key.Lines.Count; $Index++) {
                # Determine if the key isn't already in the set
                If ($this.Lines.Contains($Key.Lines[$Index]) -eq $false) {
                    # Key is new; add it and its fingerprint
                    $this.Lines.Add($Key.Lines[$Index])
                    $this.Fingerprints.Add($Key.Fingerprints[$Index])
                }
            }
        }
        # Determine if there are no keys
        If ($this.Lines.Count -eq 0) { [OzoPublicKey]::Refuse("they have no public key in them") }
        # Determine if there are more than the 10 keys allowed
        If ($this.Lines.Count -gt 10) { [OzoPublicKey]::Refuse(("together they have " + $this.Lines.Count + " different keys, more than the 10 allowed")) }
    }
    # METHODS: Merge static method
    static [OzoPublicKey] Merge([OzoPublicKey[]]$Keys) {
        # Determine if there is one key file; return its keys as they are, as before several files were allowed
        If ($Keys.Count -eq 1) { return $Keys[0] }
        # Return the keys of all the files, each key once
        return [OzoPublicKey]::new($Keys)
    }
    # METHODS: GetBytes method
    [Byte[]] GetBytes() {
        # Return the key file for the ISO: exactly one line per key, each ending in a newline, because the installers count the lines and one joins the file to others
        return [System.Text.Encoding]::ASCII.GetBytes(($this.Lines -join "`n") + "`n")
    }
    # METHODS: AddKey method
    Hidden [Void] AddKey([String]$Line,[String]$Where) {
        # Determine if the line doesn't start with a supported type and its data, which a comment can follow
        If ($Line -cnotmatch '^[ \t]*(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(?:256|384|521))[ \t]+([A-Za-z0-9+/]+={0,2})(?:[ \t].*)?\z') {
            # Line isn't a key this script accepts; refuse it
            [OzoPublicKey]::Refuse(($Where + " " + [OzoPublicKey]::GetReason($Line)))
        }
        [String] $Type = $Matches[1]
        [String] $Encoded = $Matches[2]
        # Try to decode the data from base64
        [Byte[]] $Data = @()
        Try {
            $Data = [Convert]::FromBase64String($Encoded)
        } Catch {
            # Failure; refuse it
            [OzoPublicKey]::Refuse(($Where + " is damaged"))
        }
        # Determine if the data isn't in base64's one standard form
        If ([Convert]::ToBase64String($Data) -cne $Encoded) { [OzoPublicKey]::Refuse(($Where + " is damaged")) }
        # Determine if there are too many keys
        If ($this.Lines.Count -ge 10) { [OzoPublicKey]::Refuse("it has more than 10 keys") }
        # Read the data's fields; the first repeats the type, and nothing may be left over
        [System.Collections.Generic.List[Byte[]]] $Fields = [OzoPublicKey]::ReadFields($Data,$Where)
        [String] $InnerType = [System.Text.Encoding]::ASCII.GetString($Fields[0])
        [Int32] $FieldCount = 2
        # Determine if the type isn't Ed25519, whose data has one field fewer
        If ($Type -cne "ssh-ed25519") { $FieldCount = 3 }
        # Determine if the types differ, or a field is missing or left over
        If ($InnerType -cne $Type -Or $Fields.Count -ne $FieldCount) { [OzoPublicKey]::Refuse(($Where + " is damaged")) }
        # Determine if the key's own fields are wrong for its type
        [Boolean] $Valid = $false
        If ($Type -ceq "ssh-ed25519") {
            # Ed25519: 32 bytes
            $Valid = ($Fields[1].Length -eq 32)
        } ElseIf ($Type -ceq "ssh-rsa") {
            # RSA: the exponent and the modulus, both odd
            [Int32] $ExponentBits = [OzoPublicKey]::GetBits($Fields[1])
            [Int32] $Bits = [OzoPublicKey]::GetBits($Fields[2])
            $Valid = ($ExponentBits -ge 2 -And $ExponentBits -le 64 -And $Bits -gt 0 -And ($Fields[1][-1] -band 1) -eq 1 -And ($Fields[2][-1] -band 1) -eq 1)
            # Determine if the key is too short or too long
            If ($Valid -eq $true -And ($Bits -lt 2048 -Or $Bits -gt 16384)) { [OzoPublicKey]::Refuse(($Where + " is an RSA key of " + $Bits + " bits; use one of 3072 to 16384 bits, or an Ed25519 key")) }
            # Determine if the key is shorter than is recommended
            If ($Valid -eq $true -And $Bits -lt 3072) { $this.Warnings.Add(($Where + " is an RSA key of " + $Bits + " bits, which is shorter than the 3072 bits recommended today")) }
        } Else {
            # ECDSA: the curve's name, then an uncompressed point: 4 and two numbers of the curve's length
            [String] $Curve = $Type.Substring(11)
            [Int32] $PointLength = @{ nistp256 = 65; nistp384 = 97; nistp521 = 133 }[$Curve]
            $Valid = ([System.Text.Encoding]::ASCII.GetString($Fields[1]) -ceq $Curve -And $Fields[2].Length -eq $PointLength -And $Fields[2][0] -eq 4)
        }
        # Determine if the key isn't valid
        If ($Valid -eq $false) { [OzoPublicKey]::Refuse(($Where + " is damaged")) }
        # Key is valid; keep its type and data with a comment of this script's own, and its fingerprint as ssh-keygen shows it
        $this.Lines.Add(($Type + " " + $Encoded + " ozo-lab-operator"))
        $SHA256 = [System.Security.Cryptography.SHA256]::Create()
        $this.Fingerprints.Add(("SHA256:" + [Convert]::ToBase64String($SHA256.ComputeHash($Data)).TrimEnd("=")))
        $SHA256.Dispose()
    }
    # METHODS: ReadFields static method
    static [System.Collections.Generic.List[Byte[]]] ReadFields([Byte[]]$Data,[String]$Where) {
        # Return the fields of a key's data, each of which follows its own length in 4 bytes
        [System.Collections.Generic.List[Byte[]]] $Fields = [System.Collections.Generic.List[Byte[]]]::new()
        [Int64] $Position = 0
        # Iterate over the fields
        While ($Position -lt $Data.Length) {
            # Determine if the length runs past the end
            If ($Position + 4 -gt $Data.Length) { [OzoPublicKey]::Refuse(($Where + " is damaged")) }
            [Byte[]] $Length = $Data[($Position + 3)..$Position]
            [Int64] $Count = [BitConverter]::ToUInt32($Length,0)
            $Position += 4
            # Determine if the field is empty or runs past the end
            If ($Count -eq 0 -Or $Position + $Count -gt $Data.Length) { [OzoPublicKey]::Refuse(($Where + " is damaged")) }
            # Copy the field
            [Byte[]] $Field = [System.Array]::CreateInstance([Byte],$Count)
            [Array]::Copy($Data,$Position,$Field,0,$Count)
            $Fields.Add($Field)
            $Position += $Count
        }
        # Determine if there are none
        If ($Fields.Count -eq 0) { [OzoPublicKey]::Refuse(($Where + " is damaged")) }
        # Return
        return $Fields
    }
    # METHODS: GetBits static method
    static [Int32] GetBits([Byte[]]$Number) {
        # Return the number of bits in a positive number stored in the fewest bytes, or 0 if it isn't one
        [Int32] $First = 0
        # Determine if the number is negative; then it isn't positive
        If (($Number[0] -band 0x80) -ne 0) { return 0 }
        # Determine if it starts with a zero byte, which is allowed only to keep the number positive
        If ($Number[0] -eq 0) {
            # Determine if it is the only byte, or isn't needed
            If ($Number.Length -eq 1 -Or ($Number[1] -band 0x80) -eq 0) { return 0 }
            $First = 1
        }
        [Int32] $Bits = ($Number.Length - $First) * 8
        # Iterate over the leading zero bits; don't count them
        For ([Int32] $Mask = 0x80; ($Number[$First] -band $Mask) -eq 0; $Mask = $Mask -shr 1) { $Bits-- }
        # Return
        return $Bits
    }
    # METHODS: GetReason static method
    static [String] GetReason([String]$Line) {
        # Return a fixed reason that a line isn't accepted, without any of its content
        # Determine if the line matches a common mistake; return that reason
        If ($Line -match 'PRIVATE KEY|PuTTY-User-Key-File') { return "starts a private key; give the public key instead, whose file name usually ends in .pub" }
        If ($Line -match '^[ \t]*sk-') { return "is a hardware security key (FIDO), which the lab doesn't support" }
        If ($Line -match '-cert-v01@openssh\.com') { return "is a certificate; give the public key instead" }
        If ($Line -match '^[ \t]*ssh-dss') { return "is a DSA key, which Linux no longer accepts; use an Ed25519 key" }
        If ($Line -cmatch '(ssh-(ed25519|rsa)|ecdsa-sha2-nistp\d+)[ \t]+AAAA') { return "has options before the key; remove them" }
        # Line matches none of them; return a general reason
        return "isn't an OpenSSH public key of type Ed25519, ECDSA or RSA"
    }
    # METHODS: Refuse static method
    static [Void] Refuse([String]$Reason) {
        # Throw an exception whose message is safe to show
        throw (New-Object -TypeName System.IO.InvalidDataException -ArgumentList $Reason)
    }
}

# MAIN
# Determine if the script was run rather than dot-sourced; the tests dot-source it to load the classes without building anything
If ($MyInvocation.InvocationName -ne ".") {
    # Try to create a Main object, and exit with 1 if any ISO was not built, or 0 otherwise
    Try {
        $ozoMain = [Main]::new($LabPath,$PSBoundParameters.ContainsKey("LabPath"),$AD.IsPresent,$Linux.IsPresent,$PublicKeyPath,$PSBoundParameters.ContainsKey("PublicKeyPath"),$PSCmdlet)
    } Catch {
        # Failure; report it and end with exit code 1, because an exception that isn't caught here can end the script with 0
        $global:LASTEXITCODE = 1
        $PSCmdlet.ThrowTerminatingError($_)
    }
    # Exit with the Main object's exit code
    exit $ozoMain.ExitCode
}
