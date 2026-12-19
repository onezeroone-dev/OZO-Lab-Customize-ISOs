# Status: resume here

Last handoff: 2026-12-19

`ozo-lab-customize-isos.ps1` builds the two Windows ISOs and the AlmaLinux and
Debian ones for OZO Lab (global project:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`). **Released: v1.0.2**
(2026-12-18, PR #3, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.0.2),
on the PowerShell Gallery, signed and verified. History: [LOG.md](LOG.md).

**In progress: 1.1.0, VMs can read a rebuilt ISO**
([plan](plans/ozo-lab-customize-isos-vm-read-access-plan-1.md), approved by
the human 2026-12-19). A Hyper-V VM can't start from an ISO rebuilt after the
VM exists ("Access is denied", 0x80070005), because `SecureISO` gives each ISO
a protected list (D11) and Hyper-V adds a VM's read entry only on attach. The
fix (D26): `SecureISO` also grants Read to `S-1-5-83-0` and the Hyper-V
capability SID. Plan steps 1 (PaulBlart: Informational, nothing blocks) and 2
(Live experiment: `S-1-5-83-0` alone is enough) are done; results in
[KNOWLEDGE.md](KNOWLEDGE.md), "VM read access". No code has changed yet.

**Tests:** `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and the 5.1
equivalent (commands in [KNOWLEDGE.md](KNOWLEDGE.md)). Last: 403/403 on 7 and
5.1, PSSA 0 (Pshelly, 2026-12-16); Contesta's last official run, of 1.0.2 at
3541647, green and sound (403). The C8 and C9 tests added after it aren't
audited yet.

## Blocker

None.

## Next steps

1. **Plan step 3 and 4, Pshelly (one job):** in `SecureISO`
   (`ozo-lab-customize-isos.ps1:772-790`) add two Allow, Read-only,
   no-inheritance rules: `S-1-5-83-0` and
   `S-1-15-3-1024-2268835264-3721307629-241982045-173645152-1490879176-104643441-2915960892-1612460704`
   (.NET `"Read"` gives `FR`, the mask Hyper-V writes). `.VERSION` 1.1.0.
   Then the unit tests the plan lists (update the exact-entry assertion near
   `Tests/Unit/CustomizeISOs.Tests.ps1:1095`; no write bits; `TestKeptISO`,
   D15, D6/D7 and D11 regressions; fails on 1.0.2) and the tagged Live test.
   In the Live test, match `Start-VM` failures on `FullyQualifiedErrorId -like
   'AccessDenied,*'` or the message, never on HResult. Run both editions and
   PSSA; scan for control characters and line endings.
2. **Plan step 6, Commela:** README (about `:155`), help (`:72`), the
   `SecureISO` comment, CHANGELOG 1.1.0, SECURITY.md (any VM on the host can
   read the ISOs; they hold only published passwords and at most an SSH
   public key), and polish D26.
3. **Plan step 7:** Contesta's official audit, then `merge-release` v1.1.0
   (the human approves the drafts), the human publishes, the consultant
   verifies (`-VerifyOnly` and the nupkg check).
4. **Plan step 8, the human:** with a Linux lab VM existing, rebuild its ISO
   with 1.1.0; the VM must start and install with no extra step. Then
   re-verify `~/Git/Orchestrator/claude/labs/ozo-linux-lab.md`.
5. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
6. **Linny** builds both hands-off plans (`plans/`).

Smaller, older:

- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`).
- **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an elevated
  check of what `Test-Path` does with a mount point whose image is gone.

## Done but unverified

- A real elevated run that builds the Windows ISOs, or keeps an ISO and saves
  it later; the Live set.
- The D26 entries on Generation 1 VMs (IDE DVD), on ISOs on another volume
  and on Windows Server hosts (tested only on Windows 11, Generation 2, SCSI).
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

None.
