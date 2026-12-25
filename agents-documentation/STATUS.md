# Status: resume here

**ISO customizers plan approved (the human, 2026-12-22):** This repo keeps its name, parameters, output and exit codes, but is slimmed to call OZO-Customize-Windows-ISOs and the new public OZO-Customize-Linux-ISOs (step 5a's characterization tests are done, 2026-12-25). Unchanged means exit codes, file names and locations, ACLs and message levels; wording may change (H10). Its PowerShell Linux ISO patcher is retired once rebuilt ISOs pass the same live Hyper-V Gen2 installs (H1). The Linux engine always runs unelevated in WSL; the elevated lab starts it as the desktop user (H3). Plan: `~/Git/Orchestrator/claude/plans/ozo-systems-automation-iso-customizers-plan-1.md` ("The human's answers" and "Revised order of work"); progress in `claude/global-projects/ozo-systems-automation/STATUS.md`, step 5. This repo's own next steps below wait on that plan.

Last handoff: 2026-12-25

**1.2.0 is on `development`, ready to release once the human answers step 0a**
(2026-12-25). It holds: multi-file `-PublicKeyPath` (D28, 2026-12-24);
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
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`). **Released: v1.1.0**
(2026-12-19, PR #4, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.1.0),
published to the PowerShell Gallery by the human and verified by the
consultant the same day. History: [LOG.md](LOG.md).

**1.1.0 (D26) is finished and proven.** `SecureISO` also grants Read to
`S-1-5-83-0` and the Hyper-V capability SID, so a Hyper-V VM can start from an
ISO rebuilt after it was attached. The human reinstalled both Linux twins from
1.1.0 ISOs built after the VMs existed: no extra step; Linny confirmed the ISOs
carry `(A;;FR;;;S-1-5-83-0)`. The
[plan](plans/ozo-lab-customize-isos-vm-read-access-plan-1.md) is complete.

**Tests:** `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and the 5.1
equivalent (commands in [KNOWLEDGE.md](KNOWLEDGE.md)); Live tests need
`$Env:OZO_LIVE_TESTS = "1"` (README). Last official run: Contesta,
2026-12-25, 495 passed, 2 skipped (RQ3), exit 0 on 7.6.11 and 5.1, both
also `-NonInteractive`; PSSA 0. Green and sound.

## Blocker

None. Step 0a needs the human's answer before the release.

## Next steps

0. **Release 1.2.0**, in order:
   a. **Ask the human** about Pshelly's choice: duplicates are dropped only
      when several files are given, so a single file that repeats a key
      keeps the repeat (as 1.1.0 did). Fine, or always de-duplicate? If
      always: Pshelly changes it and Contesta re-runs.
   b. Suggest Commela (new help, README key section, error strings, the
      live-test opt-in wording, the characterization file's header) and
      PaulBlart (several people's keys give root on every VM; all keys
      share the comment `ozo-lab-operator`; Pshelly rates it
      Informational/Low). The human decides.
   c. Optional, the human: the Hyper-V live test with the opt-in (creates
      and removes a throwaway VM; auto mode refused it for an agent):
      `$Env:OZO_LIVE_TESTS = "1"; Invoke-Pester -Path .\Tests\Live\VMReadAccess.Live.Tests.ps1 -TagFilter HyperV -Output Detailed`.
   d. `merge-release` (tag `v1.2.0`; align the CHANGELOG's two 1.2.0 row
      dates), the human publishes, the consultant verifies the nupkg;
      then tell the ISO Customizers work "done".
1. **Before or during ISO plan step 5a, the human decides** (Pshelly found
   it, reported only): `ozo-lab-customize-isos.ps1:898-938`, the `OzoISO`
   constructor's build block is `Try`/`Finally` with no `Catch` (unlike
   `OzoLinuxISO`, `:1268`), so an unexpected exception in a Windows build
   step stops the run: later ISOs aren't built, no results are logged,
   exit 1. `TestISOName` and `TestExistingISO` also run outside any `Try`.
   Fixing it changes behaviour (later ISOs would still build). The
   characterization tests don't pin it either way.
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

- Step 0a (de-duplicating a single key file) and step 1 (the `OzoISO`
  missing `Catch`), both for the human.
- Out of scope, wording only: with no lab folder at all, each Linux ISO's
  Error says `Builds\AlmaLinux does not exist, because the lab folder is
  from an earlier version of the lab`, misleading when the folder simply
  doesn't exist. Fix in 5a/5b if the wording is touched (H10 allows it).
