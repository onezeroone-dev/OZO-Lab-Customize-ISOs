# Plan

## Goal

The script is understood, reviewed, documented to the house standard and covered by an automated Pester suite that runs on a normal workstation with disk-image, DISM and `oscdimg` calls mocked, with Gallery users unaffected (backwards compatibility kept).

## Milestones

Legend: `[x]` done · `[~]` in progress · `[ ]` pending · `[-]` dropped

- [x] **M1: Understand the project**: ISO build pipeline, inputs from the previous step and OZO-Lab (then OZO-AD-Lab), outputs for Create-VMs. Started 2026-12-04 (first read done). Plan: [plans/ozo-ad-lab-customize-isos-onboarding-plan-1.md](plans/ozo-ad-lab-customize-isos-onboarding-plan-1.md), section (a). Done 2026-12-05 through the phase 1 reviews (M5).
- [-] **M2: Initial code review**: Pshelly's review grouped must fix / should fix / consider, with PSScriptAnalyzer results. Plan section (b). Folded into M5 and M6 on 2026-12-05.
- [-] **M3: Comments and documentation pass with Commela**: house comment style, help and README accuracy. Plan section (c). Folded into M7 on 2026-12-05.
- [-] **M4: Automated test suite**: Pester unit suite with mocks, plus a separate opt-in live set. Plan section (d). Folded into M6 on 2026-12-05: the unit suite exists (`Tests/Invoke-UnitTests.ps1`). The live set wasn't built; the real run on rebuild day covers it.

## Plan variants

| Plan file | Status | Notes |
|---|---|---|
| `plans/ozo-lab-customize-isos-linux-isos-plan-1.md` | Done 2026-12-13 | AlmaLinux and Debian ISOs, released in v1.0.0 (D12 and the decisions after it) |
| `plans/ozo-lab-customize-isos-almalinux-hands-off-plan-1.md` | Draft | Linny, 2026-12-09; item 6 (the guard) built; STATUS step 5 |
| `plans/ozo-lab-customize-isos-debian-hands-off-plan-1.md` | Draft | Linny, 2026-12-09; the swap fix and item 6 done; STATUS step 5 |
| `plans/ozo-lab-customize-isos-vm-read-access-plan-1.md` | Done 2026-12-19 | 1.1.0, VMs can read a rebuilt ISO (D26); option (d) chosen, (a), (b) and (c) rejected (D26) |
| `plans/ozo-ad-lab-customize-isos-onboarding-plan-1.md` | Superseded | Onboarding plan written by Pshelly 2026-12-04; never approved, superseded by the OZO Lab rework on 2026-12-05 |

## OZO Lab rework (from 2026-12-05)

Cross-repo plan and release order: `~/Git/Orchestrator/claude/global-projects/ozo-lab/OVERVIEW.md`. M2 and M4 above are delivered through these milestones.

- [x] **M5: Phase 1 reviews.** 2026-12-05 (Pshelly, Dinny, Commela, Lawra, Contesta, PaulBlart); findings in `~/Git/Orchestrator/claude/global-projects/ozo-lab/REWORK-PHASE1-REVIEW.md`.
- [x] **M6: Folder default, safety fixes and first Pester suite** (Pshelly). Done 2026-12-05: 1.1.0, `.AUTHOR`, D3's three defects; 25/25 on 7 and 5.1. History: Built 2026-12-05: 14/14 on 7.6.10 and 5.1, PSSA 0. Left: `.AUTHOR`, the three defects in D3.
- [x] **M7: Docs and licensing** (Commela, Lawra), then Contesta's audit. Docs and licensing done 2026-12-05 (README, CHANGELOG 1.1.0, help, comments, SECURITY.md, `.NOTES` licence paragraph; D6 rerun fix by Pshelly). Contesta audited the suite; after the fixes from her audit, her final official run was green and sound, 39/39 on both editions (2026-12-05).
- [-] **M8: Release 1.1.0** (D5). Superseded by M9 on 2026-12-09 (D12).
- [ ] **M9: Release `ozo-lab-customize-isos` 1.0.0** (D12), per the OZO Lab release order, after a first install from the Linux ISOs. Built, reviewed and documented by 2026-12-10; what's left is in [STATUS.md](STATUS.md).
- [x] **M10: Release 1.1.0, VMs can read a rebuilt ISO** (D26). Released 2026-12-19. Plan: [plans/ozo-lab-customize-isos-vm-read-access-plan-1.md](plans/ozo-lab-customize-isos-vm-read-access-plan-1.md). Steps 1 (PaulBlart) and 2 (Live experiment) done 2026-12-19; code next.
- [x] **M11: Release 1.2.0** (D28 multi-file `-PublicKeyPath`, GPL-3.0-only, D29 live-test opt-in). Built 2026-12-24/25; Contesta green and sound 2026-12-25; the human answered 0a (D30); Commela and PaulBlart reviewed; released 2026-12-25 (PR #5, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.0) and verified on the PowerShell Gallery the same day.
- [x] **M12: Characterization tests for ISO plan step 5a** (`Tests/Unit/Characterization.Tests.ps1`, Pshelly). Done 2026-12-25: 69 tests; Contesta: fit for 5a, all her mutants killed (LOG.md). The slim-down itself (5a, 5b) follows the ISO customizers plan in Orchestrator.
