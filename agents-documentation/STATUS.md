# Status: resume here

**ISO customizers plan approved (the human, 2026-12-22):** This repo keeps its name, parameters, output and exit codes, but is slimmed to call OZO-Customize-Windows-ISOs and the new public OZO-Customize-Linux-ISOs (step 5a's characterization tests are done, 2026-12-25). Unchanged means exit codes, file names and locations, ACLs and message levels; wording may change (H10). Its PowerShell Linux ISO patcher is retired once rebuilt ISOs pass the same live Hyper-V Gen2 installs (H1). The Linux engine always runs unelevated in WSL; the elevated lab starts it as the desktop user (H3). Plan: `~/Git/Orchestrator/claude/plans/ozo-systems-automation-iso-customizers-plan-1.md` ("The human's answers" and "Revised order of work"); progress in `claude/global-projects/ozo-systems-automation/STATUS.md`, step 5. This repo's own next steps below wait on that plan.

Last handoff: 2026-12-26, fifth session (housekeeping only; before it, fourth session: v1.2.1 released, on the Gallery and verified; the install test from the real Gallery passed; Contesta's F1 closed, green and sound)

**Released: v1.2.1** (2026-12-26, PR #6, merge `b857693`,
https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.1;
**on the PowerShell Gallery, signed and verified** the same day, and the
install test from the real Gallery passed, LOG.md): exact module versions,
OZO 1.11.0, OZOLogger 1.2.2 and OZOFiles 1.4.0 (D33, D34). Before it: v1.2.0
(2026-12-25; multi-file `-PublicKeyPath`, GPL-3.0-only).

**`Tests/Unit/Characterization.Tests.ps1`** (69 tests, ISO plan step 5a) pins
the outward contract at the script's boundary; its header names the five
sites 5a/5b may re-point. Contesta found it fit for 5a (2026-12-25).

`ozo-lab-customize-isos.ps1` builds the two Windows ISOs and the AlmaLinux and
Debian ones for OZO Lab (global project:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`). History: [LOG.md](LOG.md).
**1.1.0 (D26, 2026-12-19) is finished and proven;** its text is in [HISTORY.md](HISTORY.md).

**Tests:** `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and the 5.1
equivalent (commands in [KNOWLEDGE.md](KNOWLEDGE.md)); Live tests need
`$Env:OZO_LIVE_TESTS = "1"` (README). Last official run: Contesta,
2026-12-26, 523 passed, 4 skipped, exit 0 on 7.6.11 and 64-bit 5.1;
PSSA 0; `Requires.Tests.ps1` from 32-bit 5.1 27 passed, 0 skipped. **Green and
sound**, F1 closed. Report:
`~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-post-1.2.1-test-fix.md`.

## Blocker

None.

## Next steps

- **Official runs always pass `-ExpectedSkipped`** (Contesta): 4 on this host now, 6 once OZOLogger 1.2.2 is installed for all users, 0 from 32-bit 5.1. Without it her mutant M4b (the older fake equal to the exact pin) stays green.
- **Mutate a scratch copy, never the repo's pins file** (Contesta's note).


**From the threat model session of 2026-12-26** (documentation only; these come before the numbered steps below):

- **Commela:** match `SECURITY.md` to the agreed [THREAT-MODEL.md](THREAT-MODEL.md) (agreed 2026-12-26). The points to check are in `~/Git/Orchestrator/claude/reviews/2026-12-26-paulblart-ozo-lab-customize-isos-member-model.md`, "For Commela".
- **Record slips to fix (documentation only):** the report's "The record against itself and the code" (D27 reads as built but isn't; D23 before D22; D16 F3's owner half closed by D24; D4 says GPL-2.0-only).

0. **Optional, the human:** the Hyper-V live test with the opt-in (creates
   and removes a throwaway VM; auto mode refused it for an agent):
   `$Env:OZO_LIVE_TESTS = "1"; Invoke-Pester -Path .\Tests\Live\VMReadAccess.Live.Tests.ps1 -TagFilter HyperV -Output Detailed`.
1. **In ISO plan step 5a/5b, fix the `OzoISO` constructor's missing `Catch`** (the human, 2026-12-25, D31): `ozo-lab-customize-isos.ps1`, the `OzoISO` build block is `Try`/`Finally` with no `Catch` (unlike `OzoLinuxISO`), and `TestISOName` and `TestExistingISO` run outside any `Try`; after the fix an unexpected exception fails only that ISO, later ISOs still build, results are logged, exit 1. Add a test that fails on the old code, and a CHANGELOG row.
2. **Step 5a itself** waits on OZO-Customize-Windows-ISOs' windows part
   (global project STATUS, ISO customizers). The characterization file's
   "Build inputs" tests pin `WIM\<edition>\install.wim` and index 1/2: if
   the Windows tool keeps the WIM elsewhere, that's for the human, not a
   test to delete. Counts in `Assert-CharResult` go beyond H10; a
   count-only change is the consultant's call.

Older items below are optional; ask the human which, if any.

3. **Elevated Live set**, only when the human opens an elevated session:
   `$Env:OZO_LIVE_TESTS = "1"; Invoke-Pester -Path .\Tests\Live -Output Detailed` (it also creates the
   HyperV test's throwaway VM). MountFolder's fixed constructor call is
   verified only unelevated.
4. **Optional, Lawra:** a look at the new `SECURITY.md` sentence on what the
   ISOs contain (Commela's suggestion; the consultant judged it unneeded).
5. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
6. **Linny** builds both hands-off plans (`plans/`).
7. **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an
   elevated check of what `Test-Path` does with a mount point whose image is
   gone.

## Done but unverified

- A real elevated run that builds the Windows ISOs, or keeps an ISO and saves
  it later; the elevated Live set.
- The D26 entries on Generation 1 VMs (IDE DVD), on ISOs on another volume
  and on Windows Server hosts (tested only on Windows 11, Generation 2, SCSI).
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

- Out of scope, wording only: with no lab folder at all, each Linux ISO's
  Error says `Builds\AlmaLinux does not exist, because the lab folder is
  from an earlier version of the lab`, misleading when the folder simply
  doesn't exist. Fix in 5a/5b if the wording is touched (H10 allows it).
