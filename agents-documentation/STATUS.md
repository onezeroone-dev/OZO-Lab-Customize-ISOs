# Status: resume here

Last handoff: 2026-12-10

`ozo-lab-customize-isos.ps1` **1.0.0** (unreleased; D12) builds the two
Windows ISOs and the AlmaLinux and Debian ones, with an optional SSH public
key for root. On 2026-12-10 Pshelly built kept ISOs (D15), the ignored-key
warning, exit 1 for an escaping exception, relative `-LabPath`, and the
OZOLogger 1.2.1 pin. PaulBlart then reviewed it: nothing critical or high,
and the human decided every finding (D16); the fixes are
built. Part of the OZO Lab rework:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`.

**Tests:** 336/336 on 7 and 5.1, PSSA 0 (2026-12-10, Pshelly). Contesta's
official runs on 2026-12-10 were green and sound, at 322 and then 336.
Commands in
[KNOWLEDGE.md](KNOWLEDGE.md), mutants in [LOG.md](LOG.md).

## Blocker

None.

## Next steps

Small jobs, one at a time, each to a fresh copy (the global `CLAUDE.md`).

1. **The human** answers the open questions below.
2. When the pinned ISOs next change, add tests for mutants P11 and P12
   ([LOG.md](LOG.md)).
3. **First install on Hyper-V. Ask the human before any ISO is booted.** Then
   Linny's checks: both ISOs eject, boot order, Secure Boot, the refusal
   message on console 9 in VMConnect, 80-column menu.
4. **Linny** updates the Debian hands-off plan for the opt-in relay and
   PaulBlart's findings (at the plan's end), and builds both hands-off plans.
5. **Commela's full pass,** including comments in the five classes, older
   README passages that assume only Windows ISOs, README `:145` (an ISO already
   in *Downloads* isn't verified), and stale KNOWLEDGE entries. No console
   fingerprint-check advice.
6. **Lawra, before release:** handing customized Linux ISOs to others; the
   README's Trademarks section names neither AlmaLinux, Debian nor Linux.

Smaller, older:

- **The human:** `icacls "$HOME\Downloads\OZO-AD-Lab-Windows-Server.iso"`
  shows the operator, Administrators and SYSTEM, none `(I)`.
- **Pshelly, low:** a fixed well-known SID, `$PesterBoundParameters`, and a
  test that a hidden child reparse point is refused
  (`Tests\Unit\CustomizeISOs.Tests.ps1`).
- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`).
- **At release:** CHANGELOG dates, *Downloads* italic, `merge-release`.

## Done but unverified

- Both real ISOs were patched without a key, byte-identical on 5.1 and 7, and
  not booted. A real ISO patched with a key: never tried (tiny test ISOs only).
- A real elevated run of the script, kept ISOs included; the Live set.
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.

## Open questions

For the human; nothing has been changed.

- **F4 warns only once:** the skip unblocks the ISO, which removes the mark.
  The consultant recommends leaving it.
- **A folder or junction named like the ISO,** already in *Downloads*, counts
  as an existing ISO: "Skipped", exit 0 (from reading). The consultant
  recommends an error.
- **`-LabPath` that's a local link to a network share** still passes (F5 from
  reading). The consultant recommends accepting it, like F3.
