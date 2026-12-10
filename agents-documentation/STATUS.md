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

**Tests:** 98/98 on 7 and 5.1, PSSA 0; Contesta green and sound (2026-12-08).
Commands in [KNOWLEDGE.md](KNOWLEDGE.md). Nothing for Linux yet.

## Blocker

None. Every decision in the plans is made.

## Next steps

Main plan: [plans/ozo-lab-customize-isos-linux-isos-plan-1.md](plans/ozo-lab-customize-isos-linux-isos-plan-1.md)
(read "Decisions" first), with an AlmaLinux and a Debian hands-off plan
beside it for what each installed VM sets up.

1. **Review, before building:** step 3a, the human's optional public key
   parameter (Pshelly, Linny, PaulBlart), and the 60-second countdown menu
   (PaulBlart). For step 3a, Linny works out how AlmaLinux carries the key
   past Anaconda's switch away from the initrd.
2. **Linny builds the Hyper-V guard (P1)** in both `Builds` files, with
   tests, before any countdown ISO is made. Also: boot the small-file
   variant with a plain cpio archive, and test the countdown.
3. **Pshelly does the plan's step 1 (rename),** then steps 2-3 (`-AD` and
   `-Linux`, the Linux ISOs), then the other repos (step 4).
   **Fix too (from reading, not run):** `oscdimg` writes straight into
   `ISO\`, so a failed build's partial ISO is skipped as finished on the next
   run, with exit 0 (`ozo-ad-lab-customize-isos.ps1:323-333`).
4. **Linny updates the Debian hands-off plan** for the opt-in relay, and
   builds both hands-off plans. PaulBlart confirms `extendedKeyUsage` on the
   relay's CA.
5. **First install on Hyper-V** (the human), then Linny's checks.
6. **Before release:** Contesta, Commela, and Lawra (handing customized Linux
   ISOs to others).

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
