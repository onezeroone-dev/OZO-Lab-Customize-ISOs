# Status: resume here

Last handoff: 2026-12-09

**This repo replaces OZO-AD-Lab-Customize-ISOs (D12)** and will also build
the Linux lab's ISOs. Releases as `ozo-lab-customize-isos` **1.0.0**; ignore
the 1.1.0 and "Windows-only" notes below.

Part of the OZO Lab rework (decisions and release order:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/OVERVIEW.md`; cross-repo
next steps: that folder's `STATUS.md`). Windows-only; keeps its name until
Linux elements are added. Next release **1.1.0** (D5; latest tag v1.0.1).

**Built since 2026-12-07** (details in [DECISIONS.md](DECISIONS.md)):
- **D8:** evaluation ISOs mount at `<lab>\Mount\<ISO name>` through
  mountvol, never a drive letter; a missing `Mount` fails validation (the
  human approved both).
- **D9:** builds in admin-only staging at `<lab>\Mount\<label>.staging`,
  never writing into `Builds`; reparse points in `Builds` refused; robocopy
  `/XJ /SL`; the ISO's files win on clashes; ISOs go to the operator's
  Downloads; a loose legacy `C:\ozo-ad-lab` gets a warning.
- **D10:** the "Press any key to boot from CD or DVD" prompt stays.
- **D11** (PaulBlart's F1/F3, approved): the ISO gets its explicit ACL
  (operator, Administrators, SYSTEM) while still in `ISO\`, then moves;
  junctioned Downloads refused; only `C:\Windows\explorer.exe` identifies
  the operator, and two accounts are refused.

**Build test, Verified:** with D8 only, both ISOs built from mounted
folders, no Zone.Identifier, rerun skipped both with exit 0 (2026-12-07).
With D9-D11, both ISOs built from staging (2026-12-08) and the lab
installed from them. Not checked: the ISO's ACL in Downloads.

**Tests:** 98/98 on 7 and 5.1, PSSA 0 (Pshelly, 2026-12-08). Contesta's
audit (2026-12-07): green and sound with gaps, which Pshelly filled (staging
ACL check, move without `-Force`). Commands in [KNOWLEDGE.md](KNOWLEDGE.md).

## Blocker

None.

## Next steps

0. **Start here: Linux ISOs.** Three draft plans in [plans/](plans/); begin
   with `ozo-lab-customize-isos-linux-isos-plan-1.md`. **The human decides**
   its eight questions, plus whether the test mail relay runs only on request
   (debian hands-off plan; Linny and PaulBlart recommend that). Pshelly, Linny
   and PaulBlart review step 3a (the optional public key). Then Pshelly does
   step 1 (rename), and Linny boots the small-file variant.
   **Fix too (Pshelly, from reading, not run):** `oscdimg` writes straight
   into `ISO\`, so a failed build's partial ISO is skipped as finished on the
   next run, with exit 0 (`ozo-ad-lab-customize-isos.ps1:323-333`).

1. **The human, when convenient:** `icacls "$HOME\Downloads\OZO-AD-Lab-Server.iso"`
   shows the operator, Administrators and SYSTEM, none `(I)`.
2. **Done 2026-12-08 (Commela):** help, README (now 9 steps), CHANGELOG,
   licence wording; the two-accounts refusal message (`:89`) lost its
   "(SID))" and its assertion (`Tests\Unit\CustomizeISOs.Tests.ps1:960`)
   changed with it; every reparse-point check is commented as load-bearing
   (Implement-Prerequisites D22: the operator can turn a build folder into
   a junction, and these checks are what refuse it). 98/98 on 7 and 5.1.
   Pshelly then made the two-accounts test use translatable SIDs and pin
   the names (locale-safe). **Contesta 2026-12-08: green and sound, 98/98
   on 7 and 5.1, PSSA 0.** Optional (Pshelly, low): a fixed well-known SID
   instead of the current user's at `Tests\Unit\CustomizeISOs.Tests.ps1:955`
   (a domain SID may not translate offline); `$PesterBoundParameters` at
   `:964`.
3. **Optional (PaulBlart):** a test that a hidden child reparse point in
   `Builds\<X>` is refused (the walk uses `-Force`, `:587`, so it should be).
4. **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`):
   includes whether `mountvol /D` on a junction removes only the junction.
5. **At release** (after OZO-Lab v2.0.0): CHANGELOG dates, and make
   *Downloads* italic throughout the CHANGELOG (the 2026-12-05 rows write it
   plainly; the human agreed 2026-12-08); then `merge-release`.

## Done but unverified

- The Live set has never run elevated.

## Open questions

- None.
