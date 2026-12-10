# Status: resume here

Last handoff: 2026-12-09

**This repo replaces OZO-AD-Lab-Customize-ISOs (D12).** It will build the
Windows ISOs as before, plus AlmaLinux and Debian ISOs with the OZO Linux
Lab's kickstart and preseed baked in (from OZO-Lab's `Builds/AlmaLinux` and
`Builds/Debian`). It releases as `ozo-lab-customize-isos` **1.0.0**. Today the
code is still the Windows-only script under its old name,
`ozo-ad-lab-customize-isos.ps1`, with everything in D8-D11 built. Part of the
OZO Lab rework: `~/Git/Orchestrator/claude/global-projects/ozo-lab/`
(OVERVIEW.md, STATUS.md).

**Tests:** 101/101 on 7 and 5.1 (2026-12-09, after the Builds rename; run by
the consultant, Contesta hasn't audited the 3 new ones). Commands in
[KNOWLEDGE.md](KNOWLEDGE.md). Nothing for Linux yet.

## Blocker

None.

## Next steps

Main plan: [plans/ozo-lab-customize-isos-linux-isos-plan-1.md](plans/ozo-lab-customize-isos-linux-isos-plan-1.md)
(read "Decisions", then 3a and 3b), with an AlmaLinux and a Debian hands-off
plan beside it for what each installed VM sets up.

1. **The human answers the plan's "For the human to decide"** (six questions,
   after step 3b; the team recommends yes to each), and says to start building.
   Nothing Linux is built until then.
2. **Linny builds the guards (P1 and step 3b)** and step 3a's key blocks in
   OZO-Lab's two `Builds` files, with tests, before any countdown ISO is made.
   First bring both hands-off plans into line with 3b (no `any-vm` override)
   and 3a (`ssh -t`).
3. **Pshelly does the plan's step 1 (rename the script),** then steps 2-3a,
   then the other repos (step 4).
   **Fix too (confirmed by reading, not run):** a failed `oscdimg` run leaves
   a partial ISO in `ISO\` (`:358`, `:794`), and a failed move to Downloads
   leaves a complete one (`:813-822`); the next run skips either with exit 0.
   Build to `Mount\<label>.partial.iso`, and rename into `ISO\` only after
   success. The log also writes failures at Information level (`:173`). (Line
   numbers are from before the Builds rename: the constructor's shifted a
   little.)
4. **Linny updates the Debian hands-off plan** for the opt-in relay, and
   builds both hands-off plans. PaulBlart confirms `extendedKeyUsage` on the
   relay's CA.
5. **First install on Hyper-V** (the human), then Linny's checks: both ISOs
   eject, boot order, Secure Boot, which key stops the countdown.
6. **Before release:** Contesta (including the 3 rename tests), Commela, and
   Lawra (handing customized Linux ISOs to others).

Smaller, older:

- **The human:** `icacls "$HOME\Downloads\OZO-AD-Lab-Server.iso"` shows the
  operator, Administrators and SYSTEM, none `(I)`.
- **Pshelly, low:** a fixed well-known SID at
  `Tests\Unit\CustomizeISOs.Tests.ps1:955`; `$PesterBoundParameters` at
  `:964`; a test that a hidden child reparse point is refused (PaulBlart).
- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`),
  including whether `mountvol /D` on a junction removes only the junction.
- **At release:** CHANGELOG dates, *Downloads* italic throughout it, then
  `merge-release`.

## Done but unverified

- The Live set has never run elevated.
- The Linux ISO patching has run only as throwaway prototypes, never on
  Hyper-V.

## Open questions

- None.
