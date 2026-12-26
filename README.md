# OZO Lab Customize ISOs

## Description
This script builds the custom installer ISOs for the One Zero One (OZO) labs, disposable VMs on Hyper-V for learning and testing.

For the Active Directory lab:

- `OZO-AD-Lab-Windows-Server.iso`, which installs the domain controller;
- `OZO-AD-Lab-Windows-Client.iso`, which installs a Windows 11 client.

For the Linux lab:

- `OZO-Linux-Lab-AlmaLinux.iso`, which installs an AlmaLinux 10 VM;
- `OZO-Linux-Lab-Debian.iso`, which installs a Debian 13 VM.

It replaces `ozo-ad-lab-customize-isos`, which built only the Windows ISOs. To build only those, use `-AD`.

Each ISO carries the lab's answer file and any build scripts, so the VM it boots installs and configures itself with nobody at the keyboard, apart from one key press to start each Windows VM. The [OZO Lab series](https://onezeroone.dev/ozo-lab-part-i-introduction/) explains the lab step by step; this script automates [Part II: Customize the Installer ISOs](https://onezeroone.dev/ozo-lab-part-ii-customize-the-installer-isos/).

### Where this script fits
Building the lab has two roles, which can be different people on different computers:

- **The customization operator** builds the custom ISOs once. Running this script is the last step.
- **The installation operator** takes the ISOs and builds the lab VMs from them. Any number of people can start there.

So the customization operator:

1. runs `ozo-lab-implement-prerequisites -Customization`, which installs the Windows Assessment and Deployment Kit (ADK) Deployment Tools, extracts the OZO Lab release to `C:\ozo-lab` and downloads the installer ISOs;
2. runs this script, which builds the custom ISOs and saves them in the *Downloads* folder;
3. hands the ISOs to whoever installs the lab (see [Hand over the custom ISOs](#hand-over-the-custom-isos)).

The installation operator then runs `ozo-lab-implement-prerequisites -Installation` and `ozo-lab-create-vms`, and starts the VMs.

## Prerequisites
- A Windows computer prepared with [ozo-lab-implement-prerequisites](https://github.com/onezeroone-dev/OZO-Lab-Implement-Prerequisites) `-Customization`, as described in [OZO Lab Part II: Customization Prerequisites](https://onezeroone.dev/ozo-lab-part-ii-customization-prerequisites/). That gives you:
  - the lab folder, `C:\ozo-lab`, with the OZO Lab release in it and an empty `Mount` folder that only administrators can open;
  - for the Windows ISOs, the Windows ADK Deployment Tools, which include `oscdimg.exe`, and the Windows evaluation ISOs, `microsoft-windows-client-evaluation.iso` and `microsoft-windows-server-evaluation.iso`, in the lab folder's `ISO` folder;
  - for the Linux ISOs, the Linux installer ISOs, `almalinux.iso` (AlmaLinux 10.3, the boot ISO) and `debian.iso` (Debian 13.8.0, the netinst ISO), in the same `ISO` folder. The script customizes exactly these versions, and checks their SHA-256 hashes.
- Windows PowerShell 5.1 or PowerShell 7, run as Administrator.
- The [OZO](https://github.com/onezeroone-dev/OZO-PowerShell-Module), [OZOFiles](https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module) and [OZOLogger](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module) modules, which this script uses. It requires exact versions of the OZO, OZOFiles and OZOLogger modules. `Install-Script` installs them with the script, beside any other versions you have.
- About 30 GB of free space on the drive with the lab folder, to build all four ISOs. The finished ISOs take about 13 GB in your *Downloads* folder.

A lab folder from an earlier version of the lab, `C:\ozo-ad-lab`, still works for the Windows ISOs: if `C:\ozo-lab` doesn't exist, the script uses it. It doesn't have the files for the Linux ISOs, so add `-AD`.

## Installation
This script is published to the [PowerShell Gallery](https://learn.microsoft.com/powershell/gallery/overview). In an Administrator PowerShell session, run:

```powershell
Install-Script -Name ozo-lab-customize-isos
```

This command installs the script and the modules it requires. If the script later says that modules are missing, see [Troubleshooting](#troubleshooting).

## Syntax
```powershell
ozo-lab-customize-isos
    [-LabPath <String>]
    [-AD]
    [-Linux]
    [-PublicKeyPath <String[]>]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Parameters
|Parameter|Description|Default|
|---------|-----------|-------|
|`LabPath`|Specifies the lab folder that `ozo-lab-implement-prerequisites -Customization` creates. The aliases are `OZOLabDir` and `OZOADLabDir`. A folder you give is used exactly, without the fallback to `C:\ozo-ad-lab`; a relative path starts from PowerShell's current location. It must be on this computer, not on the network.|`$Env:SystemDrive\ozo-lab`, or `$Env:SystemDrive\ozo-ad-lab` if only that folder exists|
|`AD`|Builds the two Windows ISOs for the Active Directory lab.|Both labs' ISOs, with neither `-AD` nor `-Linux`|
|`Linux`|Builds the AlmaLinux and Debian ISOs for the Linux lab.|Both labs' ISOs, with neither `-AD` nor `-Linux`|
|`PublicKeyPath`|Specifies the full path of an SSH public key file to add to the Linux ISOs, or several paths separated by commas; see [Add an SSH key to the Linux ISOs](#add-an-ssh-key-to-the-linux-isos).|None|
|`WhatIf`|Shows which ISOs the script would build, without building anything. It doesn't check whether they already exist.|Off|
|`Confirm`|Prompts you for confirmation once for each ISO, before building it or checking whether it already exists. An ISO you decline isn't built, which isn't a failure.|Off|

## Examples
### Example 1: Build all the ISOs
```powershell
ozo-lab-customize-isos
```

This command builds all four custom ISOs from the lab folder `C:\ozo-lab`, and saves them in your *Downloads* folder.

### Example 2: Use a lab folder somewhere else
```powershell
ozo-lab-customize-isos -LabPath "D:\ozo-lab"
```

This command builds all four custom ISOs from the lab folder `D:\ozo-lab`.

### Example 3: Build only the Windows ISOs
```powershell
ozo-lab-customize-isos -AD
```

This command builds only the two Windows ISOs, for the Active Directory lab.

### Example 4: Build only the Linux ISOs, with an SSH key
```powershell
ozo-lab-customize-isos -Linux -PublicKeyPath "C:\Users\you\.ssh\id_ed25519.pub"
```

This command builds only the two Linux ISOs, and adds your SSH public key to them.

### Example 5: Build the Linux ISOs with keys from two files
```powershell
ozo-lab-customize-isos -Linux -PublicKeyPath "C:\Users\you\.ssh\id_ed25519.pub","C:\Users\you\.ssh\colleague.pub"
```

This command builds only the two Linux ISOs, and adds the keys from both files to them.

### Example 6: See what would be built
```powershell
ozo-lab-customize-isos -WhatIf
```

This command shows which ISOs the script would build, without building anything.

## What the script does
The script builds the Windows ISOs first (client, then server), and then the Linux ISOs (AlmaLinux, then Debian). If one can't be built, it goes on to the next.

### The Windows ISOs
For each Windows ISO, the script:

1. checks that `oscdimg.exe`, the evaluation ISO, the build folder (`Builds\Windows Client` or `Builds\Windows Server` in the lab folder) and the lab's `Mount` folder exist, and that the custom ISO doesn't (see [ISOs that already exist](#isos-that-already-exist));
2. copies the build folder, with the lab's answer file (`Autounattend.xml`) and the `OZO AD Lab` folder of build scripts, into a new staging folder that only administrators can change (for example `Mount\OZO-AD-Lab-Windows-Client.staging`);
3. mounts the evaluation ISO without a drive letter, at a folder in `Mount` named after it (for example `C:\ozo-lab\Mount\microsoft-windows-client-evaluation`), and copies its contents into the staging folder; on a name clash, the ISO's file wins;
4. removes that mount point and its folder, and dismounts the evaluation ISO;
5. moves the Windows image, `install.wim`, to the lab's `WIM` folder, and puts back only the Windows edition that the lab uses: index 1 of the client evaluation ISO and index 2 of the server evaluation ISO;
6. creates the custom ISO with `oscdimg.exe`, in `Mount`, and moves it to the lab's `ISO` folder when it is finished;
7. saves it in your *Downloads* folder (see [Where the ISOs are saved](#where-the-isos-are-saved));
8. removes the staging folder, and an unfinished ISO, also after a failure.

### The Linux ISOs
For each Linux ISO, the script:

1. checks that the installer ISO, the build folder (`Builds\AlmaLinux` or `Builds\Debian` in the lab folder) and the lab's `Mount` folder exist, and that the custom ISO doesn't (see [ISOs that already exist](#isos-that-already-exist));
2. copies the build folder into a new staging folder, as for a Windows ISO;
3. checks that the copy has the kickstart file (AlmaLinux) or preseed file (Debian), which tells the installer what to do, and that it isn't empty and has Linux line endings and no byte-order mark. It ignores any other file there, with a warning;
4. copies the installer ISO into the staging folder, and checks that it is exactly the expected version;
5. adds the kickstart or preseed file to that copy, replaces its boot menu, and checks that nothing else changed;
6. moves the finished ISO to the lab's `ISO` folder, saves it in your *Downloads* folder and removes the staging folder, as for a Windows ISO.

This needs no other tool. A VM that starts from the ISO shows a menu with one entry, and installs after 60 seconds, or at once if you press Enter. The VM must use UEFI, as Hyper-V's Generation 2 VMs do.

### Add an SSH key to the Linux ISOs
With `-PublicKeyPath`, the VMs installed from the Linux ISOs accept the SSH keys you give for `root`. Whoever holds any of the private keys controls every VM built from those ISOs, so don't hand them out.

- Give the full path of a public key file on this computer. It can hold up to 10 keys in OpenSSH format, one per line, of type Ed25519, ECDSA or RSA (at least 2048 bits; 3072 or more is better). The comments in it aren't kept: every key gets the comment `ozo-lab-operator`.
- To add keys from several files, such as yours and a colleague's, separate the paths with commas (version 1.2.0 and later). All the files together can hold up to 10 different keys. With several files, each different key is added once, even if it's repeated in a file, is in more than one file, or its path is given twice. A single file is used as it is, repeats included, as in earlier versions. The script logs each file with its keys' fingerprints, which tell the keys apart, since they all share one comment; check a colleague's fingerprint with them before you add their file. `powershell.exe -File` and `pwsh -File` pass `a.pub,b.pub` as one path, so start the script with `-Command` to give several.
- If any file can't be used, or the files together hold more than 10 different keys, the script builds nothing, not even the Windows ISOs, says why and exits with `1`.
- If a Linux ISO already exists, the script doesn't build it, names the file to delete and exits with `1`.
- Once the install has added your key, it locks root's password, so nobody can use the published one. Sign in with `ssh root@<address>` straight away; nothing asks for a password. The VM's console refuses every password until you run `passwd` over SSH and choose one.
- To add, change or revoke a key, delete the ISOs, run this script again and install the VMs again.
- With `-AD` only, the parameter is ignored, and the script says so.

### Where the ISOs are saved
The ISOs go to the *Downloads* folder of the account signed in to the desktop, which may not be the elevated account running the script. This page calls it your *Downloads* folder.

The script finds that account from the one that File Explorer runs as; only Windows' own `explorer.exe`, in the Windows folder, counts. If File Explorer runs as more than one account in this session, the script can't tell whose *Downloads* folder to use, so it builds nothing, names the accounts and exits with `1`. Close the File Explorer windows of every account but yours, or sign out and back in, and run the script again.

If that account isn't the one running the script, and its *Downloads* folder is itself a junction or symbolic link, or can't be checked for one, the script builds nothing, names the folder and exits with `1`, because an elevated script could follow a link in another account's folder anywhere. Make it an ordinary folder and run the script again. (Version 1.0.1 looked through the link before refusing each ISO, and used the running account's *Downloads* folder when the link's target was gone.)

While a finished ISO is still in the lab's `ISO` folder, the script unblocks it and gives it its own permissions: full control for the account signed in to the desktop, Administrators and SYSTEM, with nothing inherited. Hyper-V's virtual machines (VMs) also get read access, so a VM can start from an ISO that was rebuilt after it was attached to the VM, with no extra step; they can't change the ISO. Then it moves the ISO, and never changes its permissions after that. It refuses to save the ISO if the *Downloads* folder, or any folder above it, is a junction or symbolic link.

### ISOs that already exist
Before it builds an ISO, the script looks for one with the same name:

- **A file in your *Downloads* folder:** the script unblocks it, skips it and says so. It doesn't check what is in the file, so an old, incomplete or different file with that name is skipped too. If Windows has marked it as downloaded from the internet or another computer, the script warns that this run didn't build or check it; use it only if you trust where it came from. If it can't be unblocked, the script says so and exits with `1`.
- **A folder in your *Downloads* folder,** or a junction or symbolic link to one: that ISO isn't built or saved, and the script says so and exits with `1`. Move, rename or delete the folder or link, and run the script again.
- **An ISO in the lab's `ISO` folder:** an earlier run built it but couldn't save it, so the script saves it now; see [If an ISO can't be saved](#if-an-iso-cant-be-saved).

With `-PublicKeyPath`, a Linux ISO that already exists in either place is an error; see [Add an SSH key to the Linux ISOs](#add-an-ssh-key-to-the-linux-isos).

To build an ISO again, move or delete it from your *Downloads* folder and from the lab's `ISO` folder first.

### If an ISO can't be saved
If a finished ISO can't be saved in your *Downloads* folder, it stays in the lab's `ISO` folder, and the script says where it is and why, and exits with `1`. Fix the problem and run the script again: it saves that ISO without building it again, so the ISO doesn't have any changes you made since.

If you gave `-PublicKeyPath`, run it again without that parameter: the ISO already has your key, but a Linux ISO that doesn't exist yet would be built without it.

The script leaves the ISO where it is if an ISO with the same name is already in your *Downloads* folder, which may be an incomplete copy. It also does so if accounts other than administrators can change the lab folder or its `ISO` folder.

### Safeguards
- **The build folders are only read.** The operator can edit them without elevating, and could even replace one with a junction. So the script refuses a build folder that is, or holds, a junction or symbolic link, copies it with `robocopy` without following any, and checks the copy for them again. It never writes, moves or deletes anything in a build folder.
- **Only administrators can change the staging folder.** It is in `Mount`, on the same drive as the lab, so moving files out of it is quick. A staging folder left by an interrupted run is removed first.
- **The lab folder should be closed to other accounts.** If accounts other than administrators and the operator can change it, as they can an older `C:\ozo-ad-lab`, the script warns, but still builds. It warns too if they can change the `Mount` folder, because one of them could replace it with a link during a build and redirect the script's elevated writes; `ozo-lab-implement-prerequisites -Customization` creates a lab folder without this risk.
- **The evaluation ISOs never get a drive letter.** A drive letter appears in File Explorer, and a window opened on it keeps the ISO in use, so it can't be dismounted. `Mount` also keeps the lab folder's administrators-only permissions.
- **The script cleans up after itself.** It removes the mount point and dismounts the evaluation ISO even after a failure. If an earlier run was interrupted (for example by a restart), it removes the mount point that run left, and dismounts an evaluation ISO that is still mounted; it says so in its messages.
- **It doesn't delete files it didn't create in `Mount`.** If the folder for a mount point has files in it, the script refuses to use it, and asks you to remove it. If `Mount` itself is missing, run `ozo-lab-implement-prerequisites -Customization` again, which creates it.

If a check or a step fails, the script stops building that ISO and says why.

### Exit codes
The script writes its messages through OZOLogger, and ends with one of these exit codes:

|Exit code|Meaning|
|---------|-------|
|`0`|Every ISO was built, saved from an earlier run, or skipped because it already existed. With `-WhatIf`, nothing is built. An ISO that isn't built because you used `-WhatIf`, or declined it at the `-Confirm` prompt, isn't a failure: the script says so, and it doesn't make the exit code `1`.|
|`1`|At least one of these happened; the messages say which: an ISO couldn't be built, or a finished one couldn't be saved in your *Downloads* folder; an ISO that already exists couldn't be unblocked, or is a Linux ISO and you gave `-PublicKeyPath`; a folder in your *Downloads* folder has an ISO's name; the folder given with `-LabPath` or a file given with `-PublicKeyPath` couldn't be used, or the files together hold more than 10 different keys; File Explorer runs as more than one account; the *Downloads* folder of the account signed in to the desktop is a junction or symbolic link, or can't be checked for one; an unexpected error stopped the script.|

Running the script again after a successful run unblocks the ISOs in your *Downloads* folder, skips them and exits with `0`.

## Hand over the custom ISOs
When the script finishes, your *Downloads* folder holds the ISOs you asked for:

- `OZO-AD-Lab-Windows-Client.iso`
- `OZO-AD-Lab-Windows-Server.iso`
- `OZO-Linux-Lab-AlmaLinux.iso`
- `OZO-Linux-Lab-Debian.iso`

These files are the hand-over. Give them to whoever installs the lab, or keep them if you'll install it yourself. Don't hand out Linux ISOs built with `-PublicKeyPath`: your key controls every VM built from them.

The installation operator needs nothing else from you: not the ADK, not the lab folder and not the installer ISOs. They put the ISOs in their own *Downloads* folder and continue with [OZO Lab Part III: Installation Prerequisites](https://onezeroone.dev/ozo-lab-part-iii-installation-prerequisites/).

Three things to tell them:

- **The ISOs erase the first disk of the computer they boot, without asking.** Boot them only in the lab VMs that `ozo-lab-create-vms` creates, never on a physical computer. The Linux ISOs start by themselves after 60 seconds, and can't tell one Hyper-V VM from another.
- **Each Windows VM shows "Press any key to boot from CD or DVD" the first time it starts.** Press a key in the VM's console window, or the VM won't start the installation.
- **The Windows ISOs accept Microsoft's licence terms on their behalf.** Windows Setup doesn't show the terms, so by installing the VMs, they accept them. The [OZO Lab README](https://github.com/onezeroone-dev/OZO-Lab#license) says what the terms cover and how to read them.

The Windows ISOs contain Microsoft's evaluation software, so Microsoft's licence terms for it apply. Hand them only to people building the lab for the same organisation as you; anyone else should download the evaluation ISOs and build their own. Don't publish them.

The Linux ISOs contain free software, such as the Linux kernel, under licences that include the GNU General Public License (GPL). With the lab's answer file and boot menu added, they're no longer official AlmaLinux or Debian images. Hand them over as you need within your own organisation; the [GPL FAQ's answer on distribution within an organisation](https://www.gnu.org/licenses/gpl-faq.html#InternalDistribution) doesn't count copies made within one organisation as distribution.

Before you give the Linux ISOs to anyone outside your organisation, or publish them, check what the GPL requires, including source code or a written offer of it with each copy. Don't present them as official AlmaLinux or Debian releases; the distributions' trademark policies don't allow it. For anyone else, the simpler way is to build their own with this script, from the official ISOs.

## Troubleshooting
**The script says that modules are missing.** The script starts only with the exact module versions it requires. Windows PowerShell 5.1 says only that a module such as OZO is missing, even when a newer version is installed; PowerShell 7 also names the version. Run `Install-Script -Name ozo-lab-customize-isos -Force` in the same PowerShell you run the script in (Windows PowerShell 5.1 or PowerShell 7). Running `Install-Script` again without `-Force` doesn't install missing modules. If you use PSResourceGet (the `Install-PSResource` command) instead of `Install-Script`, run `Install-PSResource -Name ozo-lab-customize-isos -Reinstall`, which installs the required modules.

## Reporting security problems
To report a security problem in this script, see [SECURITY.md](SECURITY.md).

## Running the tests
The unit tests are in the `Tests\Unit` folder and use [Pester](https://pester.dev) 5.5 or later. They replace the disk image, Windows image and file commands, oscdimg, mountvol and OZOLogger with test doubles, so they don't need the ADK or any ISO, and they never mount or build anything. They need [Git](https://git-scm.com) on the `PATH`, and the repositories of the OZO, OZOFiles and OZOLogger modules cloned beside this repository (`..\OZO-PowerShell-Module`, `..\OZOFiles-PowerShell-Module` and `..\OZOLogger-PowerShell-Module`). They take each module from its repository's Git tag for the exact version the script requires (the letter `v`, then the version), so the branch that is checked out doesn't matter, and the repositories are only read. They never use a module installed on this computer or a copy from the PowerShell Gallery. If Git, a repository or a tag is missing, the run fails; the tests aren't skipped. To get a missing tag, run `git fetch --tags` in that repository. Two tests in `Tests\Unit\LinuxClasses.Tests.ps1` also need OZO-Lab cloned beside this repository (`..\OZO-Lab`); without it they're skipped, with a warning naming them. The tests in `Tests\Unit\Requires.Tests.ps1` run a copy of the script in a new Windows PowerShell 5.1 and PowerShell 7 process, to check its module prerequisites and exit codes. The tests in `Tests\Unit\Characterization.Tests.ps1` pin what the script does as seen from outside: its exit codes, the names and folders of the ISOs it saves or keeps, their permissions, and the level and order of its messages, though not their wording. They let a later rewrite of the script's internals be checked against today's behaviour, so a change that makes one of them fail is a change in behaviour, to be agreed first and listed in the CHANGELOG. They must not be run in an elevated session, and the test script refuses to run in one. From the repository root, in a session that isn't elevated, run them in both PowerShell 7 and Windows PowerShell 5.1:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
```

The test script exits with `0` when the whole run passed, and with `1` when a test, a test file or a setup block failed, so a test file that fails to load also fails the run. It writes a warning for each skipped test, and then the number of skipped tests; skipped tests don't change the exit code, unless you give the number you expect with `-ExpectedSkipped`, and then any other number makes it exit with `1`. The tests in `Tests\Unit\Requires.Tests.ps1` that check that Windows PowerShell 5.1 refuses to start the script with another module version are skipped on a computer that has the exact versions installed for all users, because Windows PowerShell 5.1 always finds them there. In an elevated session, the test script refuses to run and exits with `1`. Add `-Output Detailed` to list every test. To install Pester, run `Install-Module -Name Pester -Scope CurrentUser -Force -SkipPublisherCheck`; `-Force` installs it beside the Pester 3.4.0 that ships with Windows.

The live tests in `Tests\Live` change the computer they run on, so they're kept apart from the unit tests and run only when you ask for them, by setting the environment variable `OZO_LIVE_TESTS` to `1`. Without it, each live test is skipped and says how to ask for it. Once you've asked, a test whose requirements this computer doesn't meet fails and names what's missing, so a live run can't look fine without having tested anything. The live tests never touch the lab folder. OZO-Lab-Implement-Prerequisites' live tests use the same variable, so set it in the session where you run them, not permanently, and remove it afterwards with `Remove-Item -Path Env:OZO_LIVE_TESTS`.

The mount tests mount a tiny ISO, built with `oscdimg.exe` under Pester's temporary `TestDrive`, at a folder the way the script does, and check that a mount point left by an interrupted run is cleaned up. The staging tests check the staging folder's permissions and that copying a build folder doesn't follow a junction. All of them need an elevated session, and the mount tests also need the ADK.

The Hyper-V test, `Tests\Live\VMReadAccess.Live.Tests.ps1`, checks that a Hyper-V virtual machine (VM) can still start from an ISO that the script rebuilt after it was attached, because of the permissions the script gives the ISO. It doesn't need elevation, only an account that can manage Hyper-V; membership of the Hyper-V Administrators group is enough. It creates a temporary Generation 2 VM named `OZO ISO ACL Test` followed by eight hexadecimal characters, with no disk and no network adapter, and a temporary folder named `OZO-ISO-ACL-Test-` followed by the same kind of suffix in your `%TEMP%` folder. When it finishes, it removes that VM and that folder, and nothing else. Where Hyper-V isn't available (the Hyper-V PowerShell module is missing, or the account can't reach the Hyper-V host), it fails and says why.

To run all the live tests, in an elevated session, run the commands below. This includes the Hyper-V test, so the temporary VM appears in Hyper-V Manager while it runs; on a computer without Hyper-V, add `-ExcludeTagFilter HyperV` to leave it out.

```powershell
$Env:OZO_LIVE_TESTS = "1"
Invoke-Pester -Path .\Tests\Live -Output Detailed
```

To run only the Hyper-V test, in a session that doesn't need to be elevated, run:

```powershell
$Env:OZO_LIVE_TESTS = "1"
Invoke-Pester -Path .\Tests\Live\VMReadAccess.Live.Tests.ps1 -TagFilter HyperV -Output Detailed
```

In Windows PowerShell 5.1, run `Import-Module -Name Pester -MinimumVersion 5.5.0` first.

To check the code with [PSScriptAnalyzer](https://learn.microsoft.com/powershell/utility-modules/psscriptanalyzer/overview), run:

```powershell
Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

## Changelog
See [the OZO Lab Customize ISOs change log](CHANGELOG.md).

## License
Copyright (C) 2025-2026 Andy Lievertz.

This script is free software, released under the [GNU General Public License, version 3 only (GPL-3.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 15 and 16 of the licence. Version 1.2.0 is the first release under version 3; versions 1.1.0 and earlier were released under version 2 of the licence, and keep the licence they shipped with.

## Trademarks
AlmaLinux is a trademark of the AlmaLinux OS Foundation. Debian is a registered trademark owned by Software in the Public Interest, Inc. Linux is the registered trademark of Linus Torvalds in the U.S. and other countries. Active Directory, Hyper-V, PowerShell, Windows and Windows Server are trademarks of the Microsoft group of companies. GitHub is a trademark of GitHub, Inc. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organisations; their names are used only to identify the software that the script works with or was built with.

## Acknowledgements
Special thanks to my employer, [Sonic Healthcare USA](https://sonichealthcareusa.com), who supports the growth of my PowerShell skillset and enables me to contribute portions of my work product to the PowerShell community.

The maintainer wrote the earlier `ozo-ad-lab-customize-isos` script, which this script replaces. Version 1.0.0 of `ozo-lab-customize-isos` and later were developed with Claude (Anthropic) through Claude Code. The maintainer directed and reviewed that work and remains responsible for the whole script.
