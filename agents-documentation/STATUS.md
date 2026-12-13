# Status: resume here

Last handoff: 2026-12-10

`ozo-lab-customize-isos.ps1` **1.0.0** (unreleased; D12) builds the two
Windows ISOs and the AlmaLinux and Debian ones, with an optional SSH public
key for root. On 2026-12-10 Pshelly built kept ISOs (D15), the ignored-key
warning, exit 1 for an escaping exception, relative `-LabPath`, and the
OZOLogger 1.2.1 pin. PaulBlart then reviewed it: nothing critical or high,
and the human decided every finding (D16); the fixes are
built. Then D17 (a folder with an ISO's name is an error) and the `-WhatIf`
desktop-account fix. Commela's full documentation pass followed
(README, help, comments, these files). Part of the OZO Lab rework:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`.

Last, all on 2026-12-10:

- `-Confirm` asks once per ISO (D18), audited and documented.
- The human accepted the move race again (D20, was D16 F2).
- **Both Linux ISOs were built for real,** elevated, with a key. Their first
  install on Hyper-V is **under way**: the runbook is the global project's
  `FIRST-INSTALL.md`.

**Tests:** 378/378 on 7 and 5.1, exit 0, PSSA 0 (Contesta, 2026-12-10),
**green and sound**. Commands in
[KNOWLEDGE.md](KNOWLEDGE.md), mutants in [LOG.md](LOG.md).

## Blocker

None.

## Next steps

0. **Must fix first (Linny, with Pshelly for the PowerShell; found 2026-12-12
   on Hyper-V):** `ozo-lab-customize-isos.ps1` ~:1375, the AlmaLinux GRUB
   `linuxefi` line has no network settings, so with no DHCP on `OZO Lab NAT`
   (DC off) the installer can't resolve `repo.almalinux.org` and stops at
   Anaconda's hub. Add `ip=172.16.1.3::172.16.1.1:255.255.255.0:::none
   nameserver=1.1.1.1` (tested by hand at the menu: installed with no
   questions). Debian's line (~:1399) is fine. Add a test that fails on the
   old line; Contesta reruns; the human rebuilds the AlmaLinux ISO. Also
   explain, in a comment, the second initrd named `/boot/grub2/i386-pc/config.h`
   on the `initrdefi` line (the ks/key overlay?).

Short jobs, each to a fresh copy (the global `CLAUDE.md`).

1. **After step 0, install AlmaLinux once more** (Debian passed every check on 2026-12-12; the global `FIRST-INSTALL.md` has both rounds). Earlier text: **Finish the first install** (`FIRST-INSTALL.md`, above; ask the human
   before any ISO is booted), and record the results here. Linny's checks:
   both ISOs eject, boot order, Secure Boot, the refusal message on console 9
   in VMConnect, 80-column menu.
2. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
3. **Linny** builds both hands-off plans.
4. **Lawra, before release:** handing customized Linux ISOs to others; the
   README's Trademarks section names neither AlmaLinux, Debian nor Linux.

Smaller, older:

- **The human:** `icacls "$HOME\Downloads\OZO-AD-Lab-Windows-Server.iso"`
  shows the operator, Administrators and SYSTEM, none `(I)`.
- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`).
- **`TestEntry`'s comment** (in `OzoISOBase`): left as it is until an elevated
  check of what `Test-Path` does with a mount point whose image is gone.
- **At release:** CHANGELOG dates, `merge-release`.

## Done but unverified

- The real Linux ISOs, built with a key, install on Hyper-V (2026-12-10), but a
  defect in OZO-Lab's installer files (fixed there, D24) means rebuilding them.
- A real elevated run that builds the Windows ISOs, or keeps an ISO and saves
  it later; the Live set.
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

None.
