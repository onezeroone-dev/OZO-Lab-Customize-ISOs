# OZO-Lab-Customize-ISOs: history

Finished work moved out of STATUS.md so that resuming reads less. Newest snapshot first; each is verbatim.

## 2026-12-26, fifth session: finished text moved out of STATUS.md

The release, the install test and Contesta's follow-up run are done; this is the text STATUS.md held before, verbatim.

**Released: v1.2.0** (2026-12-25, PR #5, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.0; **on the PowerShell Gallery, signed and verified** the same day, LOG.md). Decisions D30 (single file keeps repeats) and D31 (Catch fix in 5a/5b); Commela's and PaulBlart's reviews done. It holds: multi-file `-PublicKeyPath` (D28, 2026-12-24);
the **GPL-3.0-only** switch (LICENSE, `.COPYRIGHT`, `.NOTES`, README,
CHANGELOG; 1.1.0 and earlier keep GPL-2.0-only) with four licence tests;
the D6p test gap closed; Live tests opted into with `OZO_LIVE_TESTS=1`
and failing, naming the requirement, when one is missing (D29); and
**`Tests/Unit/Characterization.Tests.ps1`** (69 tests, ISO plan step 5a):
the outward contract (exit codes, ISO names and locations, ACLs, D6, D7,
D15, D16, D17, message levels and order, pipeline output) pinned at the
script's boundary; its header names the five sites 5a/5b may re-point.
It also passes on 1.1.0 except the two array-key cases. **Contesta:
green and sound** for 1.2.0, and the characterization file fit for 5a
(2026-12-25, two rounds; mutants in LOG.md). The script itself is
unchanged since 2026-12-24.

**v1.2.1 is released on GitHub (2026-12-26, fourth session: PR #6, merge `b857693`, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.1); **on the PowerShell Gallery, signed and verified** the same day (the consultant's nupkg check passed: dependencies `[1.11.0]`, `[1.2.2]`, `[1.4.0]`, signature, script equal to the tag; LOG.md). **Install test from the real Gallery passed** on the lab client (Windows PowerShell 5.1: `Install-Script`, and `Install-PSResource -Reinstall` with PSResourceGet 1.3.1; LOG.md).** The script requires exactly OZO 1.11.0, OZOLogger **1.2.2** and OZOFiles 1.4.0 (DECISIONS.md, D33 and D34). The README relies on `Install-Script` and has one PSResourceGet sentence (plan decision 10). The human confirmed that the test runner exits 1 on any failure, not the failure count. **Contesta's official run: green and sound** (2026-12-26): 520 passed, 4 skipped, exit 0 on 7 and 64-bit 5.1; `Requires.Tests.ps1` from 32-bit 5.1 24 passed, 0 skipped (every refusal case ran, which closes her earlier gap); PSSA 0; `Characterization.Tests.ps1` byte-identical to the last commit; mutants in LOG.md. Report: `~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-1.2.1-pin-1.2.2.md`. The four skips are the OZO and OZOFiles 5.1 refusal cases: those exact versions are installed for all users on `ZA-XPS-8940`. OZOLogger 1.2.2 is not installed there, so its refusal cases run; once it is, the count is 6.

- **Release 1.2.1** (`merge-release` on the human's go; the human publishes; the consultant verifies the package: dependencies `[1.11.0]`, `[1.2.2]`, `[1.4.0]`, also spelled `[1.11.0, 1.11.0]`; signature; script equal to the tag). Then the clean-VM install from the real Gallery (`~/Git/Orchestrator/claude/global-projects/ozo-lab/STATUS.md`, step 8).

- **Done 2026-12-26: Contesta's F1 is closed** (Pshelly's test, Contesta's official run: green and sound). `Tests/Unit/Requires.Tests.ps1` has a Describe that checks, per module, `Older` below `Exact` and `Newer` above it, through `[Version]::Parse` (a cast of a missing value gives `$null`, and the comparison would pass). Official run: 523 passed, 4 skipped, exit 0 on 7.6.11 and 64-bit 5.1 with `-ExpectedSkipped 4`; `Requires.Tests.ps1` from 32-bit 5.1 27 passed, 0 skipped; PSSA 0; the script unchanged from `v1.2.1`, `Characterization.Tests.ps1` and the pins file unchanged. Report, with the mutants: ~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-post-1.2.1-test-fix.md. Her note: mutate a scratch copy, never the repo's pins file (Pshelly changed and restored the real one).

## 2026-12-26, third session: finished text moved out of STATUS.md

The pin moved to OZOLogger 1.2.2, the findings below were closed, and Contesta made the official run; this is the text STATUS.md held before, verbatim.

**Second session of 2026-12-26 (committed and pushed on `development`, not released; Contesta hasn't run this state):** Pshelly closed Contesta's low test findings; the script, CHANGELOG and `Characterization.Tests.ps1` are unchanged. The runner exits 1 on any failure (256 failures read as 0 in Git Bash before), prints the skip count and takes `-ExpectedSkipped` and `-Path`; `$PinnedRoot` is removed when extraction throws; the tests' module versions are in one file, `Tests/Support/OZOTestPins.ps1`; new `Tests/Unit/Runner.Tests.ps1` (10 tests). Her runs: 518 passed, 6 skipped, exit 0 on 7 and 64-bit 5.1; from 32-bit 5.1 `Requires.Tests.ps1` 24 passed, 0 skipped (the six 5.1 refusal tests ran); PSSA 0. She reworded `README.md:242` (the runner's exit code).

- **For the human to confirm:** the runner's exit code is 1, not the failure count (developer tooling, not in the Gallery package; the README said the count).
- **Next, in order** (plan `~/Git/Orchestrator/claude/plans/ozo-lab-exact-module-versions-plan-1.md`, decisions 8 to 10, steps 4a and 4b): OZOLogger 1.2.2 is released and published; then Pshelly moves the OZOLogger pin from 1.2.1 to **1.2.2** here (the human, 2026-12-26; every place is listed in her report in the session log below, and the tests' "newer" and "older" fakes move up with it); Commela adds one PSResourceGet troubleshooting sentence to the README (`Install-PSResource -Name <script> -Reinstall`; no `Update-Script`) and reads the new comments; a new Contesta makes the official run on 7, 64-bit 5.1 and 32-bit 5.1; then the release, on the human's go. Text below that names OZOLogger 1.2.1 as the pin, or lists these findings as open, is superseded by this block.
- **THREAT-MODEL.md** now says what the exact pin limits and doesn't (PaulBlart's wording, `~/Git/Orchestrator/claude/reviews/2026-12-26-paulblart-ozo-lab-implement-prerequisites-1.0.1-to-1.0.5.md`); Commela hasn't read it yet.

**1.2.1 is built, committed and pushed on `development` (2026-12-26), not released.** Exact module versions (DECISIONS.md, D33); the README relies on `Install-Script`. Tests: 508 passed, 6 skipped, exit 0 on 7 and 5.1; PSSA 0; Characterization 69/69, file unchanged. **Contesta: green with gaps** (2026-12-26): the six 5.1 refusal tests have never executed on this host (pins installed for all users). Report: `~/Git/Orchestrator/claude/reviews/2026-12-26-contesta-ozo-lab-customize-isos-1.2.1.md`.

- **Release 1.2.1** (`merge-release`, then the human publishes; the consultant verifies the package: dependencies `[1.11.0]`, `[1.2.1]`, `[1.4.0]`, also spelled `[1.11.0, 1.11.0]`; signature; script equal to the tag). Waits for the human. Plan: `~/Git/Orchestrator/claude/plans/ozo-lab-exact-module-versions-plan-1.md`, step 7.
- **Before or after release:** Close the 5.1 gap: Contesta's official run of `Requires.Tests.ps1` from 32-bit 5.1 (command in [KNOWLEDGE.md](KNOWLEDGE.md), "Environment and commands"). Pshelly ran it on 2026-12-26: 24 passed, 0 skipped, exit 0, the six 5.1 refusal tests among them.
- **Pshelly's low test findings are closed in the working tree (2026-12-26), not committed, not yet audited by Contesta:** the runner prints `Skipped tests: <n>` and takes `-ExpectedSkipped` and `-Path`; it exits 1 on any failure (the failure count read as 0 from Git Bash at 256: confirmed); `OZOTestModules.ps1` removes its folder when extraction throws; `KNOWLEDGE.md`'s version line is corrected; new `Tests/Unit/Runner.Tests.ps1` (10 tests) and `Tests/Support/OZOTestPins.ps1` (the pinned versions, one line per module). Her runs: 518 passed, 0 failed, 6 skipped, exit 0 on 7.6.11 and 64-bit 5.1; PSSA 0; `Characterization.Tests.ps1` unchanged. One README sentence (the runner's exit code) changed with it.
- **The OZOLogger pin moves to 1.2.2** (GPL-3.0-only) once that module is released and tagged `v1.2.2` (the human, 2026-12-26): the script's line 2 and `.NOTES`, OZOLogger's line in `Tests/Support/OZOTestPins.ps1`, then the README, CHANGELOG and KNOWLEDGE.md wording.
- **THREAT-MODEL.md** still says exact versions are "not built": reword after PaulBlart checks what the pin buys (plan step 5; it rides with his queued Implement-Prerequisites review).

## 2026-12-26: finished text moved out of STATUS.md (housekeeping)

### What the script is, and the 1.1.0 release

`ozo-lab-customize-isos.ps1` builds the two Windows ISOs and the AlmaLinux and
Debian ones for OZO Lab (global project:
`~/Git/Orchestrator/claude/global-projects/ozo-lab/`). **Released: v1.1.0**
(2026-12-19, PR #4, https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.1.0),
published to the PowerShell Gallery by the human and verified by the
consultant the same day. History: [LOG.md](LOG.md).

**1.1.0 (D26) is finished and proven.** `SecureISO` also grants Read to
`S-1-5-83-0` and the Hyper-V capability SID, so a Hyper-V VM can start from an
ISO rebuilt after it was attached. The human reinstalled both Linux twins from
1.1.0 ISOs built after the VMs existed: no extra step; Linny confirmed the ISOs
carry `(A;;FR;;;S-1-5-83-0)`. The
[plan](plans/ozo-lab-customize-isos-vm-read-access-plan-1.md) is complete.
