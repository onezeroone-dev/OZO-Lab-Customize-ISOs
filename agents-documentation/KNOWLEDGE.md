# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

## Environment and commands

- **Unit tests** (unelevated), from the repo root: `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1`. **Verified** 2026-12-05: 14/14 on PowerShell 7.6.10 and 5.1, exit 0 (Pshelly, rerun by the consultant); 29/29 on both after the step 4 changes (D6 and the new write-up URLs; the consultant and Lawra reran it); 35/35 on both, exit 0, after Pshelly added the SourceIndex and failure-path tests from Contesta's audit (2026-12-05); 38/38 on both, exit 0, after the unblock fix (an unblock failure after the move gets its own message; a rerun unblocks the ISO it finds in Downloads before skipping it, and an unblock failure there is reported with exit 1). The three new regression tests fail on HEAD (proven by mutant, 2026-12-05). 39/39 on both, exit 0, after `Test-Path` (oscdimg, source ISO, build folder) and the ISO `Move-Item` switched to `-LiteralPath`; a test host whose root ends in ` [1]` fails on the old code (mutant, 2026-12-05). `Copy-Item -Path <drive>:\*` keeps `-Path` on purpose (the wildcard is the point; the root is a drive letter). The general `-LiteralPath` and `Start-Process` facts are in `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md` (moved 2026-12-05). The runner now writes a warning naming each skipped test and its reason; skips don't change the exit code. Lint: `Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1`, 0 findings. Contesta's final official run (2026-12-05) was **green and sound**, 39/39 on both editions. After D8 (mount in `Mount`, 2026-12-07): **50/50 on 7.6.10 and 5.1, exit 0**; PSSA 0 (Pshelly). The 11 new Mount tests fail on the pre-D8 script (new suite run against `HEAD`'s script: 39 passed, 11 failed, exit 11). Contesta hasn't audited them yet. After Contesta's 2026-12-08 gap (Pshelly, 2026-12-08): still **98/98 on 7 and 5.1, exit 0; PSSA 0**. The two-accounts refusal test now uses SIDs that translate on any machine (the current user and `S-1-5-18`), computes the expected names with `SecurityIdentifier.Translate([NTAccount])` (locale-safe), asserts each name differs from its SID, and pins `"<NameA> (<SidA>) and <NameB> (<SidB>). The script can't tell…"` whole. Mutants "SID in place of the name" (survived the old test, 98/0) and "no translation" (the old refusal test passed) now fail it. The lab-folder warning test no longer pins English "NT AUTHORITY\Authenticated Users"; it translates `S-1-5-11` the same way. Contesta hasn't audited them yet.
- Superseded lint result, kept for history (use the command with the settings file above): `Invoke-ScriptAnalyzer -Path .\ozo-ad-lab-customize-isos.ps1` without settings. On 2026-12-04: 8 Information-level `PSAvoidTrailingWhitespace`, nothing at Warning or Error. **Verified** (PSScriptAnalyzer 1.25.0, PowerShell 7.6.10). Weak evidence: class method bodies get little analysis. **Inferred**.
- The script parses without errors. **Verified** (2026-12-04, PowerShell parser).
- Local tooling: Pester 6.2.0, PSScriptAnalyzer 1.25.0, OZO 1.7.0 (2026-12-04), OZOLogger 1.2.1 (2026-12-10). **Verified**.
- A real run needs elevation, the ADK's `oscdimg.exe`, both evaluation ISOs (about 10 GB together) and tens of GB of free space. **Inferred** from the code.

## Linux ISOs and the rename (Pshelly, 2026-12-09; read before the older entries below)

Older entries below use the old script name, `-OZOADLabDir` and pre-rename line numbers.

- **Classes:** `OzoISOBase` (shared: staging, link checks, existing-ISO check, saving), `OzoISO` (Windows) and `OzoLinuxISO` inherit it; `OzoISOPatch` patches any `Stream`; `OzoPublicKey` is bytes in, lines and fingerprints out. The pins, menus and paths are one table, `[OzoLinuxISO]::GetDefinitions()`.
- **Both real ISOs, patched through `OzoISOPatch` unelevated (Verified):** byte-identical on 7 and 5.1, 5.8-9.7 s each with checks; mounted in WSL with Rock Ridge, Joliet and plain ISO 9660, only the menu and the repointed file differ; `cpio` lists `ks.cfg` / `preseed.cfg`, same bytes as OZO-Lab's. With no key: AlmaLinux SHA-256 `9648e03b...7b882`, Debian `c74dc452...8e1a1` (they change with the build files).
- **An ISO in `ISO\` is always finished:** an unfinished one is never there (Windows builds to `Mount\<label>.partial.iso`, Linux in staging), and a finished one that can't be saved in Downloads is kept there for the next run to save (D15).
- **`-PublicKeyPath`'s empty check is in the script's body,** not `[ValidateNotNullOrEmpty()]`: with `-AD` only the parameter must be ignored, even empty.
- **An ECDSA key that isn't a point on its curve passes** the customizer's check (as does any damaged key of the right shape); the installers' `ssh-keygen` refuses it. OpenSSH's own `ssh-keygen -l` refused the tests' counted-up ECDSA points (Verified).
- **Nothing in `OzoPublicKey` passes the file's content to a cmdlet:** module logging (event 4103) would record it.
- **Tests:** `Tests/Support/OZOTestISO.ps1` writes a 40-sector ISO from the standard and generates keys at run time. Dot-sourcing the same script copy that other tests run with `&` made a later run fail with "Unable to cast object of type 'OzoLinuxISO' to type 'OzoISOBase'" (**Observed**, Pester 6.2, 7), so dot-sourcing tests use `classes.ps1`. Running the script three times in one session with `&` works on both editions (Verified).

## The D16 fixes (Pshelly, 2026-12-10)

- **Tests:** most tests run a copy of the script that moves ISOs with `Move-Item`, so it can be mocked; the real `[System.IO.File]::Move` calls are tested in `LinuxClasses.Tests.ps1` ("Moving an ISO"), with real folders and junctions. `network.ps1` is a copy that takes fixed drives for network drives, because a network drive can't be faked.
- **What the tests can't show:** whether `Flush($true)` reached the disk. The calls are checked in the script's text.
- **The download warning (F4) shows once:** the skip unblocks the ISO, which removes the mark, so the next run has nothing to warn about.

## Architecture and key facts

- Version 1.0.1 (`PSScriptInfo` and CHANGELOG agree). `#Requires -Modules @{ModuleName="OZO";ModuleVersion="1.7.0"},OZOLogger -Version 5.1 -RunAsAdministrator`. The only script in the family with `#Requires -Version`. **Verified**.
- One parameter, `-OZOADLabDir` (default `$Env:SystemDrive\ozo-ad-lab`). `[CmdletBinding(SupportsShouldProcess = $true)]`. **Verified**.
- `Main` builds two `OzoISO` objects; each constructor runs the pipeline: validate, `Mount-DiskImage`, copy contents into `Builds\<Client|Server>`, `Dismount-DiskImage`, move `sources\install.wim` to `WIM\<Windows Client|Windows Server>`, `Export-WindowsImage` one index back (client index 1, server index 2), `oscdimg.exe -u2 -udfver102 -t -l<label> -b<efisys.bin> <build dir> <output>`, move the ISO to `%USERPROFILE%\Downloads` and `Unblock-File` it. Results are only logged via OZOLogger; nothing is output and the exit code is always 0. **Verified** (lines 36-287).
- An ISO is skipped if the customised ISO already exists in Downloads only, and since D6 (2026-12-05) a skipped ISO doesn't change the exit code, so a rerun after a successful run exits 0. A skip in Downloads first calls `Unblock-File` (harmless on an unblocked file; checked on 7 and 5.1); if that fails, the ISO isn't marked skipped, the failure is logged and the run exits 1. A skip records "Skipped, because <path> already exists…" and sets `$Skipped` (`ozo-ad-lab-customize-isos.ps1:178-192; unblock in `UnblockISO`, :389-404`); exit 1 only for an ISO that was neither built nor skipped (`:129-130`). **Superseded by D15 (2026-12-10):** an ISO found only in the lab's `ISO\` folder is no longer skipped; the run saves it in Downloads, or leaves it, says why and exits 1. One in both places is left alone, exit 1. **Verified** (unit tests, Pshelly).
- Output names `OZO-AD-Lab-Windows-Client.iso` and `OZO-AD-Lab-Windows-Server.iso` in Downloads are the defaults consumed by OZO-AD-Lab-Create-VMs and checked by OZO-AD-Lab-Implement-Installation-Prerequisites. **Verified** (cross-reading).
- Server index 2 is assumed to be the edition the answer file expects (the OZO-AD-Lab repo has a catalog for `Windows Server 2025 SERVERSTANDARD`). **Inferred**; confirm in M1.

- **Live tests** (elevated, need the ADK): `Invoke-Pester -Path .\Tests\Live -Output Detailed` (5.1: `Import-Module Pester -MinimumVersion 5.5.0` first). They build a tiny ISO in `TestDrive`, mount it at a folder through the script's own methods, and simulate a stale mount point. Unelevated they skip with a reason (1 passed, 2 skipped on 7 and 5.1, 2026-12-07). **Not yet run elevated.**

## Mounting ISOs at a folder (D8)

- `Mount-DiskImage -NoDriveLetter` works **unelevated** on 7.6.10 and 5.1 for a UDF ISO built with oscdimg: no drive letter, `Get-DiskImage | Get-Volume` gives `DriveType CD-ROM`, `FileSystem UDF`, `Path \\?\Volume{GUID}\`; `Attached` goes True/False with mount/dismount. **Verified** 2026-12-07 (Pshelly, scratch ISO).
- `mountvol <folder> <volume>` and `mountvol <folder> /D` print `Access is denied.` and exit 1 unelevated; `/L` on an ordinary folder exits 1 with "not a reparse point". So mountvol sets a non-zero exit code on failure, and a quoted folder with a space, without a trailing backslash, parses correctly through `Start-Process -ArgumentList`. **Verified** 2026-12-07. That the elevated attach and remove work on the ISO's CD-ROM volume is **Inferred** (documented mountvol behaviour; the Live tests check it).
- `Add-PartitionAccessPath` doesn't apply: an ISO's volume has no partition. **Inferred** (Storage module design; not tried).
- A mount point whose image is gone (after a reboot or a dismount without `/D`) stays a dangling reparse point; `TestEntry` reads its attributes with `[System.IO.File]::GetAttributes` so it isn't followed, and `mountvol /D` removes it. **Inferred**; the second Live test checks it.
- Copying from the mount point uses `Get-ChildItem -LiteralPath | Copy-Item -LiteralPath`, because the lab path can contain `[` or `]`; the old `Copy-Item -Path X:\*` was safe only because the root was a drive letter.

## Pitfalls and fixes

- **`-WhatIf`:** before 1.1.0, `SupportsShouldProcess` was declared but `ShouldProcess` was never called. Since 2026-12-05 `ShouldProcess` gates each ISO, and a test covers it. With `-Confirm`, the inner cmdlets still prompt one by one (unchanged behaviour). **Verified** by the unit suite only.
- **`oscdimg` failure reported as success:** `Start-Process -Wait` (line 260) doesn't throw on a non-zero exit code, and the exit code isn't read. Fix: `-PassThru` and check `.ExitCode`. **Verified** (reading; documented `Start-Process` behaviour).
- **Paths with spaces break `oscdimg`:** the argument string on line 260 doesn't quote `$esbp`, `$cibd` or `$ciop`, so `-OZOADLabDir "C:\My Lab"` would fail. **Inferred**.
- **Partial-failure leftovers:** if a step after the copy fails, the build folder keeps the copied ISO contents and `install.wim` may sit in `WIM\`. A re-run then exports into an existing `install.wim`, and `Export-WindowsImage` appends rather than replaces. **Hypothesis**.
- If `Mount-DiskImage` succeeds but `Get-Volume` fails (line 176), the ISO stays mounted. **Verified** (reading).
- Unused value: the `$sourceIndex` property is never set. `CustomISOMountDir` is used since D8 (2026-12-07). **Verified** (reading).

## Developed expertise

- None yet beyond the observations above.

## Hypotheses to test

- DISM cmdlets (`Export-WindowsImage`) and `Mount-DiskImage` behave the same under PowerShell 7; the script only claims 5.1. **Hypothesis**.

## Staging (D9, built 2026-12-07 in worktree `operator-access`)

- **`mountvol /D` on a junction:** unelevated it prints "Access is denied." and exits 1, leaving the junction and its target untouched (Pshelly, scratch test, 2026-12-07, **Verified**). Elevated behaviour **unconfirmed**; the Live test `removes only the junction, never its target` checks that the target survives and prints what mountvol did.
- **Test doubles:** a filtered `Get-Acl` mock has no fallback in Pester 6, so a default `Get-Acl` mock reads the real ACL through .NET (a module-qualified `Get-Acl` inside the mock recursed and hung the run). The fail-closed `Invoke-CimMethod` mock removes the `InputObject` type, because the first mock fixes parameter types. Staging creation is swapped in the test copy for `Get-OZOTestStagingSecurity`, which records the requested ACL. **Verified**.
- Against `HEAD`'s script the new suite fails whole (the test copy throws when the staging-creation call is missing), so it proves "fails on old code" only bluntly. **Verified** 2026-12-07.
- A same-volume `Move-Item` keeps a file's existing ACEs instead of inheriting the new folder's. Since D11 the script relies on that: the ISO's protected ACL is set in `ISO\` and survives the move (`InheritAccess` removed). **Inferred** (documented NTFS behaviour).
- **D11 tests:** the hard-link test makes the fake oscdimg write the ISO, applies `Set-Acl` for real through .NET (`Set-OZOTestFileAcl`), and its `Move-Item` mock swaps the moved ISO for a hard link to a victim file; the victim's SDDL must not change (old script: it did). Junction tests use real junctions in the TestDrive; the test helpers move folders with `[System.IO.Directory]::Move`, because `Move-Item` is mocked in the whole Describe. The fake explorer.exe needs `ExecutablePath`, and `GetOwnerSid` returns its `OwnerSid`. The `GetOtherWriters` mask (0x500D0156) is checked one bit at a time via SDDL ACEs (10 write bits warn, 8 read bits don't). **Verified** 2026-12-07: 97/97 on 7.6.10 and 5.1, exit 0; PSSA 0.
