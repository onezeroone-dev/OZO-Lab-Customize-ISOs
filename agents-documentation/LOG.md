# Session log

## 2026-12-26, sixth session (`SECURITY.md` matched to the threat model)

Agents: the consultant, Commela.
- `SECURITY.md` gained "Attacks from accounts on the same computer" and the earlier layout's changeable answer files; D4, D16, D23 and D27 got dated notes. The consultant's mistake, undone: the Orchestrator paths in THREAT-MODEL.md were taken out and put back the same day: they are there by design (`~/Git/Orchestrator/claude/reviews/2026-12-25-paulblart-threat-model-inheritance.md`).
- Documentation only: no suite run.

## 2026-12-26, fifth session (housekeeping)

Agents: the consultant. Documentation only: finished text moved from STATUS.md to HISTORY.md, word for word. No code changed, no suite run.

## 2026-12-26, fourth session (v1.2.1 released)

Agents: the consultant, Pshelly (the pins' order test), Contesta (official run and audit).
- `merge-release` on the human's go: PR #6 squash-merged (merge `b857693`), release v1.2.1 (https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.1), the tag fetched and equal to the merge commit, `development` rebuilt from `main`. Pre-merge checks: repo settings on, Gallery description under 4000 characters, README credit and copyright line current. Contesta's test findings stay for Pshelly after the release (the human's decision).
- The human published v1.2.1 to the PowerShell Gallery the same day. The consultant's nupkg check passed (Windows PowerShell 5.1, unelevated, the package downloaded from `api/v2/package`): id and version; dependencies OZO `[1.11.0]`, OZOLogger `[1.2.2]`, OZOFiles `[1.4.0]`, equal to the tag's `#Requires` line; signature Valid, the Sectigo certificate, timestamped; the script before its signature block byte-identical to `git archive` of `v1.2.1`.
- **Install test from the real Gallery: passed** (the consultant; the OZO AD Lab Windows 11 client, Windows PowerShell 5.1.26100.10248, PowerShellGet 1.0.0.1, which had only OZO 1.10.0 and OZOLogger 1.2.1). `Install-Script -Name ozo-lab-customize-isos -Force` installed 1.2.1 (signature Valid) and OZO 1.11.0, OZOLogger 1.2.2 and OZOFiles 1.4.0 beside the older versions; `-WhatIf` then ran to "Process complete", exit 0. With the three pinned versions deleted the script was refused by `#Requires`, exit 1; `Install-PSResource -Name ozo-lab-customize-isos -Reinstall` (PSResourceGet 1.3.1 on 5.1) exited 0 and brought the modules back, and the script ran as before. So the README's PSResourceGet sentence holds on Windows PowerShell 5.1. Not run: PowerShell 7 on this pass (step 3's local-repository test covered it).
- Pshelly closed Contesta's F1 (the pins' order test, three tests). Contesta's official run: green and sound; 523 passed, 4 skipped on 7 and 64-bit 5.1 (`-ExpectedSkipped 4`), 27 and 0 from 32-bit, PSSA 0. Mutants: CI121T-M4b (`Older` equal to `Exact`), M4c (`Older` 1.2.3), M5b (`Newer` 1.2.1), M6a (no `Older`), all killed on 7 and 64-bit 5.1; M6b (no `Newer`) killed on 7; M7 (OZO `Older` 1.9.1 and OZOFiles `Newer` 1.4.0): the OZOFiles half killed, the OZO half survived as expected (the old M4a, harmless). A usage limit stopped her once; resumed, same tree (her diff hash).

## 2026-12-26, third session (OZOLogger pin 1.2.2; Contesta's official run)

Agents: the consultant, Pshelly (pin move), Commela (README, CHANGELOG, DECISIONS and KNOWLEDGE wording), Contesta (official run and audit).
- Pshelly: OZOLogger pin 1.2.1 to 1.2.2 (D34): script `:2` and `.NOTES`, `Tests/Support/OZOTestPins.ps1` (Exact 1.2.2 from tag `v1.2.2`, Older 1.2.1, Newer 1.2.3). Her `sed -i` turned three files to LF; restored to CRLF before any test ran.
- Commela: one PSResourceGet sentence in the README (proven on PowerShell 7 with PSResourceGet 1.2.1 only), the CHANGELOG row, D33's "Answered since" line, KNOWLEDGE sentences split.
- The human: the runner's exit 1 on any failure is confirmed; no "start a new PowerShell window" sentence in the README.
- Contesta: green and sound. 520 passed, 4 skipped on 7 and 64-bit 5.1; 24, 0 skipped from 32-bit; PSSA 0. Mutants killed: CI122-M1 (line 2 back to 1.2.1), M1b (line 2 and `.NOTES`), M2 (`.NOTES` stale), M3 (pins `Exact` 1.2.1), M5a (`Newer` equal to `Exact`), R1 (all `exit 1` to the count), R1a (the old `exit $Result.FailedCount`), R2 (`exit 0`), R3 (`-ne` to `-gt`), R4 (`FailedCount -gt 0`), R5 (`-ge 0` to `-gt 0`), R6 (wrong skip number). Survived: M4a (`Older` 1.2.0, harmless), M4b (`Older` equal to `Exact`, green without `-ExpectedSkipped`), M4c (`Older` 1.2.3), M5b (`Newer` 1.2.1): her low finding F1.

## 2026-12-26, second session (test findings; OZOLogger 1.2.2 first)

Agents: the consultant, Pshelly (low test findings).
- Pshelly: runner exits 1 on any failure, `-ExpectedSkipped`, `-Path`; `$PinnedRoot` removed on a throw; `OZOTestPins.ps1`; `Runner.Tests.ps1`. 518 passed, 6 skipped on 7 and 5.1; six 5.1 refusals ran from 32-bit 5.1. Not yet Contesta's run.
- THREAT-MODEL.md reworded after PaulBlart's check (the pin limits accidents and drift).
- The human: OZOLogger 1.2.2 (GPL-3.0-only) is released first and the pin moves to it. Pin places: script `:2`, `:69`; `Tests/Support/OZOTestPins.ps1:19` (`Exact` 1.2.2, `Older` 1.2.1, `Newer` 1.2.3); `CHANGELOG.md:5`; `KNOWLEDGE.md:10,33,35,37`; a new DECISIONS entry.

## 2026-12-26 (consultant: member threat model agreed)

- Agents: the consultant; PaulBlart (drafted the file and its report earlier the same day).
- The member threat model agreed with the human, choice by choice (D32): tier Published; D25 in scope and still accepted; D9 reopens with D25.
- The human withdrew D16 I4: every OZO Lab script will require exact module versions (not built).
- Documentation only: no code changed, no suite run. The new file is ASCII; links checked.

## 2026-12-25 (consultant: v1.2.0 released)

- Agents: the consultant. The human approved the drafts.
- PR #5 squash-merged as `a9dfa8845c542d5c87982e454b6923d9d6050e32`; release https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.2.0 (tag checked: points at the merge commit). `development` rebuilt from `main` and force-pushed with lease.
- The human published to the PowerShell Gallery. The consultant's nupkg check passed: id `ozo-lab-customize-isos`, version 1.2.0; dependencies OZO 1.10.0, OZOFiles 1.3.0, OZOLogger 1.2.1 = `#Requires`; signature Valid, thumbprint 19427FB7..., timestamped; script = `git -c core.autocrlf=false archive v1.2.0` + CRLF + signature block. The ISO customizers work (OZO Systems Automation STATUS, step 5) is told.

## 2026-12-25 (consultant: 1.2.0 pre-release reviews; decisions D30, D31)

- Agents: the consultant, Commela (wording review), PaulBlart (security review). Both read only; the consultant applied the edits.
- The human: 0a, keep a single file's repeats (D30); 0b, both reviews; step 1, fix the `OzoISO` missing `Catch` in 5a/5b (D31).
- PaulBlart: OK to release. I-1 (Informational) several keys give root on every VM, shared comment; attribution survives through logged fingerprints. I-2 (Informational) `OZO_LIVE_TESTS` is shared with Implement-Prerequisites; set per session. No injection path (each key line is rebuilt; `command=`/`from=` refused; NUL refused); probe in scratch, 11 cases. Both notes now in the README.
- Commela: must-fix CHANGELOG date (aligned to 2026-12-25); should: exit-code table and key bullets name the 10-key refusal, D30 rule stated in help, README and CHANGELOG, `HelpMessage` wording, `-File` caveat in help, comments in the merge code, Live test house-style comments, `OZOLiveTest.ps1` failure message ("can't run without:"), private Orchestrator paths removed from public test headers. Applied, except the runtime message nits at `:770` and `:1243` (deferred to 5a/5b). Her "For Lawra" relicensing question: the human is the sole copyright holder and chose GPL-3.0-only (2026-12-19); the "directed and reviewed" credit dates from 1.0.0 and is true; left as is.
- Consultant's run after the edits: 495 passed, 2 skipped, exit 0 on pwsh 7.6.11 and 5.1; PSSA 0. Edits were comments, help, docs and a test-only message; no logic change, so Contesta's audit stands.

## 2026-12-25 (consultant: 1.2.0 release prep and plan step 5a, overnight; Contesta green and sound)

- Agents: the consultant, Pshelly (three jobs: GPL switch, D6p, live opt-in; characterization tests; Contesta's findings; entries below), Contesta (audit, two rounds).
- Contesta round 1 at the characterization commit: 490 passed, 2 skipped (RQ3), exit 0 on 7.6.11 and 5.1, both also `-NonInteractive`; PSSA 0; Live folder unasked 1 passed 7 skipped; MountFolder asked, unelevated: 5 failed naming elevation (rule 3 holds). The characterization file passes on the v1.1.0 script 62/64 (only the two array-key cases fail). D28 sound; licence tests sound; live opt-in sound. Mutants (scratch, fresh pwsh, file alone): K1 ACL without BA, K2 results loop reversed, K3 ISO warnings after the result, K5 RemoveStaging does nothing, K6 D6 skip without unblock, K11 process start at Warning, K15 client index 2, K16 Linux ISOs secured for the running account, K17 Linux ISOs to the running account's Downloads, K21 Linux -WhatIf/declined at Warning: killed. **Survived the file:** K7 prefers ozo-ad-lab when both exist, K8 `OZOADLabDir` alias dropped, K10 key-file line at Warning, K19 operator Downloads line at Warning (all killed by the full suite, K19 only incidentally); **K9** exit code written to the pipeline and **K20** ozo-ad-lab line at Warning **survived the whole suite**. K22 (D6p again) killed by 3 tests. Findings F1 (fragile before 5a: internal-call assertions outside the re-point zones), F2 (pipeline output unpinned), F3 (levels only on some paths), F4 (missing-lab-folder levels), N1, N2; all for Pshelly, none blocking 1.2.0.
- Contesta round 2 after Pshelly's fixes: 495 passed, 2 skipped, exit 0 on all four commands; PSSA 0; script hash unchanged. Mutants: K5, K6, K9, K10, K16, K19, K20, new K23 (`TestExistingISO` always false: 11 failed via the build record), new K24 (`Write-Output` in the catch path: killed by the Stray check), test-side probe T1 (staging fake's Start record deleted: 3 failed): all killed. Verdict: 1.2.0 green and sound; the characterization file fit for 5a; no open findings. Mutants on pwsh 7 only.
- The consultant added the README clause on OZO-Lab enabling two LinuxClasses tests, and recorded D29 (live-test opt-in).

## 2026-12-25 (characterization tests: Contesta's audit findings)

Agents: Pshelly (fix), for the consultant; findings from Contesta's audit of `Characterization.Tests.ps1`.
- **F1:** every built/not-built assertion now goes through the BUILD RECORD helpers (`Assert-CharBuilt`, `Assert-CharNotBuilt`, `Get-CharBuildStep`), fed by the fakes that produce an ISO (`$global:OZOCharBuild`: `Start` per build, `Source` per installer ISO, and others); the clean-build test proves the record is fed (each ISO built once, every step names an ISO). Set-Acl, staging and Unblock-File reads go through INTERNAL STEPS accessors; the header lists every test that reads them as a re-point site. No `Should -Invoke` left in the file.
- **F2:** new "Pipeline output" Describe (clean build, failure, refusal, -WhatIf: `& script` returns nothing); `Invoke-CharChild` returns `Stray`, stdout lines that aren't LOG, DID, "What if:" or echoed answers, asserted empty in the -File and -Confirm tests.
- **F3:** `Assert-CharOnlyInformation` (no Warning, no Error, frame) on every clean path, incl. the `ozo-ad-lab` case, the desktop-account test (now with admin-only lab and Mount folders, as the warning test does) and the key-file tests. **F4:** the missing-lab-folder test pins the frame, four Error results in order and no Warning. **N1:** header says counts go beyond H10. **N2:** one key file passed as a plain `[String]`, as 1.1.0 callers did, besides the array case.
- Mutants (scratch copy in `%TEMP%`, removed; fresh pwsh per mutant; this file only): baseline 69/69; **all 9 killed**: K9 exit code to the pipeline (9 failed), K10 key-file line at Warning (3), K19 operator Downloads line at Warning (1), K20 `ozo-ad-lab` line at Warning (1), failure exits 0 (22), D6 not skipped (4), `S-1-5-83-0` dropped (4), `Set-Acl -Path` (1), D15 kept ISO ignored (5).
- Results: unit 495 passed, 2 skipped (RQ3, by design), exit 0 on pwsh 7 and Windows PowerShell 5.1 (5.1 from Git Bash with `env -u PSModulePath`); the file alone 69/69 on both; PSSA 1.25.0, 0 findings; changed files CRLF, no control characters. README's sibling-clone sentence (OZO-Lab for two LinuxClasses tests) left for Commela. The script is unchanged. Not committed.

## 2026-12-25 (plan step 5a: characterization tests)

Agents: Pshelly (build), for the consultant.
- New `Tests/Unit/Characterization.Tests.ps1`, 64 tests: the outward contract of 1.2.0 (exit codes, ISO names and folders, permissions, D6/D7/D15/D16/D17, message levels, counts and order; never wording), at the script's boundary with every external mocked; what it pins and what 5a/5b may change in it are in its header and KNOWLEDGE.md. README "Running the tests" has one sentence on it. The script is unchanged.
- Mutants (scratch copy in `%TEMP%`, removed; fresh pwsh per mutant; this file only): **25 of 25 killed**: failure exits 0; a Windows and a Linux ISO renamed; `S-1-5-83-0` dropped; list not protected; capability SID typo; BUILTIN\Users added; `Set-Acl -Path`; result Error to Warning; process end at Warning; ISO warnings dropped; lab warning at Information; -AD key warning dropped; D17 inverted (folder skipped); D6 not skipped; D7 skipped anyway; D15 kept ISO ignored; keyed existing ISO skipped; -WhatIf result at Warning; declined sets exit 1; staging not admin-only; server index 1; two desktop accounts exit 0; operator Downloads ignored; caller exit code 0. Runner slips (a comma binding tighter than `+`; `-File` passing a list as one string) first left 7 unapplied; re-run, all killed.
- Results: unit 490 passed, 2 skipped (RQ3, by design), exit 0 on pwsh 7.6.11 and Windows PowerShell 5.1 (documented commands); the new file alone 64/64 on both; PSSA 0 (two findings in the new file fixed first); changed files CRLF, no control characters.
- Not committed (the consultant commits). No elevated or live run.

## 2026-12-25 (1.2.0 release prep: GPL-3.0-only, D6p, live tests fail once asked for)

Agents: Pshelly (build), for the consultant.
- **GPL-3.0-only** (STATUS 0d; model OZO-Lab-Implement-Prerequisites `7ec67b5`): LICENSE is a byte copy of OZOFiles' (working-tree sha256 `230184f6...d2b7f4809` and git blob `f288702d` both equal OZOFiles'); `.COPYRIGHT`, `.NOTES` notice, README License section (sections 15 and 16; 1.1.0 and earlier keep GPL-2.0-only), CHANGELOG 1.2.0 row (dated 2026-Dec-25). SECURITY.md and CLAUDE.md name no licence. Tests: the copyright test now asserts GPL-3.0-only; 3 new (`.NOTES` notice exact, README section, LICENSE hash); all 4 fail on HEAD's files; a README "or any later version" mutant and Contesta's `.NOTES` "either version 3 ... or (at your option) any later version" mutant are both killed.
- **D6p** (STATUS 1): the D6/D7 test's `Set-Acl` mocks record and filter on `-LiteralPath` or `-Path`, and assert no call used `-Path`. Mutant D6p (skip path calls `Set-Acl -Path` on the existing Downloads ISO): old test passes (survives), new test fails (killed). D6m still killed by both. Scratch copy, fresh pwsh child per run.
- **Live tests** (STATUS 7, rule 3): opt-in `$Env:OZO_LIVE_TESTS = "1"`; not asked: skip with that reason, nothing created; asked: a missing requirement fails and is named (`Tests/Support/OZOLiveTest.ps1`). Comments at the top of both Live files and README "Running the tests" updated. Verified unelevated on 7 and 5.1 (KNOWLEDGE.md). The asked HyperV run was not done: auto mode refused creating the throwaway VM.
- Results: unit 426 passed, 2 skipped (RQ3), exit 0 on pwsh 7.6.11 and 5.1.26100.10248; PSSA 0. Not committed (the consultant commits).

## 2026-12-24 (1.2.0: several public key files)

Agents: the consultant, Pshelly (build).
- `-PublicKeyPath` is `[String[]]`; keys from all files are merged by `[OzoPublicKey]::Merge` (D28). Help, HelpMessage, README (syntax, table, Example 5, key section), CHANGELOG 1.2.0 row, `.VERSION 1.2.0`.
- Tests: 4 new in `LinuxClasses.Tests.ps1` (`OzoPublicKey`), 14 new in `CustomizeISOs.Tests.ps1` ("Several public key files (1.2.0)"). Against 1.1.0's script all fail except the single-file guard, which passes on both, as intended. The script-file test's version pin moved to 1.2.0.
- Results (Pshelly, unelevated): pwsh 7.6.11 and 5.1.26100, 423 passed, 2 skipped (RQ3, by design), exit 0 each; PSSA 1.25.0, 0 findings.
- Not committed (the consultant commits). Not live-tested.

## 2026-12-23 (tests: no exact module version pins)

Agents: the consultant, Pshelly (fix), Contesta (audit and official run).
- `#Requires` tests pinned OZO 1.10.0 and OZOFiles 1.3.0 and went red when OZO 1.11.0 and OZOFiles 1.4.0 were released (28 failures across five callers). They now read the version from each dev manifest and the minimum from the script's `#Requires` (KNOWLEDGE.md note); the base-path check is kept. Test-only; the script is unchanged.
- Results (Contesta, unelevated, pwsh 7.6.11 and 5.1.26100): 405 passed, 2 skipped, exit 0 in both editions; PSSA 0 on the changed file. Skips: the by-design 5.1 refusal cases.
- Mutants: Pshelly on OZO-Lab-Create-VMs, all killed: #Requires minimum above dev; same-version copy ahead in PSModulePath; 1.99.0 copy ahead. Contesta: MC1 (Support-Doctor, bare `OZO` in #Requires) killed; MC2 (Installer-Customizer, dev OZO 1.12.0) survived as intended, a control; MC3 (Installer-Customizer, #Requires equal to dev) RQ1 passes, >= holds.
- Open, optional: the `#Requires` minimums are still hard-coded in a few tests by design (OZOFiles STATUS step 3).

## 2026-12-22 (ISO customizers plan approved)

Agents: the consultant, Linny (spike), with Pshelly, Snakey and PaulBlart's reviews.
- The human approved the ISO customizers plan; this repo's consequence is D27. No code changed here.

## 2026-12-19 (README credit: Claude only)

Agents: the consultant, Commela (README edit), Lawra (wording review).
- Acknowledgements in the root README now credits Claude (Anthropic) and Claude Code only,
  not individual agents (the human's decision; wording rules in Orchestrator
  `claude/agents/commela.md`). Contributors below stays the internal record.
- Documentation only; no tests run. Before a release, check the credit's versions
  ("Version N was" versus "and later") still match.

## 2026-12-19 (consultant: 1.1.0 published, verified and proven)

- Agents: the consultant, Pshelly, Commela, Contesta, Linny (PaulBlart's scope look was earlier the same day).
- Gallery: `ozo-publish-powershell.ps1 -Name ozo-lab-customize-isos.ps1 -VerifyOnly` (5.1) exit 0, Verified. nupkg: id and version right, deps OZO 1.10.0, OZOFiles 1.3.0, OZOLogger 1.2.1; signature Valid, timestamped; script bytes equal `git -c core.autocrlf=false archive v1.1.0` up to the signature block.
- Plan step 8: the human reinstalled both twins from 1.1.0 ISOs built after the VMs existed; no extra step. Linny: both ISOs carry `(A;;FR;;;S-1-5-83-0)`, all lab checks pass (`claude/labs/ozo-linux-lab.md`).
- Mutants this session: Contesta's D1-D13, C8a, C9a killed; C9b survived then killed after Pshelly's fix; D6m, D6n killed; D6p survived (open, minor).

## 2026-12-19 (consultant: released v1.1.0)

- Merged PR #4 (squash 259bbfd), release https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.1.0; tag checked against the merge commit; development rebuilt. Next: the human publishes to the Gallery, the consultant verifies.

## 2026-12-19 (Contesta: official audit of 1.1.0, uncommitted working tree; green and sound)

- Agents: Contesta. Code and tests not edited.
- Unit, unelevated, documented commands: **405 passed, 2 skipped (RQ3, qualifying OZO/OZOFiles in Program Files), exit 0, on 7.6.11 and 5.1.26100.10248** (Pester 6.2.0, Windows 11 10.0.26300). PSSA 1.25.0: 0 on both. HyperV Live (unelevated): 2/2 on 7 and 5.1; no VM or folder left. Elevated Live set not run. Changed files CRLF, no control characters.
- Mutants (scratch copy in %TEMP%, removed; script hash unchanged), **15 of 16 killed**: D1 ReadAndExecute, D2 Read+WriteAttributes, D3 inheritance flags (throws), D4 no S-1-5-83-0, D5 no capability SID, D6 protection off, D7 Deny, D8 SecureISO on the Downloads path after the move, D9 SecureISO on the lab path after the move, D10 capability SID typo, D11 ReadData, D12 extra S-1-5-11 read, D13 no read entries; C8a warning only with -AD; C9a warning after the results. **Survived: C9b** (Mount warning moved after the builds, before the results loop): the C9 test checks order against the first `results:` entry, which the script writes only after every ISO is built.
- Missing (minor, Pshelly): order check for C9b. Note: the D6/D7 test's SDDL-unchanged check can't fail (Set-Acl only records there); `Tests/Live` README section doesn't mention the HyperV test (Commela).
- **Follow-up, after Pshelly's C9 and D6/D7 fixes and Commela's README: final verdict green and sound.** Mutants (scratch copy, removed): **C9b now killed** (warning index 5, first robocopy 1); **D6m** (`SecureISO` on the existing Downloads ISO after the skip) killed by both the count and SDDL checks (`Should.ErrorAction Continue`); **D6n** (same via .NET, no mock sees it) killed by the SDDL check alone, so that check is now real. **D6p survived** (`Set-Acl -Path` instead of `-LiteralPath`: the mocks key on `$LiteralPath`); minor, the script uses `-LiteralPath` throughout. Re-run: 405 passed, 2 skipped (RQ3), exit 0 on 7.6.11 and 5.1.26100.10248; PSSA 0 on both; README's short HyperV command 2/2 on both, nothing left. Repo files byte-identical before the LOG edit.

## 2026-12-19 (consultant: 1.1.0 design, VM read access)

- Agents: the consultant, Pshelly (investigation; Live experiment), PaulBlart (scope look).
- Cause of "Access is denied" on a rebuilt ISO: `SecureISO`'s protected list (D11); Hyper-V adds a VM's entry only on attach. The Linux lab worked on 2026-12-19 only because both VMs were re-created after the ISOs were built.
- The human chose (d), D26: read for `S-1-5-83-0` and the capability SID, release 1.1.0, experiment first, PaulBlart first. Plan approved: `plans/ozo-lab-customize-isos-vm-read-access-plan-1.md`.
- PaulBlart: Informational. Experiment (unelevated, throwaway VM, cleaned up): `S-1-5-83-0` alone is enough (KNOWLEDGE.md). No code changed yet.

## 2026-12-18 (release v1.0.2, consolidation Phase 4)

- Agents: consultant (merge-release; the human approved the draft).
- Squash-merged `development` into `main` (PR #3, merge `1691a76`); release v1.0.2: https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.0.2. `development` rebuilt from `main`.
- Next: the human publishes with OZO-Publish-PowerShell 2.0.2; the consultant verifies.

Newest first. Use 3–6 lines per session.

## 2026-12-17 (Contesta: pre-publication re-run at `8abf332`; green)

- Agents: Contesta. Code and tests not edited.
- Official run, unelevated, the documented commands from the repo root: **403 passed on Windows PowerShell 5.1.26100.10248 and PowerShell 7.6.11** (Pester 6.2.0, Windows 11 10.0.26300), exit 0, none skipped. Covers `72b168d`, `8abf332`, made after the audit.
- Refusal: with only OZO 1.9.1 and OZOFiles 1.2.0 installed, all 8 `Requires.Tests.ps1` tests ran (none skipped) and passed, the child-process refusals included.

## 2026-12-16 (Pshelly: RQ3 probe hardened, from Contesta's Prerequisites audit)

- Agents: Pshelly. Tests only; script unchanged.
- `Get-QualifyingCopy` (`Requires.Tests.ps1`) skipped RQ3 on any non-blank probe line, so a probe error skipped instead of failing. The probe now prints a marker before each folder, only marked lines count, and a nonzero probe exit fails the test. RQ3 still skips, by design, when a qualifying OZO or OZOFiles is installed where the child looks (such as from the Gallery), since the refusal can't be shown then.

## 2026-12-16 (Pshelly: Contesta's C8 and C9 tests)

- Agents: Pshelly. Tests only; script unchanged.
- C8: the Mount ACL mock with `-Linux` alone, expecting one warning, both Linux results Success and exit 0 (in "Linux ISOs", which has `New-LinuxHost`). C9: the `-AD` Mount test asserts the warning comes before the first `results:` entry. Each fails on its mutant (warning moved into the `-AD` branch; after the results loop), mutated in place from a saved copy and restored.
- Dropped `LinuxClasses.Tests.ps1`'s code-text test of the read-back; the owner tests cover the behaviour. 403/403 on 7 and 5.1, exit 0; PSSA 0.

## 2026-12-16 (Contesta: official audit of 1.0.2, green and sound)

- Agents: Contesta. Scope: dd65a12, 918a4a3, 76d9c90, 3541647 (HEAD); focus on the linked-Downloads refusal, the staging folder via `New-OZODirectoryWithSecurity` and its owner check, the D25 Mount warning, `Requires.Tests.ps1` and the wrappers in `LinuxClasses.Tests.ps1`. Code and tests not edited.
- Official run, unelevated, with the sibling OZO 1.10.0 (4a3d60d) and OZOFiles 1.3.0 (8ed31d2) `development` repos: **403/403 on 7.6.11 and 5.1.26100.10248** (Pester 6.2.0), exit 0, none skipped; PSSA 1.25.0 0 findings on both.
- Mutants (scratch copy outside the repo, on 7; removed afterwards), **13 of 16 killed, one equivalent, two survived**: killed C1 refusal never fires, C2 Unchecked not recognised, C3 error ID not split, C4 `StagingCreated` before the read-back (PaulBlart's Low), C5 no `-RequireAdminOwner`, C6 no Mount warning, C7 operator counted as a Mount writer, C10 no `-WhatIf:$false -Confirm:$false` on `New-OZODirectoryWithSecurity` (the confirmation children caught it), C11 `FindReparsePoint` returns `$null`, C12 refused folder not named, C13 no `-ErrorAction Stop` on `Get-OZOUserDownloadsPath`, C14 Zone.Identifier never seen, C15 `#Requires` OZOFiles 1.2.0. Equivalent: C16 `Get-Acl -ErrorAction SilentlyContinue` in `GetWriterSids` (a null ACL still throws at `Get-OZOAclWriter`'s binding).
- **Missing (minor, Pshelly):** C8, Mount warning only when `-AD`, and C9, Mount warning written after the builds, both survived. The only test (`Tests/Unit/CustomizeISOs.Tests.ps1:1138`) runs `-AD` and checks content, not order. Add: the same Mount ACL with `-Linux` alone (expect the one warning, Linux results Success, exit 0); and in the `-AD` test, assert the warning's index in `$global:OZOTestLog` is below the first `results:` entry (D25: "before any ISO is built").
- Note (Pshelly): `Tests/Unit/LinuxClasses.Tests.ps1:132` pins the read-back's code text; the behaviour is already proven by the two owner tests (killed C5), so this one only breaks on a harmless reword. Optional to drop.

## 2026-12-16 (Pshelly: PaulBlart's 1.0.2 findings; D25)

- Agents: Pshelly. Still 1.0.2.
- Low fixed: `StagingCreated` is set only after the script's read-back passes, so a staging folder that fails it is left in place, never deleted; the message names the owner too (Commela). Test flipped; it fails on the old code, and a mutant with only the flag moved back fails on its folder assertion.
- Medium decided by the human (D25, warn and accept): `Main` warns once, before building, when accounts other than administrators and the operator can change `Mount`, naming the risk and the fix. New test checks the warning's parts. SECURITY.md, README, help and CHANGELOG updated.
- 403/403 on 7 and 5.1, exit 0; PSSA 0.

## 2026-12-16 (PaulBlart: security review of 1.0.2, dd65a12)

- Agents: PaulBlart (read only; no code changed).
- No critical or high findings. Linked-Downloads refusal matches Create-VMs 1.0.1 (IDs, TargetObject, exit 1, unit tests at lines 1440 and 1459). Staging via `New-OZODirectoryWithSecurity` closes OZOFiles review #5's staging race; leaving a folder that fails the module's check in place is correct.
- **Medium, open for the human:** review #5's second half. In a `C:\ozo-ad-lab` from earlier versions, `Mount` inherits `Authenticated Users:(M)` from `C:\`, so any local account can rename `Mount` and plant a junction while a build runs (minutes); later elevated robocopy, oscdimg and cleanup then work through that link, so this is a local elevation route, not only ISO tampering. Already true in 1.0.1. Options: refuse a `Mount` that isn't admin-only and point to `ozo-lab-implement-prerequisites -Customization`; or keep building with a warning that names this risk and record it as an accepted risk.
- Low: the script's own read-back after `StagingCreated = $true` (ps1:648-652) deletes on failure, unlike the module's check; move the flag after it or drop the redundant check. Informational: the owner rule in `Get-OZOAclWriter` can flag an admin's own account SID as a writer (fails closed: a warning or a kept ISO that isn't moved).
- Verified locally: Windows PowerShell 5.1 `Remove-Item -Recurse -Force` removed a junction inside a folder without deleting the junction target's contents.

## 2026-12-13 (merge-release 1.0.1)

- Agents: the consultant.
- Squash-merged PR #2 (62666c0); released v1.0.1 (immutable): https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.0.1. `development` rebuilt from `main`. Publisher `-WhatIf`: all checks passed. Next: the human publishes, then `-VerifyOnly`.

## 2026-12-13 (1.0.1: Gallery description limit; handoff)

- Agents: the consultant, Contesta.
- The Gallery refused 1.0.0: `400 (A package's Description property may not be more than 4000 characters long.)`; the help's `.DESCRIPTION` was 5573 characters. Moved its detailed paragraphs to `.NOTES` (now 1394), `.VERSION` 1.0.1, CHANGELOG row, D23.
- New unit test "has a help description short enough for the PowerShell Gallery" (`Ast.GetHelpContent()`); it fails on the v1.0.0 text (5573). Consultant: 382/382 on 7 and 5.1, exit 0. Contesta's official run: 382/382 on 7.6.11 and 5.1, exit 0, PSSA 0, **green and sound**; the new test counts what `Test-ScriptFileInfo` counts; code below the help byte-identical to v1.0.0. No mutants this run.

## 2026-12-13 (merge-release 1.0.0)

- Agents: the consultant.
- Squash-merged PR #1 (a258e6a); released v1.0.0 (immutable): https://github.com/onezeroone-dev/OZO-Lab-Customize-ISOs/releases/tag/v1.0.0. `development` rebuilt from `main`. Next: the human signs and publishes (OZO-Publish-PowerShell).

## 2026-12-13 (consultant: pre-release legal pass; handoff)

- Agents: the consultant, Lawra, Commela.
- Lawra: AlmaLinux, Debian and Linux trademark lines added; a Linux paragraph at the end of the README's "Hand over the custom ISOs" (D22). Commela split it into two paragraphs and made the GPL FAQ link descriptive; Lawra confirmed the meaning holds.
- Documentation only; README pure ASCII, CRLF; local links exist, the GPL FAQ anchor resolves. No test reads this README.

## 2026-12-12 (consultant: session summary and handoff)

- Agents: the consultant, Linny (two copies), Pshelly, Contesta, Commela.
- Step 0 built (Linny), reviewed with no findings (Pshelly), audited green and sound with 14 mutants killed (Contesta, entry below). Commela updated the plan file's repo name and the README's archived sibling repo.
- The human rebuilt the Linux ISOs twice (AlmaLinux alone, then both with OZO-Lab's final files); round 3 on a test VM and round 4 on the real lab VMs passed every check, both ISOs ejected (global FIRST-INSTALL.md).
- The address in the boot line stays duplicated with OZO-Lab's kickstart, guarded by the test (the human, 2026-12-12).

## 2026-12-12 (Linny: third Hyper-V install, AlmaLinux, STATUS step 1)

- Agents: the consultant, Linny. ISO rebuilt by the human at 18:11 with the agents' key and the `ip=` line.
- New test VM (block A), DC and twin off; no typing. Power-on 18:16:39 to SSH 18:25:25. The installer's kernel line had the `ip=` and `nameserver=` values; no repository errors in `packaging.log`.
- Every check in the global `FIRST-INSTALL.md` passes (2, the refusal, not rerun). D24: the installer named LUN 0 `sdb` and the guard chose it. D25: `root L never`, no password-change prompt. Three cold restarts, SSH in 14 s each.
- Cleaned up: test VM and disks removed, `known_hosts-test` deleted, twin running with its old host key and one checkpoint.

## 2026-12-12 (Contesta audits step 0: green and sound)

- Agents: the consultant, Contesta. Audited the uncommitted step-0 diff.
- Official run: 381/381 on 7.6.11 and 5.1.26100 (Pester 6.2.0), exit 0, none skipped (OZO-Lab beside, with another teammate's uncommitted edits, read only), PSSA 1.25.0: 0. **Green and sound.**
- Mutants, `LinuxClasses.Tests.ps1` on 7, in a temp copy with OZO-Lab's build folders copied beside it; all 14 killed. Menu: N2 gateway .254, N3 no `nameserver=`, N4 mask /16, N5 address .30, N6 `dhcp` for `none`, N7 name server 8.8.8.8 (5 failures each); N8 `ip=` only with a key (4), N9 only without (3), N10 after `quiet` (3). Kickstart copy: K1 gateway, K2 no `--nameserver`, K3 address, K4 the line twice, K5 commented out (1 each, the drift test only).
- Notes, nothing to close: the drift test skips without OZO-Lab (Pshelly checked), maps one name server only (a comma list in the kickstart would demand a `nameserver=` dracut doesn't take: Linny, if that ever changes); whether the installer really gets on the network is shown only by the human's test at the menu and the coming rebuild and install.

## 2026-12-12 (Linny: AlmaLinux installer network, STATUS step 0)

- Agents: the consultant, Linny.
- AlmaLinux `linuxefi` line: added `ip=172.16.1.3::172.16.1.1:255.255.255.0:::none nameserver=1.1.1.1` (same values as OZO-Lab's kickstart `network` line). Comments added for it and for the `config.h` initrd.
- Tests: two exact-menu cases updated, three new (the parameters with and without a key; the values match the kickstart's `network` line, skipped without OZO-Lab). 381/381 on 7 and 5.1, exit 0, PSSA 0. Not yet audited by Contesta.
- Mutant N1, the old `linuxefi` line, LinuxClasses only on 7: killed, 5 failures (the two exact-menu cases and the three new tests).
- Pshelly reviewed it: no must or should fix, nothing changed. Plain `-match` with `$Matches` is right (`Should -Match` doesn't set the test's `$Matches`, checked on 7). Skip checked in a copy with no OZO-Lab beside it: both OZO-Lab tests skip with the reason. Comment edits in the kickstart can't break it (`^network ` skips `#` lines). 381/381 on 7 and 5.1, PSSA 0.

## 2026-12-10 (Contesta audits D18; documentation; Linux ISOs built for real)

- Agents: the consultant, Contesta, Commela.
- Contesta: 378/378 on 7.6.10 and 5.1, PSSA 0, **green and sound**, nothing to close.
- Killed: C1 `OzoISO`'s `$ConfirmPreference` line removed; C2 `OzoLinuxISO`'s removed; C3 moved into `Main`; C4 added to `Main` too; C7 `ConfirmImpact` High; C8 "Medium"; C9 a declined ISO sets `ExitCode` 1; C10 a second prompt per Linux ISO; C11 the preference back to Low in `Finally`; S1 Downloads outside the TestDrive (by the guard); S2 the lab folder outside the TestDrive (but it wrote there first: the guard checks Downloads only).
- Survived, not worth a test: C5 and C12, `OzoISO`'s line moved after or inside `ValidateISO` (shows only with `-Confirm` and an ISO that already exists); C6 `$script:` scope (looks equivalent).
- Commela: D18's comments, help and README tightened. D20 recorded: the human accepted D16 F2 again.
- Both Linux ISOs built for real, elevated, with a key; their first install is under way.

## 2026-12-10 (Pshelly: -Confirm asks once per ISO)

- Agents: the consultant, Pshelly.
- D18 built: `$ConfirmPreference = "None"` in both ISO constructors. D19 recorded. D16 F2's question left open.
- 11 new tests, real prompts in a child process; 7 fail on the old code, on 7 and 5.1. Help, README and CHANGELOG corrected.
- 378/378 on 7 and 5.1, exit 0, PSSA 0. Not yet audited by Contesta.

## 2026-12-10 (handoff)

- Agents: the consultant, Pshelly, Contesta, Linny, Commela, PaulBlart.
- The human's answers built, audited and documented (entries below). PaulBlart also checked SECURITY.md. New questions are in the global STATUS.md.

## 2026-12-10 (Contesta: Pshelly's small fixes green and sound)

- Agents: the consultant, Contesta. Audited only what changed since 365.
- Official run: 367/367 on 7.6.10 and 5.1 (Pester 6.2.0), exit 0, none skipped, PSSA 0. The real Downloads was the same before and after.
- 18 mutants, the whole suite each, on 7 and on 5.1, temp copies: all killed on both, each by the test meant for it.
- `TestSidFormat`: T6 (survived before) an apostrophe allowed anywhere, T6b at the end, T6c any one character at the end.
- `CopyISO`: C1 no error (the old code), C2 "with error" and nothing after it, C3 the folder not named in "is empty", C4 an empty volume not noticed, C5 failure returned as success. `MoveWIM`: M1 no error (the old code), M2 as C2, M3 the paths swapped, M4 as C5, M5 the error silenced.
- Test guard (mutated in the tests): V1 the old condition, V2 no "\" after the TestDrive, V3 never throws, V4 `-And` for `-Or`, V5 the folder not named.

## 2026-12-10 (Pshelly: Commela's four small findings)

- Agents: the consultant, Pshelly.
- `CopyISO` and `MoveWIM` messages now end " with error ..."; `OzoISO`'s unused `Proceed`, `Validates` and `sourceIndex` removed; `ExportImage`'s append check kept, with a comment saying when it can fire (a No under `-Confirm`).
- The test guard always throws without `OZOTestRoot`, UNC paths too. One new test, three extended; all four fail on the old code.
- 367/367 on 7 and 5.1, exit 0, PSSA 0.

## 2026-12-10 (Commela: full documentation pass)

- Agents: the consultant, Commela.
- README: "What the script does" reordered (Windows, then Linux) and its long safeguards section split up; two passages that assumed only Windows ISOs fixed (prerequisites, older lab folders); says an ISO already in *Downloads* is skipped by name, unchecked. Removed a false claim: that an `install.wim` left in a build folder stops the build (the ISO's overwrites it in staging).
- Script: about 85 comments added or reworded, help extended; code tokens identical before and after (parser comparison), except the help and comments. SECURITY.md: Windows Firewall and Remote Desktop are named as the AD VMs' only.
- KNOWLEDGE, agents README, PLAN and SOURCES cleared of entries about 1.0.x. 366/366 on 7 and 5.1, exit 0.

## 2026-12-10 (Contesta: desktop-account tests green and sound)

- Agents: the consultant, Contesta.
- Official run: 365/365 on 7.6.10 and 5.1 (Pester 6.2.0), exit 0, none skipped, PSSA 0. The guards hold: the real Downloads (names, sizes, times, ACLs, streams) was the same before and after, and the mutants also ran with a throwaway `%USERPROFILE%`.
- 57 mutants on 7, the whole suite each, temp copies: 50 killed, 7 survived. All 18 earlier ones now die, on 5.1 too: H16 H17 H17b H18 H18b H18c H20 H20b H20c H21-H24 H26-H29 H32.
- Wrong queries, which the strict fakes' throws hide: all die. Q1 profile filter unquoted, Q2 wrong profile class, Q3 wrong process class, Q4 session 0, Q4b OR for AND, Q5 the running account's profile, plus H26-H28. Q6 no `-WhatIf:$false`, Q7 no `-Confirm:$false`.
- Other kills: Q8 wrong explorer.exe folder, Q9 Desktop for Downloads, Q11 only ReturnValue 5 refused, Q12 SID unchecked, Q14 operator not set when unknown, Q16 warning logged as information, Q17 only the first owner kept, Q19 folder found but not used.
- `TestSidFormat`, killed: T1 `$` for `\z`, T2 no `\A`, T3 no end, T4 `\Z`, T5 `(?m)^...$`, T7 `[^']+`, T8 always true, T9 always false, T12 only `S-1-5-21-`, T13 `[\w\s-]`, T14 `.+`, T15 `(?m)...$`. On 5.1 T1-T5, T15, Q6 and Q7 die too.
- Guards: G1 and G5 (a Downloads outside the TestDrive), G2 (main run even when dot-sourced) stop at `OZO TEST GUARD`; G4 (the guard turned off in the tests) is killed by its own test.
- Survived: T6 an apostrophe allowed in a SID, T10 no `S-1-` prefix, T11 `S-1-` alone (T6 is worth one more case, an owner `S-1-5-18'`; the other two are harmless). Equivalent: Q10 no `Count -eq 0`, Q13 `GetDownloadsDirectory`'s second SID check gone, Q15 no empty-path check, Q18 no null-owner check.

## 2026-12-10 (desktop-account tests, and the real Downloads guarded)

- Agents: the consultant, Pshelly.
- 17 new tests. `TestSidFormat` now uses `\A...\z`, so a SID with a newline after it is refused; `TestISOName`'s comment corrected. Not audited yet.
- 26 mutants, on 7, temp copies, only the Describes concerned: all killed. H16 H17 H17b H18 H18b H18c H20 H20b H20c H21 H22 H23 H24 H26 H27 H28 H29 H32 H33. New: S1-S3, `TestSidFormat` without `\z` (`$` instead), without `\A`, without an end; G1 the real profile folder for `%USERPROFILE%`; G2 main run even when dot-sourced; G3 H29 with the child's fake CIM commands gone; G4 (in the tests) the guard turned off. G1-G3 stopped at `OZO TEST GUARD`.
- H29 survived once the child's real lookup was gone (that leak was all that killed it); a new test kills it. H18d and H31 (equivalent) and H19 (invalid) left alone.

## 2026-12-10 (Contesta: D17 and -WhatIf sound, desktop-account gaps)

- Agents: the consultant, Contesta.
- Official run: 348/348 on 7.6.10 and 5.1 (Pester 6.2.0), exit 0, none skipped, PSSA 0. The 12 new tests and the changed ones are sound.
- 58 mutants, on 7: 39 killed, 19 survived. All 31 of D17's, `-WhatIf`'s and the hidden junctions' die (E01-E18, G01-G06); on 5.1 E06 (`Test-Path -PathType Container` for the attributes) survives, so no test shows the dangling-link reason given in `TestISOName`'s comment.
- **Survived, all in the desktop-account lookup (older code):** H16 explorer.exe path compared case-sensitively (the real one is `Explorer.EXE`), H17 a foreign explorer.exe makes the account unknown, H17b it ends the search, H18 an unreadable owner skipped, H18b the owners found before it kept, H18c ReturnValue ignored, H20 Downloads needn't exist, H20b it may be a file, H20c `-Path` for `-LiteralPath`, H21 desktop account's name not translated, H22 two-account advice dropped, H23 lookup failure not caught, H24 owners found before a failure kept, H26 no SessionId in the process filter, H27 `GetOwner` for `GetOwnerSid`, H28 no name in the process filter, H32 profile query failure not caught; equivalent: H18d, H31.
- Killed: H18e SID not checked before use, H25 null path trusted, H29 running account treated as another, H30 an account counted twice, H33 wrong profile filter, H34 one account named, H35 SID pattern unanchored, H36 any explorer.exe trusted. Invalid: H19.
- H29 died only because the `-File` tests' child process does the **real** desktop lookup: it reached the real Downloads and called `Unblock-File` on the two Windows ISOs there (no mark on either afterwards; sizes and times unchanged).

## 2026-12-10 (folders with an ISO's name, -WhatIf, small tests)

- Agents: the consultant, Pshelly.
- The human answered the last open questions (D16, D17). Built D17 and the `-WhatIf` desktop-account fix; 12 new tests, 348/348 on 7 and 5.1, PSSA 0. The tests now use well-known SIDs and `$PesterBoundParameters`.
- Against the old script, 10 of the 12 fail, on both; the two hidden-junction tests fail without `-Force` in `FindReparsePoint` (that script was never wrong). 9 mutants, on 7, all killed.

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
