# Status: resume here

**Released: v1.0.2** (2026-12-18, PR #3, merge `1691a76`, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.0.2),
consolidation Phase 4. **On the PowerShell Gallery, signed and verified**
(2026-12-18): the human published it with OZO-Publish-PowerShell 2.0.2; the
tool's `-VerifyOnly` says Verified, and the consultant's nupkg check passed
(id, version, Valid Sectigo signature with timestamp, script equal to the tag).

Last handoff: 2026-12-13

`ozo-lab-customize-isos.ps1` **1.0.1** (1.0.0 released 2026-12-13 but refused by the Gallery: description over 4000 characters; D23) builds the two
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

**1.0.2 on `development` (2026-12-16, Pshelly, not released):** consolidation Phase 2. The script uses the OZO 1.10.0 and OZOFiles 1.3.0 functions and requires both; a linked *Downloads* folder of another desktop account is refused up front; the staging folder is made with `New-OZODirectoryWithSecurity` and its owner checked (D24). 402/402 on 7 and 5.1, PSSA 0 (Pshelly; not yet audited by Contesta). Release only after OZO 1.10.0 and OZOFiles 1.3.0 are on the Gallery. PaulBlart reviewed (LOG.md); his Low is fixed and the human accepted his Medium with a warning (D25): 403/403 on 7 and 5.1, PSSA 0 (Pshelly, 2026-12-16). **Contesta's official audit of 1.0.2 (HEAD 3541647): 403/403 on 7.6.11 and 5.1.26100, exit 0, PSSA 0 on both, green and sound**; 13 of 16 mutants killed, one equivalent, two survivors that show missing tests for the D25 Mount warning (LOG.md, for Pshelly). The RQ3 module probe in `Requires.Tests.ps1` now counts only marked lines and fails, not skips, when the probe itself fails (Pshelly, 2026-12-16, from Contesta's Prerequisites audit; LOG.md).

**Tests:** 382/382 on 7 and 5.1, exit 0 (consultant, 2026-12-13, after the 1.0.1 fix); Contesta's official
run for 1.0.1: 382/382 on 7 and 5.1, PSSA 0, **green and sound** (2026-12-13). Before that: 381/381, PSSA 0, **green and sound** (Contesta, 2026-12-12). Commands in [KNOWLEDGE.md](KNOWLEDGE.md), mutants in
[LOG.md](LOG.md).

## Blocker

None.

## Next steps

Short jobs, each to a fresh copy (the global `CLAUDE.md`).

1. **Done 2026-12-16 (Pshelly):** the C8 and C9 tests for the D25 Mount
   warning; each kills its mutant. 403/403 on 7 and 5.1. Tests changed
   after Contesta's audit, so her next run re-covers them.
2. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
3. **Linny** builds both hands-off plans (`plans/`).
4. **Done 2026-12-13, Lawra's pre-release pass:** Linux trademark lines and
   the Linux ISO hand-over paragraph (D22), house style by Commela.
5. **Publish 1.0.1** (released 2026-12-13, PR #2; `-WhatIf` passed). The
   human publishes:
   `powershell.exe -NoProfile -File .\ozo-publish-powershell.ps1 -Name OZO-Lab-Customize-ISOs -NugetKeySecretName PSGalleryApiKey`
   from OZO-Publish-PowerShell (its JSON already says 1.0.1), then
   `-VerifyOnly`. The old name `ozo-ad-lab-customize-isos` gets a "moved"
   version from its archived repo (global OVERVIEW.md, release step 3b).

Smaller, older:

- **The human:** `icacls "$HOME\Downloads\OZO-AD-Lab-Windows-Server.iso"`
  shows the operator, Administrators and SYSTEM, none `(I)`.
- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`).
- **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an elevated
  check of what `Test-Path` does with a mount point whose image is gone.

## Done but unverified

- A real elevated run that builds the Windows ISOs, or keeps an ISO and saves
  it later; the Live set.
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

None.
