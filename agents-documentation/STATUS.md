# Status: resume here

**ISO customizers plan approved (the human, 2026-12-22):** This repo keeps its name, parameters, output and exit codes, but is slimmed to call OZO-Customize-Windows-ISOs and the new public OZO-Customize-Linux-ISOs (step 5a's characterization tests are done, 2026-12-25). Unchanged means exit codes, file names and locations, ACLs and message levels; wording may change (H10). Its PowerShell Linux ISO patcher is retired once rebuilt ISOs pass the same live Hyper-V Gen2 installs (H1). The Linux engine always runs unelevated in WSL; the elevated lab starts it as the desktop user (H3). Plan: `~/Git/Orchestrator/claude/plans/ozo-systems-automation-iso-customizers-plan-1.md` ("The human's answers" and "Revised order of work"); progress in `claude/global-projects/ozo-systems-automation/STATUS.md`, step 5. This repo's own next steps below wait on that plan.

Last handoff: 2026-12-26 (1.2.1 built on `development`: exact module versions, D33; not released)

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
2026-12-25, 495 passed, 2 skipped (RQ3), exit 0 on 7.6.11 and 5.1, both
also `-NonInteractive`; PSSA 0. Green and sound.

## Blocker

None.

## Next steps

**Second session of 2026-12-26 (committed and pushed on `development`, not released; Contesta hasn't run this state):** Pshelly closed Contesta's low test findings; the script, CHANGELOG and `Characterization.Tests.ps1` are unchanged. The runner exits 1 on any failure (256 failures read as 0 in Git Bash before), prints the skip count and takes `-ExpectedSkipped` and `-Path`; `$PinnedRoot` is removed when extraction throws; the tests' module versions are in one file, `Tests/Support/OZOTestPins.ps1`; new `Tests/Unit/Runner.Tests.ps1` (10 tests). Her runs: 518 passed, 6 skipped, exit 0 on 7 and 64-bit 5.1; from 32-bit 5.1 `Requires.Tests.ps1` 24 passed, 0 skipped (the six 5.1 refusal tests ran); PSSA 0. She reworded `README.md:242` (the runner's exit code).

- **For the human to confirm:** the runner's exit code is 1, not the failure count (developer tooling, not in the Gallery package; the README said the count).
- **Next, in order** (plan `~/Git/Orchestrator/claude/plans/ozo-lab-exact-module-versions-plan-1.md`, decisions 8 to 10, steps 4a and 4b): OZOLogger 1.2.2 is released and published; then Pshelly moves the OZOLogger pin from 1.2.1 to **1.2.2** here (the human, 2026-12-26; every place is listed in her report in the session log below, and the tests' "newer" and "older" fakes move up with it); Commela adds one PSResourceGet troubleshooting sentence to the README (`Install-PSResource -Name <script> -Reinstall`; no `Update-Script`) and reads the new comments; a new Contesta makes the official run on 7, 64-bit 5.1 and 32-bit 5.1; then the release, on the human's go. Text below that names OZOLogger 1.2.1 as the pin, or lists these findings as open, is superseded by this block.
- **THREAT-MODEL.md** now says what the exact pin limits and doesn't (PaulBlart's wording, `~/Git/Orchestrator/claude/reviews/2026-12-26-paulblart-ozo-lab-implement-prerequisites-1.0.1-to-1.0.5.md`); Commela hasn't read it yet.

**1.2.1 is built, committed and pushed on `development` (2026-12-26), not released.** Exact module versions (DECISIONS.md, D33); the README relies on `Install-Script`. Tests: 508 passed, 6 skipped, exit 0 on 7 and 5.1; PSSA 0; Characterization 69/69, file unchanged. **Contesta: green with gaps** (2026-12-26): the six 5.1 refusal tests have never executed on this host (pins installed for all users). Report: `~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-1.2.1.md`.

- **Release 1.2.1** (`merge-release`, then the human publishes; the consultant verifies the package: dependencies `[1.11.0]`, `[1.2.1]`, `[1.4.0]`, also spelled `[1.11.0, 1.11.0]`; signature; script equal to the tag). Waits for the human. Plan: `~/Git/Orchestrator/claude/plans/ozo-lab-exact-module-versions-plan-1.md`, step 7.
- **Before or after release:** Close the 5.1 gap: Contesta's official run of `Requires.Tests.ps1` from 32-bit 5.1 (command in [KNOWLEDGE.md](KNOWLEDGE.md), "Environment and commands"). Pshelly ran it on 2026-12-26: 24 passed, 0 skipped, exit 0, the six 5.1 refusal tests among them.
- **Pshelly's low test findings are closed in the working tree (2026-12-26), not committed, not yet audited by Contesta:** the runner prints `Skipped tests: <n>` and takes `-ExpectedSkipped` and `-Path`; it exits 1 on any failure (the failure count read as 0 from Git Bash at 256: confirmed); `OZOTestModules.ps1` removes its folder when extraction throws; `KNOWLEDGE.md`'s version line is corrected; new `Tests/Unit/Runner.Tests.ps1` (10 tests) and `Tests/Support/OZOTestPins.ps1` (the pinned versions, one line per module). Her runs: 518 passed, 0 failed, 6 skipped, exit 0 on 7.6.11 and 64-bit 5.1; PSSA 0; `Characterization.Tests.ps1` unchanged. One README sentence (the runner's exit code) changed with it.
- **The OZOLogger pin moves to 1.2.2** (GPL-3.0-only) once that module is released and tagged `v1.2.2` (the human, 2026-12-26): the script's line 2 and `.NOTES`, OZOLogger's line in `Tests/Support/OZOTestPins.ps1`, then the README, CHANGELOG and KNOWLEDGE.md wording.
- **THREAT-MODEL.md** still says exact versions are "not built": reword after PaulBlart checks what the pin buys (plan step 5; it rides with his queued Implement-Prerequisites review).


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
