# Status: resume here

**ISO customizers plan approved (the human, 2026-12-22):** This repo keeps its name, parameters, output and exit codes, but is slimmed to call OZO-Customize-Windows-ISOs and the new public OZO-Customize-Linux-ISOs (step 5a's characterization tests are done, 2026-12-25). Unchanged means exit codes, file names and locations, ACLs and message levels; wording may change (H10). Its PowerShell Linux ISO patcher is retired once rebuilt ISOs pass the same live Hyper-V Gen2 installs (H1). The Linux engine always runs unelevated in WSL; the elevated lab starts it as the desktop user (H3). Plan: `~/Git/Orchestrator/claude/plans/ozo-systems-automation-iso-customizers-plan-1.md` ("The human's answers" and "Revised order of work"); progress in `claude/global-projects/ozo-systems-automation/STATUS.md`, step 5. This repo's own next steps below wait on that plan.

Last handoff: 2026-12-26, fourth session (v1.2.1 released, on the Gallery and verified; the install test from the real Gallery passed; Contesta's F1 closed, green and sound)

**Released: v1.2.0** (2026-12-25, PR #5, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.0; **on the PowerShell Gallery, signed and verified** the same day, LOG.md). Decisions D30 (single file keeps repeats) and D31 (Catch fix in 5a/5b); Commela's and PaulBlart's reviews done. It holds: multi-file `-PublicKeyPath` (D28, 2026-12-24);
the **GPL-3.0-only** switch (LICENSE, `.COPYRIGHT`, `.NOTES`, README,
CHANGELOG; 1.1.0 and earlier keep GPL-2.0-only) with four licence tests;
the D6p test gap closed; Live tests opted into with `OZO_LIVE_TESTS=1`
and failing, naming the requirement, when one is missing (D29); and
**`Tests/Unit/Characterization.Tests.ps1`** (69 tests, ISO plan step 5a):
the outward contract (exit codes, ISO names and locations, ACLs, D6, D7,
D15, D16, D17, message levels and order, pipeline output) pinned at the
script's boundary; its header names the five sites 5a/5b may re-point.
It also passes on 1.1.0 except the two array-key cases. **Contesta:
green and sound** for 1.2.0, and the characterization file fit for 5a
(2026-12-25, two rounds; mutants in LOG.md). The script itself is
unchanged since 2026-12-24.

`ozo-lab-customize-isos.ps1` builds the two Windows ISOs and the AlmaLinux and
Debian ones for OZO Lab (global project:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`). History: [LOG.md](LOG.md).
**1.1.0 (D26, 2026-12-19) is finished and proven;** its text is in [HISTORY.md](HISTORY.md).

**Tests:** `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and the 5.1
equivalent (commands in [KNOWLEDGE.md](KNOWLEDGE.md)); Live tests need
`$Env:OZO_LIVE_TESTS = "1"` (README). Last official run: Contesta,
2026-12-26, 523 passed, 4 skipped, exit 0 on 7.6.11 and 64-bit 5.1;
PSSA 0. Green and sound (details under Next steps).

## Blocker

None.

## Next steps

**v1.2.1 is released on GitHub (2026-12-26, fourth session: PR #6, merge `b857693`, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.1); **on the PowerShell Gallery, signed and verified** the same day (the consultant's nupkg check passed: dependencies `[1.11.0]`, `[1.2.2]`, `[1.4.0]`, signature, script equal to the tag; LOG.md). **Install test from the real Gallery passed** on the lab client (Windows PowerShell 5.1: `Install-Script`, and `Install-PSResource -Reinstall` with PSResourceGet 1.3.1; LOG.md).** The script requires exactly OZO 1.11.0, OZOLogger **1.2.2** and OZOFiles 1.4.0 (DECISIONS.md, D33 and D34). The README relies on `Install-Script` and has one PSResourceGet sentence (plan decision 10). The human confirmed that the test runner exits 1 on any failure, not the failure count. **Contesta's official run: green and sound** (2026-12-26): 520 passed, 4 skipped, exit 0 on 7 and 64-bit 5.1; `Requires.Tests.ps1` from 32-bit 5.1 24 passed, 0 skipped (every refusal case ran, which closes her earlier gap); PSSA 0; `Characterization.Tests.ps1` byte-identical to the last commit; mutants in LOG.md. Report: `~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-1.2.1-pin-1.2.2.md`. The four skips are the OZO and OZOFiles 5.1 refusal cases: those exact versions are installed for all users on `ZA-XPS-8940`. OZOLogger 1.2.2 is not installed there, so its refusal cases run; once it is, the count is 6.

- **Release 1.2.1** (`merge-release` on the human's go; the human publishes; the consultant verifies the package: dependencies `[1.11.0]`, `[1.2.2]`, `[1.4.0]`, also spelled `[1.11.0, 1.11.0]`; signature; script equal to the tag). Then the clean-VM install from the real Gallery (`~/Git/Orchestrator/claude/global-projects/ozo-lab/STATUS.md`, step 8).
- **Official runs always pass `-ExpectedSkipped`** (Contesta): 4 on this host now, 6 once OZOLogger 1.2.2 is installed for all users, 0 from 32-bit 5.1. Without it her mutant M4b (the older fake equal to the exact pin) stays green.
- **Done 2026-12-26: Contesta's F1 is closed** (Pshelly's test, Contesta's official run: green and sound). `Tests/Unit/Requires.Tests.ps1` has a Describe that checks, per module, `Older` below `Exact` and `Newer` above it, through `[Version]::Parse` (a cast of a missing value gives `$null`, and the comparison would pass). Official run: 523 passed, 4 skipped, exit 0 on 7.6.11 and 64-bit 5.1 with `-ExpectedSkipped 4`; `Requires.Tests.ps1` from 32-bit 5.1 27 passed, 0 skipped; PSSA 0; the script unchanged from `v1.2.1`, `Characterization.Tests.ps1` and the pins file unchanged. Report, with the mutants: ~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-post-1.2.1-test-fix.md. Her note: mutate a scratch copy, never the repo's pins file (Pshelly changed and restored the real one).


**From the threat model session of 2026-12-26** (documentation only; these come before the numbered steps below):

- **Commela:** match `SECURITY.md` to the agreed [THREAT-MODEL.md](THREAT-MODEL.md) (agreed 2026-12-26). The points to check are in `~/Git/Orchestrator/claude/reviews/2026-12-26-paulblart-ozo-lab-customize-isos-member-model.md`, "For Commela".
- **Record slips to fix (documentation only):** the report's "The record against itself and the code" (D27 reads as built but isn't; D23 before D22; D16 F3's owner half closed by D24; D4 says GPL-2.0-only).

0. **Optional, the human:** the Hyper-V live test with the opt-in (creates
   and removes a throwaway VM; auto mode refused it for an agent):
   `$Env:OZO_LIVE_TESTS = "1"; Invoke-Pester -Path .\Tests\Live\VMReadAccess.Live.Tests.ps1 -TagFilter HyperV -Output Detailed`.
   (1.2.0 is released and verified on the Gallery, 2026-12-25.)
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
