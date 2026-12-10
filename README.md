# OZO AD Lab Customize ISOs

## Description
This script builds the two custom installer ISOs for the One Zero One (OZO) Active Directory lab, a disposable Windows domain on Hyper-V for learning and testing:

- `OZO-AD-Lab-Server.iso`, which installs the domain controller;
- `OZO-AD-Lab-Client.iso`, which installs a Windows 11 client.

Each ISO carries the lab's answer file and build scripts, so the VM it boots installs and configures itself without anyone at the keyboard. The [OZO Lab series](https://onezeroone.dev/ozo-lab-part-i-introduction/) explains the lab step by step; this script automates [Part II: Customize the Installer ISOs](https://onezeroone.dev/ozo-lab-part-ii-customize-the-installer-isos/).

### Where this script fits
Building the lab has two roles, which can be different people on different computers:

- **The customization operator** builds the two custom ISOs once. This script is that person's last step.
- **The installation operator** takes the two ISOs and builds the lab VMs from them. Any number of people can start there.

So the customization operator:

1. runs `ozo-lab-implement-prerequisites -Customization`, which installs the Windows Assessment and Deployment Kit (ADK) Deployment Tools, extracts the OZO Lab release to `C:\ozo-lab` and downloads the Windows evaluation ISOs;
2. runs this script, which builds the two custom ISOs and saves them in the *Downloads* folder;
3. hands the two ISOs to whoever installs the lab (see [Hand over the custom ISOs](#hand-over-the-custom-isos)).

The installation operator then runs `ozo-lab-implement-prerequisites -Installation` and `ozo-lab-create-vms -AD`, and starts the VMs.

## Prerequisites
- A Windows computer prepared with `ozo-lab-implement-prerequisites -Customization`, as described in [OZO Lab Part II: Customization Prerequisites](https://onezeroone.dev/ozo-lab-part-ii-customization-prerequisites/). That gives you:
  - the Windows ADK Deployment Tools, which include `oscdimg.exe`;
  - the lab folder, `C:\ozo-lab`, with the OZO Lab release in it and an empty `Mount` folder that only administrators can open;
  - the Windows evaluation ISOs, `microsoft-windows-client-evaluation.iso` and `microsoft-windows-server-evaluation.iso`, in its `ISO` folder.
- Windows PowerShell 5.1 or PowerShell 7, run as Administrator.
- The [OZOLogger](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module) module, version 1.1.0 or later.
- Space on the drive with the lab folder for a copy of each evaluation ISO's contents and the two new ISOs: several gigabytes.

A lab folder from an earlier version of the lab, `C:\ozo-ad-lab`, still works: if `C:\ozo-lab` doesn't exist, the script uses it.

## Installation
This script is published to the [PowerShell Gallery](https://learn.microsoft.com/powershell/gallery/overview). In an Administrator PowerShell session, run:

```powershell
Install-Module -Name OZOLogger
Install-Script -Name ozo-ad-lab-customize-isos
```

## Syntax
```powershell
ozo-ad-lab-customize-isos
    [-OZOADLabDir <String>]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Parameters
|Parameter|Description|Default|
|---------|-----------|-------|
|`OZOADLabDir`|Specifies the lab folder that `ozo-lab-implement-prerequisites -Customization` creates. The alias is `OZOLabDir`. A folder you give is used exactly, without the fallback to `C:\ozo-ad-lab`.|`$Env:SystemDrive\ozo-lab`, or `$Env:SystemDrive\ozo-ad-lab` if only that folder exists|
|`WhatIf`|Shows which ISOs the script would build, without building anything.|Off|
|`Confirm`|Prompts you for confirmation before building each ISO.|Off|

## Examples
### Example 1: Build both ISOs
```powershell
ozo-ad-lab-customize-isos
```

This command builds both custom ISOs from the lab folder `C:\ozo-lab`, and saves them in your *Downloads* folder.

### Example 2: Use a lab folder somewhere else
```powershell
ozo-ad-lab-customize-isos -OZOADLabDir "D:\ozo-lab"
```

This command builds both custom ISOs from the lab folder `D:\ozo-lab`.

### Example 3: See what would be built
```powershell
ozo-ad-lab-customize-isos -WhatIf
```

This command shows which ISOs the script would build, without building anything.

## What the script does
For each ISO, client first and then server, the script:

1. checks that `oscdimg.exe`, the evaluation ISO, the build folder (`Builds\Windows Client` or `Builds\Windows Server` in the lab folder) and the lab's `Mount` folder exist, and that the custom ISO doesn't exist yet, in your *Downloads* folder or in the lab's `ISO` folder;
2. copies the build folder, with the lab's answer file (`Autounattend.xml`) and the `OZO AD Lab` folder of build scripts, into a new staging folder that only administrators can change (`Mount\OZO-AD-Lab-Client.staging`), with `robocopy`, without following junctions or symbolic links; it never writes, moves or deletes anything in the build folder, which the operator can edit without elevating;
3. mounts the evaluation ISO without a drive letter, at a folder in `Mount` named after it (for example `C:\ozo-lab\Mount\microsoft-windows-client-evaluation`), and copies its contents into the staging folder; on a name clash, the ISO's file wins;
4. removes that mount point and its folder, and dismounts the evaluation ISO;
5. keeps only the Windows edition that the lab uses: index 1 of the client evaluation ISO and index 2 of the server evaluation ISO;
6. creates the custom ISO with `oscdimg.exe`, in the lab's `ISO` folder;
7. unblocks the custom ISO and, while it is still in the lab's `ISO` folder, gives it its own permissions: full control for the account signed in to the desktop, Administrators and SYSTEM, with nothing inherited;
8. moves the custom ISO to that account's *Downloads* folder, which may not be the *Downloads* folder of the elevated account running the script;
9. removes the staging folder, also after a failure.

The staging folder is in `Mount`, so it's on the same drive as the lab and moving the WIM and the ISO out of it is quick. It needs no more space than earlier versions, which copied the evaluation ISO into the build folder and left it there. The operator can change the build folders, and could even replace one with a junction, so the script refuses a build folder that is, or holds, a junction or symbolic link, and checks the staging copy for them again. A staging folder left by an interrupted run is removed first. The script never changes the custom ISO's permissions after the move, and it refuses to save the ISO if the *Downloads* folder, or any folder above it, is a junction or symbolic link. If accounts other than administrators and the operator can change the lab folder, as they can an older `C:\ozo-ad-lab`, the script warns, but still builds.

The script finds the account signed in to the desktop from the account that File Explorer runs as; only Windows' own `explorer.exe`, in the Windows folder, counts. If File Explorer runs as more than one account in this session, the script can't tell whose *Downloads* folder to use, so it builds nothing, names the accounts and exits with `1`. Close the File Explorer windows of every account but yours, or sign out and back in, and run the script again.

If the custom ISO already exists, the script skips it and says so. A custom ISO already in your *Downloads* folder is unblocked first; if that fails, the script reports the failure instead of skipping it. If any other check fails, that ISO isn't built, and the script says why. If a step fails, the script stops building that ISO and says which step failed. The mount point is always removed and the evaluation ISO always dismounted, even after a failure.

The evaluation ISOs are mounted in `Mount` rather than to drive letters on purpose: a drive letter appears in File Explorer, and a window opened on it keeps the ISO in use, so it can't be dismounted. `Mount` keeps the lab folder's administrators-only permissions. If an earlier run was interrupted (for example by a restart), the script removes the mount point it left in `Mount`, and dismounts an evaluation ISO that is still mounted, before it mounts the ISO again; it says so in its messages. It refuses to use a folder in `Mount` that has files in it, and asks you to remove it. If `Mount` is missing, run `ozo-lab-implement-prerequisites -Customization` again, which creates it. The script never deletes a file it didn't create: if a Windows image (`sources\install.wim`) is left in the build folder from an earlier, interrupted run, the script stops rather than add to it, and asks you to remove it.

The script writes its messages through OZOLogger, and ends with one of these exit codes:

|Exit code|Meaning|
|---------|-------|
|`0`|Every ISO was built or skipped because it already existed. With `-WhatIf`, or when you decline both confirmations, nothing is built and the exit code is `0`.|
|`1`|At least one ISO that didn't exist yet couldn't be built, or an existing one in your *Downloads* folder couldn't be unblocked. The messages say why.|

Running the script again after a successful run unblocks the two ISOs in your *Downloads* folder, skips both and exits with `0`. To build an ISO again, move or delete it from your *Downloads* folder and from the lab's `ISO` folder first.

## Hand over the custom ISOs
When the script finishes, your *Downloads* folder holds:

- `OZO-AD-Lab-Client.iso`
- `OZO-AD-Lab-Server.iso`

These two files are the hand-over. Give them to whoever installs the lab, or keep them if you'll install it yourself. The installation operator needs nothing else from you: not the ADK, not the lab folder and not the evaluation ISOs. They put the two ISOs in their own *Downloads* folder and continue with [OZO Lab Part III: Installation Prerequisites](https://onezeroone.dev/ozo-lab-part-iii-installation-prerequisites/).

Three things to tell them:

- **The ISOs erase the first disk of the computer they boot, without asking.** Boot them only in the lab VMs that `ozo-lab-create-vms -AD` creates, never on a physical computer.
- **Each VM shows "Press any key to boot from CD or DVD" the first time it starts.** Press a key in the VM's console window, or the VM won't start the installation.
- **The ISOs accept Microsoft's licence terms on their behalf.** Windows Setup doesn't show the terms, so by installing the VMs, they accept them. The [OZO Lab README](https://github.com/onezeroone-dev/OZO-Lab#license) says what the terms cover and how to read them.

The custom ISOs contain Microsoft's evaluation software, so Microsoft's licence terms for it apply. Hand them only to people building the lab for the same organisation as you; anyone else should download the evaluation ISOs and build their own. Don't publish them.

## Reporting security problems
To report a security problem in this script, see [SECURITY.md](SECURITY.md).

## Running the tests
The unit tests are in the `Tests\Unit` folder and use [Pester](https://pester.dev) 5.5 or later. They replace the disk image, Windows image and file commands, oscdimg, mountvol and OZOLogger with test doubles, so they don't need the ADK or any ISO, and they never mount or build anything. They must not be run in an elevated session, and the test script refuses to run in one. From the repository root, in a session that isn't elevated, run them in both PowerShell 7 and Windows PowerShell 5.1:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
```

The test script exits with `0` only when the whole run passed. Otherwise it exits with the number of failed tests, test files and setup blocks (at least `1`), so a test file that fails to load also fails the run. It writes a warning for each skipped test; skipped tests don't change the exit code. In an elevated session, it refuses to run and exits with `1`. Add `-Output Detailed` to list every test. To install Pester, run `Install-Module -Name Pester -Scope CurrentUser -Force -SkipPublisherCheck`; `-Force` installs it beside the Pester 3.4.0 that ships with Windows.

The live tests in `Tests\Live` mount a tiny ISO, built with `oscdimg.exe` under Pester's temporary `TestDrive`, at a folder the way the script does, and check that a mount point left by an interrupted run is cleaned up. They never touch the lab folder. They need an elevated session and the ADK, and skip themselves otherwise. In an elevated session, run:

```powershell
Invoke-Pester -Path .\Tests\Live -Output Detailed
```

In Windows PowerShell 5.1, run `Import-Module -Name Pester -MinimumVersion 5.5.0` first.

To check the code with [PSScriptAnalyzer](https://learn.microsoft.com/powershell/utility-modules/psscriptanalyzer/overview), run:

```powershell
Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

## Changelog
See [the OZO AD Lab Customize ISOs change log](CHANGELOG.md).

## License
Copyright (C) 2025-2026 Andy Lievertz.

This script is free software, released under the [GNU General Public License, version 2 only (GPL-2.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 11 and 12 of the licence.

## Trademarks
Active Directory, Hyper-V, PowerShell, Windows and Windows Server are trademarks of the Microsoft group of companies. GitHub is a trademark of GitHub, Inc. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organisations; their names are used only to identify the software that the script works with or was built with.

## Acknowledgements
Special thanks to my employer, [Sonic Healthcare USA](https://sonichealthcareusa.com), who supports the growth of my PowerShell skillset and enables me to contribute portions of my work product to the PowerShell community.

This project was developed with Claude (Anthropic) through Claude Code, working as a consultant alongside the agents Pshelly (PowerShell code and tests), PaulBlart (security review), Dinny (operator-experience review), Commela (comments and documentation), Lawra (licensing review) and Contesta (test audit). The consultant and the agents are all Claude, run with different instructions. The maintainer, Andy Lievertz, directed and reviewed all of this work and remains responsible for it.
