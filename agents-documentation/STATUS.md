# Status: resume here

Last handoff: 2026-12-13

`ozo-lab-customize-isos.ps1` **1.0.0** (unreleased; D12) builds the two
Windows ISOs and the AlmaLinux and Debian ones, with an optional SSH public
key for root. Part of the OZO Lab rework:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`. History of the 1.0.0
work (D15-D20, reviews, Commela's pass) is in [LOG.md](LOG.md).

On 2026-12-12 the AlmaLinux boot line gained `ip=172.16.1.3::172.16.1.1:255.255.255.0:::none
nameserver=1.1.1.1`, so its installer reaches the repo without DHCP (Linny;
Pshelly reviewed; a test also checks it against OZO-Lab's kickstart). **Both
Linux ISOs now pass on Hyper-V:** test VMs in rounds 2 and 3, and the human
reinstalled both real lab VMs from them the same day (round 4), every check
passed, both ISOs ejected (the global `FIRST-INSTALL.md`).

**Tests:** 381/381 on 7 and 5.1, exit 0, PSSA 0 (Contesta, 2026-12-12),
**green and sound**. Commands in [KNOWLEDGE.md](KNOWLEDGE.md), mutants in
[LOG.md](LOG.md).

## Blocker

None.

## Next steps

Short jobs, each to a fresh copy (the global `CLAUDE.md`).

1. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
2. **Linny** builds both hands-off plans (`plans/`).
3. **Done 2026-12-13, Lawra's pre-release pass:** Linux trademark lines and
   the Linux ISO hand-over paragraph (D22), house style by Commela.
4. **Release 1.0.0** (global STATUS step 8), after OZO-Lab v2.0.0: CHANGELOG
   dates (rows read `2026-Dec-09`, provisional); fix this script's
   `ScriptName` in OZO-Publish-PowerShell's JSON (still the old
   `ozo-ad-lab-customize-isos.ps1`); `merge-release`. Publishes under the new
   Gallery name; the old name gets a "moved" version (OVERVIEW.md release
   step 3b, the human, 2026-12-13).

Smaller, older:

- **The human:** `icacls "$HOME\Downloads\OZO-AD-Lab-Windows-Server.iso"`
  shows the operator, Administrators and SYSTEM, none `(I)`.
- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`).
- **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an elevated
  check of what `Test-Path` does with a mount point whose image is gone.
- **At release:** CHANGELOG dates, `merge-release`.

## Done but unverified

- A real elevated run that builds the Windows ISOs, or keeps an ISO and saves
  it later; the Live set.
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

None.
