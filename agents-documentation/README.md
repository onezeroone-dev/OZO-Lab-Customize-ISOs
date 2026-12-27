# Agent documentation: OZO Lab Customize ISOs

**Seeded on 2026-12-09 from OZO-AD-Lab-Customize-ISOs (D12),** and renamed the
same day.

A single interactive PowerShell script, `ozo-lab-customize-isos.ps1`, to be published to the PowerShell Gallery. It builds two Linux installer ISOs (`OZO-Linux-Lab-AlmaLinux.iso`, `OZO-Linux-Lab-Debian.iso`) by patching the distributions' own, and two Windows ones (`OZO-AD-Lab-Windows-Client.iso`, `OZO-AD-Lab-Windows-Server.iso`). For each Windows ISO it copies the build folder (`Builds\Windows Client` or `Builds\Windows Server`, with the answer file and build scripts) and the evaluation ISO's contents into a staging folder, keeps a single edition of `install.wim`, and builds the ISO with the ADK's `oscdimg.exe`. It automates Part II ("Customize the Installer ISOs") of the OZO Lab series.

These files carry project state between sessions. They're written for an
agent, but they're readable by the operator. They're maintained by the
`handoff` skill.

## Reading order for a new session

1. [STATUS.md](STATUS.md): where things stand and what to do next. Start here.
2. [PLAN.md](PLAN.md): goals and milestones, done and pending.
3. [KNOWLEDGE.md](KNOWLEDGE.md): facts, commands, pitfalls and expertise.
4. [DECISIONS.md](DECISIONS.md): why things are the way they are.
5. [THREAT-MODEL.md](THREAT-MODEL.md): what is in and out of scope for security, and the accepted risks. Read it before a security review or a change to `SECURITY.md`.
6. [SOURCES.md](SOURCES.md): research references.
7. [LOG.md](LOG.md): session history, if you need more context.
8. [HISTORY.md](HISTORY.md): finished text moved out of STATUS.md, word for word.

Approved plans are kept in [plans/](plans/), named
`<project>-<subject>-plan-<variant>.md`.

## Other project docs

- [../README.md](../README.md): user-facing description, parameters and examples.
- [../CHANGELOG.md](../CHANGELOG.md): release history (version 1.0.0, not yet released).
- [../ozo-lab-customize-isos.ps1](../ozo-lab-customize-isos.ps1): the script, with comment-based help and `PSScriptInfo`.
- Sibling repos (all in `~/Git/Orchestrator/`): OZO-Lab (the `Builds/` content that goes into the ISOs), OZO-Lab-Implement-Prerequisites (the previous step, and the installation operator's first), OZO-Lab-Create-VMs (which uses the ISOs). OZO-AD-Lab-Install-VMs, once listed here, was archived on 2026-12-12: an abandoned concept, private and never published.
- Lab notes shared across projects: `ozo-ad-lab.md` and `ozo-linux-lab.md` in `~/Git/Orchestrator/claude/labs/`.

## Contributors

Agents who have worked on this project, with their role. Each handoff adds
anyone new. Commela builds the credits in the repo's root README from this
list, so keep it accurate and don't remove past contributors.

- Claude (consultant): onboarding setup and coordination; releases and Gallery verification (1.2.0, 2026-12-25)
- Pshelly: PowerShell expert; onboarding plan; code review; C:\ozo-lab default, safety fixes and Pester suite; rerun skip (D6) (2026-12-05); Mount folder mounts, D8 (2026-12-07); the Linux ISOs and SSH keys, kept ISOs (D15), the D16 and D17 fixes and their tests (2026-12-09 and 2026-12-10); 1.0.2, the switch to the OZO and OZOFiles module functions, D24 (2026-12-16); the rebuilt-ISO investigation and Live experiment, D26 (2026-12-19); multi-file `-PublicKeyPath`, D28 (2026-12-24); GPL-3.0-only switch and licence tests, D6p, live-test opt-in D29, characterization tests for ISO plan step 5a (2026-12-25)
- PaulBlart: security review; SECURITY.md review (2026-12-05); operator access design, D9 (2026-12-07); security review of 1.0.2's switch to the module functions (2026-12-16); scope look at the VM read access, D26 (2026-12-19); 1.2.0 pre-release review of multi-file keys and the live-test opt-in (2026-12-25)
- PaulBlart, Claude (consultant) (2026-12-26): the member threat model, [THREAT-MODEL.md](THREAT-MODEL.md), drafted with the code open, checked against the code and agreed with the human
- Commela (2026-12-26): `SECURITY.md` matched to the threat model; decision record corrections
- Dinny: operator-experience review, no-prompt boot proposal (2026-12-05)
- Commela: documentation and comment review; README, CHANGELOG 1.1.0, help and comments (2026-12-05); full documentation pass over the Linux additions (2026-12-10); house style of the Linux hand-over paragraph (2026-12-13); wording pass over 1.0.2 and repair of the D24 entry (2026-12-16); 1.2.0 pre-release wording review (2026-12-25)
- Lawra: licensing review; `.NOTES` licence text, terms wording and SECURITY.md (2026-12-05); pre-release pass: Linux trademarks and the Linux ISO hand-over, D22 (2026-12-13)
- Contesta: confirmed there were no tests; audited the new suite with mutation proofs, green and sound (2026-12-05); audits of the Linux classes, D17, D18, `-WhatIf` and the desktop-account lookup (2026-12-10); 1.2.0 and characterization-file audits, K1-K24 (2026-12-25)
- PaulBlart (2026-12-10): security review of the Linux ISOs, keys and kept ISOs (D16)
- Linny (2026-12-09): Linux ISO research and the three plans; Pshelly and PaulBlart reviewed them; the Debian hands-off plan updated (2026-12-10)
