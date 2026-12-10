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

**Tests:** 367/367 on 7 and 5.1, exit 0, PSSA 0: Contesta's official run,
2026-12-10, **green and sound**, with the real Downloads safe. Commands in
[KNOWLEDGE.md](KNOWLEDGE.md), mutants in [LOG.md](LOG.md).

## Blocker

None.

## Next steps

Short jobs, each to a fresh copy (the global `CLAUDE.md`).

1. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
2. **First install on Hyper-V. Ask the human before any ISO is booted.** Then
   Linny's checks: both ISOs eject, boot order, Secure Boot, the refusal
   message on console 9 in VMConnect, 80-column menu.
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

- Both real ISOs were patched without a key, byte-identical on 5.1 and 7, and
  not booted. A real ISO patched with a key: never tried (tiny test ISOs only).
- A real elevated run of the script, kept ISOs included; the Live set.
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.
- The README's "about 30 GB of free space": worked out, not measured.

## Open questions

For the human (2026-12-10); nothing has been changed.

- **D16 F2's race is worse than recorded** (PaulBlart, inferred, not tested): the
  ISO gets the operator's Full Control (D11) before the move and keeps it, so a
  won race leaves a file in an administrator-only folder that the operator can
  rewrite. Low, perhaps Medium where the operator is a standard user. Give the
  operator read only, or re-accept?
- **`-Confirm`:** inner commands prompt too, and No counts as success
  (KNOWLEDGE.md, Pitfalls). Prompt only once per ISO (recommended)?
