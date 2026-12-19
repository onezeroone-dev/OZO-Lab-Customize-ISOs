# Status: resume here

Last handoff: 2026-12-19

`ozo-lab-customize-isos.ps1` builds the two Windows ISOs and the AlmaLinux and
Debian ones for OZO Lab (global project:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`). **Released: v1.1.0**
(2026-12-19, PR #4, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.1.0),
not yet on the PowerShell Gallery (v1.0.2 is, signed and verified). History: [LOG.md](LOG.md).

**In progress: 1.1.0, VMs can read a rebuilt ISO**
([plan](plans/ozo-lab-customize-isos-vm-read-access-plan-1.md), approved by
the human 2026-12-19). A Hyper-V VM couldn't start from an ISO rebuilt after
the VM existed ("Access is denied", 0x80070005), because `SecureISO` gives
each ISO a protected list (D11) and Hyper-V adds a VM's read entry only on
attach. The fix (D26): `SecureISO` also grants Read to `S-1-5-83-0` and the
Hyper-V capability SID. Plan steps 1-6 done 2026-12-19 (Pshelly code, tests
and Live test; Commela docs; Pshelly also fixed the MountFolder Live test's
constructor call and path order). Contesta's official audit: green and sound
(LOG.md). Released as v1.1.0 (plan step 7); Gallery publish next.

**Tests:** `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and the 5.1
equivalent (commands in [KNOWLEDGE.md](KNOWLEDGE.md)). Last official run:
Contesta, 2026-12-19, 405 passed, 2 skipped (RQ3), exit 0 on 7.6.11 and
5.1; PSSA 0; HyperV Live 2/2 on both. C8, C9 and D26 tests audited.

## Blocker

None.

## Next steps

1. **Plan step 7, rest:** the human publishes v1.1.0 to the Gallery, the consultant verifies (`-VerifyOnly` and the nupkg
   check).
2. **Plan step 8, the human:** with a Linux lab VM existing, rebuild its ISO
   with 1.1.0; the VM must start and install with no extra step. Then
   re-verify `~/Git/Orchestrator/claude/labs/ozo-linux-lab.md` (the twins
   were re-verified 2026-12-19 before this rebuild).
3. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
4. **Linny** builds both hands-off plans (`plans/`).
5. **Optional, minor, Pshelly:** Contesta's surviving mutant D6p (the D6/D7
   test's `Set-Acl` mocks key on `-LiteralPath`, so a `-Path` call is
   missed; the script uses `-LiteralPath` throughout). Fix in LOG.md.

Smaller, older:

- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`;
  it also creates the HyperV test's throwaway VM). MountFolder's fixed
  constructor call is verified only unelevated.
- **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an elevated
  check of what `Test-Path` does with a mount point whose image is gone.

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
