# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

## Environment and commands

- **Unit tests** (unelevated), from the repo root: `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1`. The runner warns about each skipped test; skips don't change the exit code. Latest result in [STATUS.md](STATUS.md), audits in [LOG.md](LOG.md).
- **Lint:** `Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1`; 0 findings. Weak evidence: class method bodies get little analysis (**Inferred**).
- **Live tests** (elevated, need the ADK): `Invoke-Pester -Path .\Tests\Live -Output Detailed` (5.1: `Import-Module Pester -MinimumVersion 5.5.0` first). This folder run also runs the Hyper-V test (next line), so it creates and removes a VM `OZO ISO ACL Test <hex>`. The mount tests build a tiny ISO in `TestDrive`, mount it at a folder through the script's own methods, and simulate a stale mount point. Unelevated they skip with a reason. **Not yet run elevated.** Fixed 2026-12-19: `MountFolder.Live.Tests.ps1`'s `New-LiveISO` now passes the operator SID as `[OzoISO]::new`'s 9th argument, and passes the existing ISO as the Downloads path rather than the lab's output path, because a kept ISO in the lab's ISO folder makes the constructor try to save it instead of skipping (`Skipped` stayed false). **Verified** unelevated, outside Pester, on 7 and 5.1: the 9-argument call constructs with `Skipped` true and moves nothing; the elevated tests themselves still never run.
- **Hyper-V Live test** (tag `HyperV`, unelevated if the account can manage Hyper-V): from the repo root, in `pwsh -NoProfile` or `powershell.exe -NoProfile -ExecutionPolicy Bypass`: `Import-Module -Name Pester -MinimumVersion 5.5.0; $C = New-PesterConfiguration; $C.Run.Path = '.\Tests\Live\VMReadAccess.Live.Tests.ps1'; $C.Filter.Tag = 'HyperV'; $C.Output.Verbosity = 'Detailed'; Invoke-Pester -Configuration $C` (the import matters on 5.1, which ships Pester 3.4). **Verified** 2026-12-19 on 7 and 5.1 with Pester 6.2.0, 2/2 each; the short form `Invoke-Pester -Path .\Tests\Live\VMReadAccess.Live.Tests.ps1 -TagFilter HyperV -Output Detailed` also passed 2/2 on both that day. Repeats the D26 experiment: VM `OZO ISO ACL Test <8 hex>` (Gen 2, no VHD, network adapter removed, config in the test's folder) and a `New-OZOTestISO` image in `%TEMP%\OZO-ISO-ACL-Test-<8 hex>`; removes only that VM (by ID) and that folder. Skips without the Hyper-V module or when `Get-VMHost` fails. **Verified** 2026-12-19: 2/2 on 7 and 5.1, VM and folder gone afterwards.
- **The suite doesn't test the documentation, but it does depend on some comments and help text:** the `.VERSION`, `.GUID`, `.AUTHOR` and `.COPYRIGHT` lines; no trailing whitespace; and the comments `# MAIN`, `# Determine if the lab folder was given; resolve it to a full path first` and `# oscdimg succeeded;`. No comment may come between `$Patch.Apply`, `$Target.Flush` and `$Target.Dispose`. Run the suite after changing the script's comments. (Commela, 2026-12-10, **Verified** by reading the tests.)
- **PowerShell facts** (`-LiteralPath`, `Start-Process` and others): `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md`.
- **The help's `.DESCRIPTION` is the Gallery description; keep it under 4000 characters** (a unit test checks it; D23; `~/Git/Orchestrator/claude/knowledge/powershell-gallery-publishing.md`). **Verified**: 1.0.0 was refused at 5573.
- **Test data that works on any machine:** SIDs that translate everywhere (the current account's and `S-1-5-18`), with the expected names worked out by `SecurityIdentifier.Translate`, so no test pins an English name.
- Local tooling: Pester 6.2.0, PSScriptAnalyzer 1.25.0, OZOLogger 1.2.1 (2026-12-10). **Verified**.
- A real run needs elevation, the ADK's `oscdimg.exe` (Windows ISOs only), the four installer ISOs and, for all four custom ISOs, about 30 GB of free space. The space is **Inferred** from the code and the ISOs' sizes: 5.4, 5.8, 1.0 and 0.8 GB finished, with a Windows ISO's staging copy, exported image and new ISO on the drive at once, and both `install.wim` files left in `WIM\`.

## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)

Entries dated before 2026-12-09 say `Builds\Client` and `Builds\Server`, now `Builds\Windows Client` and `Builds\Windows Server` (D13).

- **Classes:** `OzoISOBase` (shared: staging, link checks, existing-ISO check, saving), `OzoISO` (Windows) and `OzoLinuxISO` inherit it; `OzoISOPatch` patches any `Stream`; `OzoPublicKey` is bytes in, lines and fingerprints out. The pins, menus and paths are one table, `[OzoLinuxISO]::GetDefinitions()`.
- **Both real ISOs, patched through `OzoISOPatch` unelevated (Verified):** byte-identical on 7 and 5.1, 5.8-9.7 s each with checks; mounted in WSL with Rock Ridge, Joliet and plain ISO 9660, only the menu and the repointed file differ; `cpio` lists `ks.cfg` / `preseed.cfg`, same bytes as OZO-Lab's. With no key: AlmaLinux SHA-256 `9648e03b...7b882`, Debian `c74dc452...8e1a1` (they change with the build files).
- **AlmaLinux's second initrd, `/boot/grub2/i386-pc/config.h`, is the archive:** the ISO's directory records for that name point at the cpio archive (ks.cfg, any key file) appended to the ISO. GRUB loads both initrds one after the other, and the kernel unpacks each cpio archive into the same initramfs, so `/ks.cfg` is there for `inst.ks=file:/ks.cfg`. **Verified** (the code, the WSL `cpio` listing above, the installs). That `config.h` is a GRUB header for building BIOS modules that nothing reads at boot is **Inferred**. Debian's `win32-loader.ini` plays the same part.
- **AlmaLinux's menu sets the installer's network** (`ip=... nameserver=...`, dracut.cmdline(7)): with no DHCP on `OZO Lab NAT`, the kickstart's `network` line alone didn't get the installer to `repo.almalinux.org` (seen 2026-12-12). A test keeps the menu's values equal to the kickstart's.
- **An ISO in `ISO\` is always finished:** an unfinished one is never there (Windows builds to `Mount\<label>.partial.iso`, Linux in staging), and a finished one that can't be saved in Downloads is kept there for the next run to save (D15).
- **`-PublicKeyPath`'s empty check is in the script's body,** not `[ValidateNotNullOrEmpty()]`: with `-AD` only the parameter must be ignored, even empty.
- **An ECDSA key that isn't a point on its curve passes** the customizer's check (as does any damaged key of the right shape); the installers' `ssh-keygen` refuses it. OpenSSH's own `ssh-keygen -l` refused the tests' counted-up ECDSA points (Verified).
- **Nothing in `OzoPublicKey` passes the file's content to a cmdlet:** module logging (event 4103) would record it.
- **Tests:** `Tests/Support/OZOTestISO.ps1` writes a 40-sector ISO from the standard and generates keys at run time. Dot-sourcing the same script copy that other tests run with `&` made a later run fail with "Unable to cast object of type 'OzoLinuxISO' to type 'OzoISOBase'" (**Observed**, Pester 6.2, 7), so dot-sourcing tests use `classes.ps1`. Running the script three times in one session with `&` works on both editions (Verified).

## The D16 fixes (Pshelly, 2026-12-10)

- **Tests:** most tests run a copy of the script that moves ISOs with `Move-Item`, so it can be mocked; the real `[System.IO.File]::Move` calls are tested in `LinuxClasses.Tests.ps1` ("Moving an ISO"), with real folders and junctions. `network.ps1` is a copy that takes fixed drives for network drives, because a network drive can't be faked.
- **What the tests can't show:** whether `Flush($true)` reached the disk. The calls are checked in the script's text.
- **The download warning (F4) shows once:** the skip unblocks the ISO, which removes the mark, so the next run has nothing to warn about. Accepted (D16).

## -WhatIf and the desktop account (Pshelly, 2026-12-10)

- `GetDesktopSids` passes `-WhatIf:$false -Confirm:$false` to `Invoke-CimMethod`, or `-WhatIf` would report the elevated account's *Downloads*. It is the only read in the script that supports ShouldProcess; every cmdlet that changes something runs behind `ShouldProcess` (**Verified**: every command's parameters listed on 7). `ForEach-Object` supports it too, but not with a script block.
- With two desktop accounts, `-WhatIf` now refuses and exits 1, as a real run does.
- **Testing it:** a mock body sees the script's `$WhatIfPreference`, and `$PesterBoundParameters.WhatIf` is `$false` when the call turns it off, so a mock can return nothing under `-WhatIf` as the real command does (**Verified**, Pester 6.2, 7 and 5.1).

## The tests can't reach the real Downloads (Pshelly, 2026-12-10)

- A mutant of Contesta's once unblocked real ISOs, through the child-process tests. Three safeguards now; keep them:
  - Every copy of the script that `CustomizeISOs.Tests.ps1` runs throws `OZO TEST GUARD` before it uses a Downloads folder outside the TestDrive (`$Env:OZOTestRoot`, which child processes inherit; without it the copy always throws).
  - The child process has an empty Downloads folder in the TestDrive, and global functions over the CIM commands (find nothing) and the commands that change the computer (throw).
  - `LinuxClasses.Tests.ps1`, where nothing is mocked, loads a copy without the script's main part.
- **The fake desktop:** `Add-FakeExplorer` and `Add-FakeProfile` fill lists that the CIM mocks read. The mocks throw on any request but the script's exact three, which the script takes as "account unknown", so only a test that expects a desktop account notices.
- **A junction whose target is gone:** `Test-Path` returns true for it, with `-PathType Container` too, on 7 and 5.1 (**Verified**). A symbolic link: not tried (needs elevation).

## Architecture and key facts
- Version 1.0.0, not yet released (`PSScriptInfo` and CHANGELOG agree). It replaces `ozo-ad-lab-customize-isos`, whose 1.0.1 is on the Gallery (D12). **Verified**.
- Parameters: `-LabPath` (aliases `OZOLabDir` and `OZOADLabDir`), `-AD`, `-Linux`, `-PublicKeyPath`, `-WhatIf`, `-Confirm`. **Verified**.
- `Main` builds up to four objects, two `OzoISO` and two `OzoLinuxISO`. Each constructor runs its whole pipeline, and `Main` logs the results through OZOLogger and sets the exit code, 0 or 1. The README's "What the script does" has the steps. **Verified**.
- The ISO names in Downloads (`OZO-AD-Lab-Windows-Client.iso`, `OZO-AD-Lab-Windows-Server.iso`, `OZO-Linux-Lab-AlmaLinux.iso`, `OZO-Linux-Lab-Debian.iso`) are the defaults that OZO-Lab-Create-VMs uses and OZO-Lab-Implement-Prerequisites checks for. **Verified** (cross-reading, 2026-12-10).
- An ISO that already exists: D6 (skip), D15 (in the lab's `ISO\`), D16 (the downloaded-ISO warning) and D17 (a folder). A skip goes by the file's name alone; nothing checks its content.
- Server index 2 is assumed to be the edition the answer file expects (the OZO-Lab repo has a catalog for `Windows Server 2025 SERVERSTANDARD`). **Inferred**.

## Mounting ISOs at a folder (D8)

- `Mount-DiskImage -NoDriveLetter` works **unelevated** on 7.6.10 and 5.1 for a UDF ISO built with oscdimg: no drive letter, `Get-DiskImage | Get-Volume` gives `DriveType CD-ROM`, `FileSystem UDF`, `Path \\?\Volume{GUID}\`; `Attached` goes True/False with mount/dismount. **Verified** 2026-12-07 (Pshelly, scratch ISO).
- `mountvol <folder> <volume>` and `mountvol <folder> /D` print `Access is denied.` and exit 1 unelevated; `/L` on an ordinary folder exits 1 with "not a reparse point". So mountvol sets a non-zero exit code on failure, and a quoted folder with a space, without a trailing backslash, parses correctly through `Start-Process -ArgumentList`. **Verified** 2026-12-07. That the elevated attach and remove work on the ISO's CD-ROM volume is **Inferred** (documented mountvol behaviour; the Live tests check it).
- `Add-PartitionAccessPath` doesn't apply: an ISO's volume has no partition. **Inferred** (Storage module design; not tried).
- A mount point whose image is gone (after a reboot or a dismount without `/D`) stays a dangling reparse point; `TestEntry` reads its attributes with `[System.IO.File]::GetAttributes` so it isn't followed, and `mountvol /D` removes it. **Inferred**; the second Live test checks it.
- Copying from the mount point uses `Get-ChildItem -LiteralPath | Copy-Item -LiteralPath`, because the lab path can contain `[` or `]`; the old `Copy-Item -Path X:\*` was safe only because the root was a drive letter.

## Pitfalls

The 1.0.x pitfalls that used to be here (oscdimg's exit code, unquoted paths, leftovers in `Builds`, ISOs left mounted, `-WhatIf`) are all fixed; the git history has them.

- **`-Confirm` must not reach the inner cmdlets (D18).** After a No, a cmdlet does nothing and raises no error, so the step counts as done (**Verified** for `Move-Item` in a class method, 7 and 5.1). The two ISO constructors set `$ConfirmPreference = "None"`, which reaches the methods they call, inherited ones too, whether `-Confirm` or the session's `$ConfirmPreference` asked (**Verified**, 7 and 5.1). It shouldn't reach a script module's functions (**Inferred**), so give a new inner command that is one `-Confirm:$false`. A new ISO class needs the line too.
- **`Mount-DiskImage` and `Dismount-DiskImage` never ask,** even with `-Confirm` or `$ConfirmPreference` at Low, so they need nothing. **Verified** 2026-12-10, 7 and 5.1, unelevated, scratch ISO.
- **Testing prompts ("Confirmation prompts"):** a child process reads the answers from redirected input. The host doesn't show the prompt then, but echoes each answer it reads, which is what the tests count; `-NonInteractive` would throw instead. The first line sent is not an answer, because 5.1 puts a byte order mark before it when the console uses UTF-8 (the tests failed on 5.1 started from PowerShell 7, and passed from Git Bash). The child really copies, moves and removes files, in the TestDrive lab only; commands that reach further are fakes that ask as the real ones do.
- **`-WhatIf` doesn't look for existing ISOs:** it names every ISO asked for, even one a real run would skip. **Verified** (reading).
- **The "would append" check in `ExportImage` is a safety net; keep it.** Normally the ISO's `install.wim` overwrites one in the staging copy and is then moved away, so nothing is known to leave one there.

## Hypotheses to test

- `Export-WindowsImage` and `Mount-DiskImage` behave the same under PowerShell 7 as under 5.1. **Hypothesis**; `Mount-DiskImage -NoDriveLetter` does (above).

## Staging (D9, built 2026-12-07)

- **`mountvol /D` on a junction:** unelevated it prints "Access is denied." and exits 1, leaving the junction and its target untouched (Pshelly, scratch test, 2026-12-07, **Verified**). Elevated behaviour **unconfirmed**; the Live test `removes only the junction, never its target` checks that the target survives and prints what mountvol did.
- **Test doubles:** a filtered `Get-Acl` mock has no fallback in Pester 6, so a default `Get-Acl` mock reads the real ACL through .NET (a module-qualified `Get-Acl` inside the mock recursed and hung the run). The fail-closed `Invoke-CimMethod` mock removes the `InputObject` type, because the first mock fixes parameter types. Staging creation is swapped in the test copy for `Get-OZOTestStagingSecurity`, which records the requested ACL. **Verified**.
- A same-volume move keeps a file's existing ACEs instead of inheriting the new folder's. Since D11 the script relies on that: the ISO's protected ACL is set in `ISO\` and survives the move (`InheritAccess` removed). **Inferred** (documented NTFS behaviour); the 2026-12-19 experiment below behaved that way (**Verified** for `[IO.File]::Move` within Downloads).

### VM read access (D26; Pshelly's experiment, 2026-12-19, Windows 11 Pro 10.0.26300, Generation 2, SCSI DVD)

- **Hyper-V's own entries:** `Add-VMDvdDrive` adds explicit `FR` for the VM's SID (`S-1-5-83-1-...`) and the capability SID `S-1-15-3-1024-2268835264-3721307629-241982045-173645152-1490879176-104643441-2915960892-1612460704`; `Start-VM` adds nothing. **Inferred:** a detach removes the VM entry and leaves the capability one (the AD ISOs, ejected, showed that). **Verified** for the attach.
- **Results** (ISO deleted and rebuilt at the same path after attach, then `Start-VM`): 1.0.2's protected list fails ("Hyper-V Virtual Machine Management service Account does not have permission to open attachment ... 'Access is denied.' (0x80070005)"); plus `S-1-5-83-0` Read starts; plus both starts; capability SID alone fails. **Verified.** So `S-1-5-83-0` (`NT VIRTUAL MACHINE\Virtual Machines`) is the entry that matters; the capability SID is kept because Hyper-V writes it too.
- All unelevated: the human's account is in Hyper-V Administrators. A throwaway Generation 2 VM (`-NoVHD`, no network) and a 53 KB IMAPI2FS ISO were enough. **Verified.**
- **Pitfall:** a failed `Start-VM` has `Exception.HResult` 0x80131500 (`VirtualizationException`), not 0x80070005; match `FullyQualifiedErrorId -like 'AccessDenied,*'` or the message. **Verified.**
- **1.1.0 (D26):** `SecureISO` adds `"Read"`, Allow, no inheritance for both SIDs; .NET adds Synchronize, so the mask is 0x00120089 (`FR` in SDDL), no bit of `Get-OZOAclWriter`'s 0x500D0156. A kept ISO with these permissions still has only the operator as a non-admin writer, so `TestKeptISO` marks it `Prepared` and nothing re-sets it (D15). Unit tests: "VM read access (D26)" (4 tests, `Get-VM`/`Get-VMDvdDrive` mocked, 0 calls; stubs if Hyper-V's module is absent) and the exact-rule check in "Staging and the operator (D9)" via `Get-RuleText`/`Get-ExpectedRuleText`. Against 1.0.2's script, 4 of them fail (the D6/D7 and hard-link regressions pass, as they should). **Verified** 2026-12-19.
- PaulBlart's scope look (2026-12-19): Informational. Read only, no writer added, set before the move, so D11 holds; the gain is reading lab ISOs after a VM escape. Revisit if an ISO ever carries a real secret.
- **D11 tests:** the hard-link test makes the fake oscdimg write the ISO, applies `Set-Acl` for real through .NET (`Set-OZOTestFileAcl`), and its move mock swaps the moved ISO for a hard link to a victim file; the victim's SDDL must not change (old script: it did). Junction tests use real junctions in the TestDrive; the test helpers move folders with `[System.IO.Directory]::Move`, because `Move-Item` is mocked in the whole Describe. The fake explorer.exe needs `ExecutablePath`, and `GetOwnerSid` returns its `OwnerSid`. The `GetOtherWriters` mask (0x500D0156) is checked one bit at a time via SDDL ACEs (10 write bits warn, 8 read bits don't). **Verified** 2026-12-07: 97/97 on 7.6.10 and 5.1, exit 0; PSSA 0.
