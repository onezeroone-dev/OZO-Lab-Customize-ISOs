# Decisions

Append-only. Newest at the bottom. To change a decision, add a new entry that
supersedes the old one, and note that in the old entry.

## D1: Work on branch development for onboarding (2026-12-04)

- **Decision:** Onboarding work (agent documentation, the onboarding plan, and the follow-up review, documentation and test work) happens on the `development` branch.
- **Alternatives:** A dedicated onboarding branch; working on `main`.
- **Why:** Decided by the human 2026-12-04. The human squash-merges feature branches into `main`.
- **Revisit if:** The human asks for separate branches per milestone.

## D2: Default folder C:\ozo-lab with a C:\ozo-ad-lab fallback, released as 2.0.0 (2026-12-05)

- **Decision:** Without `-OZOADLabDir`, the script uses `$Env:SystemDrive\ozo-lab`, or `ozo-ad-lab` if only that exists (logged). An explicit path is used exactly. New alias `-OZOLabDir`. It ships with the OZO Lab rework as 2.0.0 (first planned as 1.1.0).
- **Why:** The new prerequisites script extracts to `C:\ozo-lab`, so the flow breaks without it. The human chose 2.0.0 for every lab script to signal that 1.x operators may need to start from the beginning. The repo keeps its name until Linux elements are added.

## D3: Fix the remaining safety defects in this release (2026-12-05)

- **Decision:** Besides honouring `-WhatIf` and checking oscdimg's exit code and quoting (done 2026-12-05), this release also fixes: an ISO left mounted after a failure, `Export-WindowsImage` appending on rerun, and the exit code always being 0.
- **Why:** Decided by the human; the lab rebuild will exercise this script.

## D4: Author address and licence wording (2026-12-05)

- **Decision:** `.AUTHOR` becomes `Andy Lievertz <alievertz@onezeroone.dev>`, matching the rest of the family (it had an employer address). Licence wording is GPL-2.0-only, `Copyright (C) 2025-2026 Andy Lievertz`.
- **Why:** Decided by the human; Lawra recommended GPL-2.0-only.

## D5: Version 1.1.0, superseding D2's 2.0.0 (2026-12-05)

- **Decision:** This release is 1.1.0; the rest of D2 stands.
- **Why:** The human's final version plan (global OVERVIEW.md, "Versions, final"): only the OZO-Lab release takes v2.0.0, as the signal for the whole lab; new software starts at 1.0.0 and updated software gets a minor bump.

## D6: An existing ISO is skipped, and the run exits 0 (2026-12-05)

- **Decision:** On a rerun, a custom ISO that already exists is reported as skipped, not as a failure, and the run exits 0 if nothing else failed.
- **Alternatives:** Keep 1.1.0's development behaviour: an existing ISO fails validation, so the run exits 1 and the operator must delete the old ISOs to rebuild. Rejected.
- **Why:** The 1.0.x README promised existing ISOs are skipped, and backwards compatibility comes first; anyone rerunning the whole customization flow shouldn't see a failure. Commela found the change during the step 4 docs pass; the human decided.
- **Status:** Built by Pshelly 2026-12-05 with 4 tests that fail on the old code; README, help and CHANGELOG match.

## D7: A rerun unblocks the custom ISO in Downloads before skipping it (2026-12-05)

- **Decision:** When a rerun finds a custom ISO already in Downloads, it runs `Unblock-File` on it before reporting it skipped. If that unblock fails, the ISO isn't reported as skipped and the run exits 1. An unblock failure right after the move gets its own message, not "Failed to move". Both messages give the exact `Unblock-File -LiteralPath '<path>'` command.
- **Alternatives:** document the old behaviour as a known edge case (a rerun reported a still-blocked ISO as skipped, exit 0).
- **Why:** The human accepted the edge case only if there was no simple fix; there was one (one idempotent call). D6 still holds: a clean rerun with both ISOs present skips both and exits 0.
- **Status:** Built by Pshelly 2026-12-05 with regression tests that fail on the old code; Commela reviewed the wording; Contesta's final run was green and sound.

## D8: Mount each evaluation ISO in the lab's Mount folder, not to a drive letter (2026-12-07)

- **Decision:** Each source ISO is mounted with `Mount-DiskImage -NoDriveLetter` and its volume attached with `mountvol` at `<lab>\Mount\<source ISO base name>` (`Mount\microsoft-windows-client-evaluation`, `Mount\microsoft-windows-server-evaluation`). The mount point is removed (`mountvol <folder> /D`) and its empty folder deleted before the image is dismounted, on success and in `Finally`. Before mounting, a stale mount point (the folder is a reparse point) is removed and an image that is still attached is dismounted, each with a message; a non-empty ordinary folder there is refused, never deleted. A missing `Mount` folder fails validation with a message pointing at `ozo-lab-implement-prerequisites -Customization`; this script doesn't create it.
- **Why:** The human's decision. The Mount folder was always meant for this: a drive letter appears in Explorer, people click it, and an Explorer handle then makes the dismount fail. `Mount` sits in the admin-only lab folder, and the sub-folder inherits that ACL. A sub-folder (not `Mount` itself) is the mount point so `Mount` stays an ordinary folder, which OZO-Lab-Implement-Prerequisites's reparse-point check accepts.
- **Missing Mount: fail, not create** (Pshelly's recommendation, consistent with this script's handling of every other lab folder): Implement-Prerequisites creates `Mount` with the admin-only ACL and owner (its D19), and both old and new prerequisites scripts create it. Creating it here would mean either duplicating that ACL logic or making a folder with whatever the parent gives. The human may revisit.
- **Alternatives:** `Add-PartitionAccessPath` (an ISO's CD-ROM volume has no partition, so it doesn't apply); `Win32_Volume.AddMountPoint` through CIM (works for adding, but CIM has no matching remove, so removal would still need mountvol or P/Invoke); `SetVolumeMountPoint` through `Add-Type` P/Invoke (compiles C# at run time, harder to read). mountvol does both directions, ships with Windows, behaves the same from 5.1 and 7, and is called by full path through `Start-Process -PassThru` so its exit code is checked.
- **Approved:** the human approved the sub-folders and the fail-on-missing-Mount recommendation on 2026-12-07.
- **History:** git history (`git log -S Mount`) shows `Mount` was used in 0.1.0 only as the DISM mount folder for `Mount-WindowsImage` (RSAT injection), removed in 1.0.0; the evaluation ISOs were always mounted to drive letters. Nothing to reuse beyond the folder.

## D9: Build without writing into `Builds`; warn on a loose legacy folder (2026-12-07)

- **Decision:** Part of the operator-access design (global OVERVIEW.md, "Operator access to the lab folder"; Implement-Prerequisites D20). The operator can now edit `Builds\Client` and `Builds\Server` unelevated, so this script must not run elevated writes, moves or deletes inside them, where a planted junction could redirect them. PaulBlart's design: refuse any reparse point in `Builds\<X>`, copy the operator's files into a fresh admin-only staging folder without following links (for example `robocopy /XJ /SL`, exit codes 0-7 are success), walk the staging folder for reparse points, then mount, copy the ISO, move and export the WIM and run oscdimg there; write the WIM to `WIM\<edition>` and the ISO to `ISO\`; delete the staging folder at the end. On name clashes the ISO's files still win (the human). A lab folder that grants write to anyone but Administrators, SYSTEM and the operator (the legacy `C:\ozo-ad-lab`) gets a warning, not a refusal (the human; D2 compatibility). The ISOs go to the operator's Downloads (desktop SID's profile), not the elevated account's (the human).
- **Staging, not locking (the human, 2026-12-07):** the human first proposed locking `Builds` during the build to save disk, then chose staging, which uses no more disk than today (the ISO contents are already copied into `Builds`; staging moves that copy and deletes it).
- **Built 2026-12-07** (Pshelly; merged into development 2026-12-07). Staging is `<lab>\Mount\<label>.staging` (same volume as the lab, admin-only parent; created with its own protected ACL in one call and checked). A leftover is removed first unless it is or holds a reparse point. robocopy `/E /XJ /SL`, exit ≥ 8 fails; the copy is walked again for reparse points. `Builds` and `Builds\<X>` themselves are checked too. The moved ISO gets its permissions reset to inherit from Downloads (a same-volume move keeps the lab's ACEs). Operator = explorer.exe owner (as in Implement-Prerequisites); Downloads = `Win32_UserProfile.LocalPath\Downloads`, falling back to the elevated account's with a warning (a redirected Downloads folder isn't followed). Legacy warning: any Allow ACE on the lab root (inherited included) with a write right for a SID other than Administrators, SYSTEM, CREATOR OWNER, OWNER RIGHTS or the operator.

## D10: Keep "Press any key to boot from CD or DVD" (2026-12-07)

- **Decision:** The custom ISOs keep the standard boot prompt; Dinny's no-prompt boot (`efisys_noprompt.bin`) is declined.
- **Why:** The human's choice after the 2026-12-07 rebuild. Without the prompt, every restart during installation would boot the DVD again and restart Setup, unless Create-VMs also boots from the hard disk first; two coordinated changes for one key press. The READMEs already tell installers to press a key.
- **Revisit if:** Create-VMs changes its boot order for another reason.

## D11: PaulBlart's D9 findings F1 and F3 (2026-12-07)

- **F1 (Medium), decided by the human as recommended:** the ISO is unblocked and given its final, explicit, protected ACL (operator, Administrators, SYSTEM: Full; nothing inherited) while it is still in the lab's `ISO` folder, then moved to Downloads; no ACL or unblock is ever applied by path after the move (`InheritAccess` is gone). The build refuses (before building, and again just before the move) when Downloads or any folder above it is a reparse point; a rerun's unblock of an ISO already in Downloads is refused the same way (exit 1, not skipped). `Move-Item` without `-Force` fails rather than replace a file that appeared. Behaviour change: the ISO no longer inherits Downloads' permissions. Residual (Low, accepted): a parent swapped to a junction between the last check and the move puts the ISO elsewhere; it carries its own protected ACL. Same-volume move keeps the ACL (**Inferred**); on a cross-volume move the copy likely inherits Downloads' ACL (**Inferred**).
- **F3 (Low), the human's choice:** only `$Env:SystemRoot\explorer.exe` processes identify the operator; several accounts in the session means refuse (Error, exit 1, nothing built), naming each account and SID. One check, `[Main]::TestSidFormat` (`^S-1-[0-9-]+$`), used for the owner SID and before the `Win32_UserProfile` filter.
- **Not doing F2** (hard links in Builds; accepted by the human).

## D12: A new repo and script name, covering Linux too (2026-12-09)

- **Decision (the human):** this repo, seeded from OZO-AD-Lab-Customize-ISOs, is the going-forward customizer. The script becomes `ozo-lab-customize-isos`, 1.0.0, new GUID, and will also bake OZO-Lab's kickstart and preseed into the AlmaLinux and Debian ISOs. The old repo is archived when the updated lab is published. Supersedes D5 (1.1.0 under the old name).
- **Why:** `ozo-ad-lab-customize-isos` 1.0.1 is on the PowerShell Gallery and its page links to the old repo, which must not be renamed.
- **Also (the human):** an optional parameter takes a local path to an SSH public key and bakes it into that operator's ISOs; without it, no key. Design in the linux-isos plan, step 3a.

## D13: Windows build folders renamed; Linux ISO names (2026-12-09)

- **Decision (the human):** `Builds\Client` and `Builds\Server` are now `Builds\Windows Client` and `Builds\Windows Server`, beside `AlmaLinux` and `Debian`. `[Main]::ResolveBuildDir` still uses an old name when only that exists, because a `C:\ozo-ad-lab` from an earlier version has it.
- **Also:** the Linux originals are `<lab>\ISO\almalinux.iso` and `debian.iso`; the finished ISOs are `OZO-Linux-Lab-AlmaLinux.iso` and `OZO-Linux-Lab-Debian.iso`. A plain `almalinux.iso` in Downloads was rejected: an ISO that erases a disk shouldn't look like an ordinary installer.
- The old repo was archived early, the same day (D12 said at publication).

## D14: Linux ISO answers, Windows ISO names, and keeping a finished ISO (2026-12-10)

- **Decision (the human):** the six answers in the linux-isos plan ("For the
  human to decide: answered"), and decision 12 there, the Windows ISOs' names.
- **Decision (the human):** a finished ISO that can't be saved to *Downloads*
  is kept in the lab's `ISO` folder and reported, so the processing time isn't
  wasted; `-AD` with a key says the key was ignored. Both built 2026-12-10 (D15).
- **Alternative:** delete and rebuild (Pshelly's first build).

## D15: How a finished ISO is kept and saved later (2026-12-10)

- **Decision (the human, D14):** keep it in `<lab>\ISO\`, say where and why, exit 1; the next run retries. The rest is Pshelly's design, **for PaulBlart to review**.
- **Finished or partial:** where it is tells. `PublishISO` renames an ISO into `ISO\` only when complete (Mount and ISO on one volume), so one there is finished. No marker file. `TestKeptISO` refuses if `ISO\` or `Mount` is a reparse point, which could turn that rename into a copy. Same name in `ISO\` and Downloads: neither is touched, exit 1, because a cross-drive move killed midway leaves that.
- **Trust:** nothing elevated touches the kept ISO unless it is an ordinary file, not a link, and the lab folder and `ISO\` can be changed by nobody but Administrators and SYSTEM (the operator counts as somebody), and the ISO by nobody else but the operator. Otherwise it's left there, exit 1. So a legacy `C:\ozo-ad-lab` keeps the ISO but never moves it: a planted hard link would otherwise get the operator's full control through `Set-Acl`.
- **Permissions on the kept ISO:** left as they are. If the failed run had already given the operator full control, the next run skips the unblock and permissions (both done, in that order) and only moves it, so nothing is set by path on a file the operator can change. Locking it again was rejected: that is itself an elevated `Set-Acl` by path after the operator had access.
- **Keys:** with `-PublicKeyPath`, an existing Linux ISO still fails the run, a kept one included; the message says to run without it to save the kept one. Without it, a kept ISO is saved and the message says it may hold a key.
- **Behaviour change:** an ISO found only in `ISO\` was skipped with exit 0; now it's saved, or the run exits 1.
- **Residual:** between the check and the move, an operator who already has full control of the kept ISO could replace it with a symbolic link (needs the symbolic-link privilege or Developer Mode); a move on one drive moves the link itself, a move between drives might copy its target. The first run's move has the same window.

## D16: PaulBlart's review findings (2026-12-10, the human)

- **F1, fix:** `Move-Item` follows a folder or junction that has the ISO's name; use `[IO.File]::Move`.
- **F2, accepted (Low):** *Downloads* swapped for a junction between the check and the move. Earlier reasoning ("the file name is fixed", Implement-Prerequisites D21) was incomplete: a junction to `\RPC Control` plus an object-manager symlink can choose the full destination name, so a won race could plant a file in an admin folder. Accepted anyway: a window of milliseconds, and the attacker must already run code as the operator. A real fix means not moving the ISO at all. (Re-accepted with more known: D20.)
- **F3, accepted (Low):** `TestKeptISO` doesn't check who owns the lab folder, `ISO\` or the ISO, nor whether the lab folder is a link. Implement-Prerequisites refuses an untrusted owner. Optional later fix: about 5 lines.
- **F4, warn and don't stop:** an ISO already in *Downloads* that came from the internet. Operators may have got it from an intranet site where a colleague (the "customizer") put it. The human suggested "maybe" an "are you sure?" question; the consultant recommends the warning alone, because a question would hang or fail unattended runs. The warning shows only once, because the skip unblocks the ISO; the human kept that (2026-12-10).
- **F5, fix:** refuse a network path for `-LabPath`. A local link to a network share still passes, and is **accepted**, like F3 (the human, 2026-12-10).
- **I1, I3, I4, accepted:** a kept ISO swapped for a link; a key file that links to a network path; OZOLogger loaded by minimum version.

## D17: A folder with a finished ISO's name is an error (2026-12-10, the human)

- **Decision:** a folder, or a junction or link to one, in *Downloads* with a finished ISO's name fails that ISO, exit 1; it was "Skipped", exit 0. A file is still skipped (D15).
- **How:** `TestISOName` runs first, for every ISO, key or not, so it wins over D15's "in both places" message; a kept ISO stays in `ISO\` and is saved once the folder is gone.
- **Not covered:** a symbolic link to a *file* with that name is still skipped, as before.

## D18: -Confirm asks once per ISO (2026-12-10, the human)

- **Decision:** with `-Confirm`, one prompt per ISO; nothing after it prompts, the cleanup included.
- **A declined ISO** (the rule from before, kept): logged as Information, "results: not built, because -WhatIf was used or the confirmation was declined.", never Success, and it doesn't make the exit code 1.
- **How:** `OzoISO`'s and `OzoLinuxISO`'s constructors set `$ConfirmPreference = "None"` for themselves and what they call. Not in `Main`, where it would also silence the prompts that an operator's own `$ConfirmPreference` asks for (**Inferred**).

## D19: The ISOs erase the disk without asking (2026-12-10, the human)

- **Accepted:** a customized ISO, Windows or Linux, erases the first disk of the computer it boots, without asking. The README and SECURITY.md warn about it.

## D20: D16 F2, the move race, accepted again (2026-12-10, the human)

- **What was new (PaulBlart, inferred, not tested):** the ISO gets the operator's Full Control (D11) before the move and keeps it, so a won race leaves a file in an administrator-only folder that the operator can rewrite. Low, perhaps Medium where the operator is a standard user.
- **Decision:** accepted. The operator keeps Full Control of the finished ISO.
- **Why:** read-only would add friction for every operator, against a very unlikely attack. The rule is the OZO Lab `OVERVIEW.md`'s "Security against friction".

## D21: AlmaLinux's installer gets its address on the boot line (2026-12-12)

- **Decision (Linny; the human kept the duplication, 2026-12-12):** the AlmaLinux GRUB line carries `ip=172.16.1.3::172.16.1.1:255.255.255.0:::none nameserver=1.1.1.1`, because Anaconda brings the network up from the kernel line before it reads the kickstart's `network` line; without DHCP it couldn't reach the repo. Debian needs nothing: its installer reads the preseed in the initrd before `netcfg`.
- **Alternative rejected:** read the address from OZO-Lab's kickstart at build time, so it's written once. That changes what the script does; a unit test instead fails if the two disagree.
- **Revisit if:** the lab's address plan changes, or the kickstart lists more than one name server (the boot line takes one per `nameserver=`).

## D23: Keep the help description short; detail goes in .NOTES (2026-12-13)

- **Decision:** `.DESCRIPTION` holds a short summary (what the script builds, what to run first, exit codes); how each ISO is built and saved, and the failure handling, are in `.NOTES`. A unit test keeps the description under 4000 characters. Released as 1.0.1, because v1.0.0 is an immutable GitHub release.
- **Why:** the PowerShell Gallery takes a script's `.DESCRIPTION` as its package description and refuses one over 4000 characters (1.0.0 was 5573).
- **Alternatives:** cut the detail (loses documentation `Get-Help -Full` still shows); move it to the README only (help would lose it).
- **Revisit if:** the Gallery changes the limit, or PowerShellGet starts using another field.

## D22: Handing over the customized Linux ISOs (2026-12-13)

- **Decision (Lawra's pre-release pass; the human, 2026-12-13):** the README says the Linux ISOs contain GPL software and are no longer official AlmaLinux or Debian images. Within your own organisation, hand them over as needed (the GPL FAQ: that isn't distribution). Outside it, check what the GPL requires, including source code or a written offer of it with each copy, and don't present them as official releases (the distributions' trademark policies don't allow it). For anyone else, the simpler way is to build their own with the script. Don't publish them.
- **Why:** the ISOs carry the kernel, GRUB and installer binaries (GPLv2 section 3), and the distributions' installer artwork; AlmaLinux allows its marks only on bit-for-bit official copies. Operators who build ISOs for themselves see no extra step.
- **Alternatives rejected:** no Linux note (the section said "give them to whoever installs the lab" with no limit); publishing the ISOs (would need source offers and replaced artwork, or permission from both projects).
- **Revisit if:** the lab ever publishes ISOs, or the hand-over between roles crosses organisations.## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)## D24: Use the shared OZO and OZOFiles functions; refuse a linked Downloads folder (2026-12-16)## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)- **Decision (the human, Orchestrator function consolidation Phase 2):** 1.0.2 replaces the script's own copies with OZO 1.10.0 and OZOFiles 1.3.0 functions and requires both. Three choices were the human's: (1) when the desktop account isn't the running account and `Get-OZOUserDownloadsPath` refuses its *Downloads* folder as a link, or as unreadable, the script builds nothing, names the folder and exits 1; the script has no Downloads path parameter to suggest; (2) the staging folder is created with `New-OZODirectoryWithSecurity`, which closes OZOFiles review #5's staging race, and the read-back now uses `Test-OZOAdminOnlyAcl -RequireAdminOwner`; (3) rule L4 (OZO module review B): never write or download straight into the desktop user's *Downloads*. The script already complied: ISOs are built in `Mount`, finished in `ISO\` (admin-only), given their ACL there, and only then moved, after a fresh link check of *Downloads* and its parents.## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)- **Behaviour changes, all recorded in the CHANGELOG:** the early refusal above (1.0.1 read through the link with `Test-Path`, then refused each ISO; with a dangling link it fell back to the running account's folder); the staging folder is refused under any reparse point, a drive mounted in a folder included; a non-admin owner now counts as a writer in the lab-folder warning and the kept-ISO check (`Get-OZOAclWriter`, OZOFiles review finding 2).## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)- **Not done, left for the human:** making `TestMountFolder` refuse a `Mount` that isn't admin-only and admin-owned (OZOFiles consolidation notes, review #5's second half). A `C:\ozo-ad-lab` from earlier versions inherits its permissions from the drive, and the script deliberately still builds from it with a warning, so that check would break a supported layout. The staging folder itself is now safe without it.## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)- **Running account's own linked Downloads:** unchanged; each ISO is still refused by `TestDownloadsFolder` before it is built, as in Create-VMs 1.0.1.## Shared module functions (Pshelly, 2026-12-16; 1.0.2, D24)

- **What the script takes from the modules:** OZO 1.10.0 `Get-OZODesktopUserSid`, `Get-OZOUserDownloadsPath`, `Resolve-OZOAccountName`; OZOFiles 1.3.0 `Get-OZOReparsePoint`, `Get-OZOAclWriter`, `Test-OZOAdminOnlyAcl`, `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`. `[OzoISOBase]::TestReparsePoint`, `FindReparsePoint` and `GetWriterSids` stay as one-line wrappers (Boolean, first path or "", SID strings) over the module functions; `GetWriterSids` keeps `Get-Acl` in the script and passes `-AclObject`, so an unreadable ACL still throws from the script. The older entries below that name `GetDesktopSids` and the other removed methods describe what the module functions now do.
- **Tests need the sibling repos:** `Tests/Support/OZOTestModules.ps1` imports the development OZO, then OZOFiles, from `..\OZO-PowerShell-Module` and `..\OZOFiles-PowerShell-Module`, throws if either is missing, older or another copy is loaded, and loads an OZOLogger stand-in (real GUID) only if no OZOLogger 1.1.0+ is installed. The CIM mocks are `-ModuleName OZO`. Child processes in the tests import the same three modules by path (`$script:ChildImports`), with `$WhatIfPreference` and `$ConfirmPreference` off around the import. `Tests/Unit/Requires.Tests.ps1` checks the `#Requires` minimums and exit codes in a `-File` child of each edition (**Verified** 2026-12-16 on 5.1 and 7).
- **A global function shadows a cmdlet inside a module:** the module's `Get-Acl`, `Get-CimInstance` and the like resolve to a global function of that name first, so the confirmation child's global `Get-Acl` fake also answered `New-OZODirectoryWithSecurity`'s read-back. The fake returns the real ACL when its caller is `OZOFiles.psm1` (**Verified**: the run failed with an ACL mismatch until then). Pester mocks without `-ModuleName` don't reach module calls; mock `-ModuleName OZO` or `OZOFiles` for those.
- **`[String](empty pipeline)` returned from a `[String]` class method came back `$null`, not ""** (**Verified** on 7, `FindReparsePoint`): return "" explicitly.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)