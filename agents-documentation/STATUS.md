# Status: resume here

**ISO customizers plan approved (the human, 2026-12-22):** This repo keeps its name, parameters, output and exit codes, but is slimmed to call OZO-Customize-Windows-ISOs and the new public OZO-Customize-Linux-ISOs (step 5: characterization tests on 1.1.0 first). Unchanged means exit codes, file names and locations, ACLs and message levels; wording may change (H10). Its PowerShell Linux ISO patcher is retired once rebuilt ISOs pass the same live Hyper-V Gen2 installs (H1). The Linux engine always runs unelevated in WSL; the elevated lab starts it as the desktop user (H3). Plan: `~/Git/Orchestrator/claude/plans/ozo-systems-automation-iso-customizers-plan-1.md` ("The human's answers" and "Revised order of work"); progress in `claude/global-projects/ozo-systems-automation/STATUS.md`, step 5. This repo's own next steps below wait on that plan.

Last handoff: 2026-12-24

**1.2.0 is on `development`, not released (2026-12-24):** `-PublicKeyPath`
takes one or more key files (the human asked, to add their own key beside
the agents'). Pshelly wrote it (D28; LOG.md 2026-12-24): one path is
byte-identical to 1.1.0; each file gets 1.1.0's refusals and any failure
builds nothing; several files are merged, duplicates dropped, at most 10
keys in total; every key's comment is `ozo-lab-operator`. Unit suite 423
passed, 2 skipped (RQ3), on pwsh 7.6.11 and 5.1; PSSA 0; 17 of the 18 new
tests fail on the old code (the single-file guard passes on both, by
design). **Not yet audited by Contesta.** The ISO Customizers session was
told (its engine and build contract take over key checking later).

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
equivalent (commands in [KNOWLEDGE.md](KNOWLEDGE.md)). Last official run:
Contesta, 2026-12-19, 405 passed, 2 skipped (RQ3), exit 0 on 7.6.11 and
5.1; PSSA 0; HyperV Live 2/2 on both. Green and sound.

## Blocker

None.

## Next steps

0. **Release 1.2.0**, in order:
   a. **Ask the human** about Pshelly's choice: duplicates are dropped only
      when several files are given, so a single file that repeats a key
      keeps the repeat (as 1.1.0 did). Fine, or always de-duplicate?
   b. Contesta audits the suite (commands in KNOWLEDGE.md).
   c. Suggest Commela (new help, README key section, error strings) and
      PaulBlart (several people's keys give root on every VM; all keys share
      the comment `ozo-lab-operator`, so revoking one by name inside a VM is
      harder; Pshelly rates it Informational/Low). The human decides.
   d. **GPL-3.0-only switch** at this release (still GPL-2.0-only): LICENSE
      (copy OZOFiles' committed LICENSE), `.COPYRIGHT`, `.NOTES`, README,
      and any tests asserting them; model: OZO-Lab-Implement-Prerequisites
      1.0.4 and OZO-GitHub-Backup.
   e. `merge-release` (tag `v1.2.0`), the human publishes, the consultant
      verifies the nupkg; then tell the ISO Customizers session "done".

Older items below are optional; ask the human which, if any.

1. **Optional, minor, Pshelly:** Contesta's surviving mutant D6p: the D6/D7
   test's `Set-Acl` mocks key on `-LiteralPath`, so a `-Path` call is missed
   (the script uses `-LiteralPath` throughout). Fix in [LOG.md](LOG.md)
   (2026-12-19 Contesta entry). Then Contesta re-runs.
2. **Elevated Live set**, only when the human opens an elevated session:
   `Invoke-Pester -Path .\Tests\Live -Output Detailed` (it also creates the
   HyperV test's throwaway VM). MountFolder's fixed constructor call is
   verified only unelevated.
3. **Optional, Lawra:** a look at the new `SECURITY.md` sentence on what the
   ISOs contain (Commela's suggestion; the consultant judged it unneeded).
4. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
5. **Linny** builds both hands-off plans (`plans/`).
6. **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an
   elevated check of what `Test-Path` does with a mount point whose image is
   gone.
7. **Live tests skip when a requirement is missing** (no elevation, no
   `oscdimg.exe`, no Hyper-V access), so a live run can look fine having
   tested nothing. Make them fail and name the requirement instead: rule 3
   in `~/Git/Orchestrator/claude/knowledge/automated-testing.md` (the human,
   2026-12-20). Pshelly; then update the comment at the top of
   `MountFolder.Live.Tests.ps1`.

## Done but unverified

- A real elevated run that builds the Windows ISOs, or keeps an ISO and saves
  it later; the elevated Live set.
- The D26 entries on Generation 1 VMs (IDE DVD), on ISOs on another volume
  and on Windows Server hosts (tested only on Windows 11, Generation 2, SCSI).
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

None.
