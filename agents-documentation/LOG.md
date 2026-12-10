# Session log

Newest first. Use 3–6 lines per session.

## 2026-12-10 (Contesta's audit, and the tests she asked for)

- Agents: the consultant, Contesta, Pshelly.
- Contesta: green and sound at 322. 116 mutants, on 7 only: 71 killed, 45 survived. Pshelly added 14 tests and tightened others; no script change; 336/336 on 7 and 5.1. Not audited yet.
- **Survived, now killed (16):** P05b P05c P06a P29a P29b P29d P30; K05 K07 K09; X05a X21 X29; I01; R18 R29. Pshelly rewrote these mutants from the descriptions, on 7.
- **Survived, fine as they are (29):** ISO-structure guards, reachable only on an ISO other than the pinned one (add P11 and P12 cases when the pins next move): P08a P10a P10b P10c P11a P11b P11c P11d P12a P12b P12c P13 P16 P17 P21b. Equivalent or minor: P06b P09 P32; K03 K14 K15a K15b K15c K20 K26; X31; N01 N05; R31.

## 2026-12-10 (kept ISOs, small fixes, security review)

- Agents: the consultant, Pshelly (two copies), PaulBlart.
- Pshelly built D15 and four small fixes; 300/300 on 7 and 5.1. 12 mutants of D15's code, all killed (writer checks, reparse and file checks, `Prepared`, both-places check, key remedy).
- PaulBlart: 0 critical, 0 high, 1 medium (F1), 4 low. The human decided each (D16); F1, F4 and F5 are next.
- None of the four OZO Lab repos holds the agents' public key, in files or history (checked).

## 2026-12-10 (Linux ISOs built)

- Agents: the consultant, Linny, Pshelly.
- The human answered the plan's six questions. Pshelly renamed the script and built plan steps 1-3a (269/269 on 7 and 5.1); Linny rewrote "What the customizer writes".
- The Windows ISOs renamed `OZO-AD-Lab-Windows-Client.iso` and `-Server.iso`. Nothing booted on Hyper-V.

## 2026-12-09, evening (step 3a and countdown reviewed; Builds renamed)

- Agents: the consultant, Pshelly, Linny, PaulBlart.
- Step 3a: sound. Pshelly prototyped the key parser on 5.1 and 7; Linny's four nested installs work with and without a key (top-level `/ozo-root-keys.cfg`); PaulBlart: countdown fine once the guards are built (plan 3b). Six questions left for the human.
- `Builds\Windows Client` and `Builds\Windows Server`; the old names still work. 101/101 on both editions. The old repo is archived and no longer cloned.

## 2026-12-09, later (decisions made)

- Agents: the consultant.
- The human answered all nine questions: pinned versions, `-AD`/`-Linux`, `-LabPath`, opt-in relay and the rest (linux-isos plan, "Decisions"). The menu counts down 60 seconds, and Enter skips the wait.
- Evidence that the stock ISOs ejected on Hyper-V: both DVD drives empty, and "File" ahead of the DVD in both boot orders. OZO-Linux-Lab-Install-VMs archived.

## 2026-12-09 (new repo; Linux ISO plans)

- Agents: the consultant, Linny, Pshelly, PaulBlart.
- Created from OZO-AD-Lab-Customize-ISOs (D12). Linny's three plans; Pshelly prototyped the PowerShell ISO patching (sound, byte-identical on 5.1 and 7, under 6 s); PaulBlart: sound direction, no critical or high.
- The human's idea: an optional public key path (plan step 3a). Nothing built yet; no tests run (no code changed).

## 2026-12-08 (two-accounts test pinned; green and sound)

- Agents: consultant, Pshelly, Contesta
- Contesta: 98/98 but the two-accounts test used untranslatable SIDs (I1 SID-for-name, I2 no translation survived; an old gap). Pshelly switched to translatable SIDs with locale-safe expected names. Rerun: green and sound; I1-I7 and W1 killed.

## 2026-12-08 (docs pass, D22 comments)

- Agents: consultant, Commela, Contesta
- Commela's docs pass; refusal message reworded (test updated); reparse-point checks commented as load-bearing after PaulBlart showed the operator can junction a build folder (Implement-Prerequisites D22). 98/98. Contesta's rerun in progress at handoff.

## 2026-12-08 (D9 built, D10, D11)

- Agents: consultant, Pshelly, PaulBlart, Contesta
- Pshelly built D9 staging and D11 (F1/F3); the human kept the boot prompt (D10). Contesta's gaps filled. Real build from staging produced both ISOs and the lab installed from them. 98/98.

## 2026-12-07 (Contesta's audit gaps)

- Agents: Pshelly
- Tests only: a staging folder that reads back not admin-only is refused (nothing mounted, staging removed, exit 1); the move to Downloads is asserted without `-Force`. Each kills its mutant. 98/98 on 7 and 5.1.

## 2026-12-07 (PaulBlart F1, F3; D11)

- Agents: Pshelly
- ISO gets its protected ACL in `ISO\` before the move; no by-path ACL/unblock after it; Downloads reparse-point refusal. Desktop account: only `%SystemRoot%\explorer.exe`, refuse on several accounts. GetOtherWriters mask now tested bit by bit.
- 97/97 on 7 and 5.1; 11 new tests fail on the old script. Not pushed.

## 2026-12-07 (D9 built, worktree `operator-access`)

- Agents: Pshelly
- Built D9 in a worktree: staging in `Mount`, robocopy, reparse refusals, operator's Downloads, legacy warning. 16 new unit tests, 3 new Live tests. `mountvol /D` on a junction unconfirmed (unelevated: Access is denied, exit 1, nothing changed). Not merged or pushed.

## 2026-12-07 (Mount folder, D8; build test)

- Agents: consultant, Pshelly, PaulBlart
- First build-test run: both ISOs reached oscdimg, which failed with "Access is denied" on `Builds\<X>\Autounattend.xml` (probably the hand-fill `icacls`, see Implement-Prerequisites KNOWLEDGE.md). The human approved D8's sub-folders and fail-on-missing-Mount. PaulBlart's operator-access design became D9 (item 1 open).
- Added `.gitattributes` (`* text=auto eol=crlf`) and renormalised, in its own commit.
- The human decided the evaluation ISOs mount in `Mount`, not to drive letters (D8). Pshelly built it with `Mount-DiskImage -NoDriveLetter` and mountvol, stale mount point cleanup and 11 unit tests (fail on the old code), plus a Live set. 50/50 on 7 and 5.1; PSSA 0. Live tests not yet run elevated.

## 2026-12-05 (OZO Lab rework, phase 2 step 4: Contesta's audit)

- Agents: consultant, Contesta, Pshelly, Commela
- Contesta audited the suite: no test checked which edition is exported (proven by swapping indexes). Pshelly added it and five failure-path tests, fixed the Unblock-File handling (D7, the human's call) and bracket paths (`-LiteralPath`), and gave the messages the exact `Unblock-File` command.
- Commela reviewed comments, help, README and CHANGELOG. Contesta's final official run: green and sound, 39/39 on 7 and 5.1.
- The human chose a build test from the local `development` branches before any release, with `C:\ozo-lab` hand-filled from a local `git archive` of OZO-Lab (global OVERVIEW.md, "Build test before release").

## 2026-12-05 (OZO Lab rework, phase 2 step 4)

- Agents: consultant, Commela, Pshelly, Lawra, PaulBlart
- Commela rewrote the README (the customization operator's last step, ending in the ISO hand-over), CHANGELOG 1.1.0, help and comments. She found a rerun exited 1; the human chose skip and exit 0 (D6), and Pshelly built it with 4 tests (29/29).
- Lawra added the `.NOTES` licence paragraph and SECURITY.md (PaulBlart reviewed); the human chose same-organisation hand-over wording. Write-up links now use `ozo-lab-part-*`. The onboarding plan was marked superseded.

## 2026-12-05 (OZO Lab rework, phase 2 step 3a)

- Agents: consultant, Pshelly
- 1.1.0 (D5): `.AUTHOR` onezeroone.dev, ISO dismounted after failures, no appending to a leftover `install.wim`, exit 1 on failure, `#Requires` OZOLogger 1.1.0 only. 25/25 on 7 and 5.1.

## 2026-12-05 (OZO Lab rework, phase 2 step 1)

- Agents: consultant, Pshelly
- Pshelly made the `C:\ozo-lab` default with fallback, real `-WhatIf`, the oscdimg exit check and quoting, and the first Pester suite: 14/14 on 7.6.10 and 5.1; PSSA 0.
- The human chose 2.0.0, the remaining defect fixes and the onezeroone.dev author address (D2-D4).

## 2026-12-05 (OZO Lab rework, phase 1)

- Agents: consultant, Pshelly, Dinny, Commela, Lawra, Contesta
- The human decided the OZO Lab rework (merges, "OZO Lab" naming, frozen old Gallery names, OZO-AD-Lab renamed OZO-Lab at release); see `~/Git/Orchestrator/claude/global-projects/ozo-lab/OVERVIEW.md`.
- Read-only phase 1 reviews of this repo; findings in `~/Git/Orchestrator/claude/global-projects/ozo-lab/REWORK-PHASE1-REVIEW.md`. Nothing in the repo changed.
- STATUS.md rewritten for the rework.

## 2026-12-04

- Agents: consultant, Pshelly
- Onboarded the repo: read the README, CHANGELOG and script; ran a PSScriptAnalyzer and parser baseline (clean apart from trailing whitespace).
- Created `agents-documentation/` and the onboarding plan; recorded early findings (`-WhatIf` not honoured, `oscdimg` exit code ignored, unquoted paths, partial-failure leftovers) in KNOWLEDGE.md.
- No code or project docs changed. No test suite exists (critical).
