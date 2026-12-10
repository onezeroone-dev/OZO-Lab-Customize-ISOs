# Agent documentation: OZO Lab Customize ISOs

**Seeded on 2026-12-09 from OZO-AD-Lab-Customize-ISOs (D12),** and renamed the
same day.

A single interactive PowerShell script, `ozo-lab-customize-isos.ps1`, to be published to the PowerShell Gallery. It builds two Linux installer ISOs (`OZO-Linux-Lab-AlmaLinux.iso`, `OZO-Linux-Lab-Debian.iso`) by patching the distributions' own, and two Windows ones. It turns the Microsoft Windows 11 Enterprise and Windows Server 2025 evaluation ISOs into two customised, unattended-install ISOs (`OZO-AD-Lab-Windows-Client.iso`, `OZO-AD-Lab-Windows-Server.iso`) by copying each ISO's contents into the OZO-AD-Lab `Builds\Windows Client` or `Builds\Windows Server` folder (which holds the answer file and build scripts), exporting a single edition from `install.wim`, and rebuilding the ISO with the ADK's `oscdimg.exe`. It automates Part II ("Customize the Installer ISOs") of the One Zero One AD Lab write-up.

These files carry project state between sessions. They're written for an
agent, but they're readable by the operator. They're maintained by the
`handoff` skill.

## Reading order for a new session

1. [STATUS.md](STATUS.md): where things stand and what to do next. Start here.
2. [PLAN.md](PLAN.md): goals and milestones, done and pending.
3. [KNOWLEDGE.md](KNOWLEDGE.md): facts, commands, pitfalls and expertise.
4. [DECISIONS.md](DECISIONS.md): why things are the way they are.
5. [SOURCES.md](SOURCES.md): research references.
6. [LOG.md](LOG.md): session history, if you need more context.

Approved plans are kept in [plans/](plans/), named
`<project>-<subject>-plan-<variant>.md`.

## Other project docs

- [../README.md](../README.md): user-facing description, parameters and examples.
- [../CHANGELOG.md](../CHANGELOG.md): release history (version 1.0.0, not yet released).
- [../ozo-lab-customize-isos.ps1](../ozo-lab-customize-isos.ps1): the script, with comment-based help and `PSScriptInfo`.
- Sibling repos (all in `~/Git/Orchestrator/`): OZO-AD-Lab (the `Builds/` content baked into the ISOs), OZO-AD-Lab-Implement-Customization-Prerequisites (the previous step), OZO-AD-Lab-Implement-Installation-Prerequisites, OZO-AD-Lab-Create-VMs, OZO-AD-Lab-Install-VMs.
- Lab notes shared across projects: `~/Git/Orchestrator/claude/labs/ozo-ad-lab.md`.

## Contributors

Agents who have worked on this project, with their role. Each handoff adds
anyone new. Commela builds the credits in the repo's root README from this
list, so keep it accurate and don't remove past contributors.

- Claude (consultant): onboarding setup and coordination
- Pshelly: PowerShell expert; onboarding plan; code review; C:\ozo-lab default, safety fixes and Pester suite; rerun skip (D6) (2026-12-05); Mount folder mounts, D8 (2026-12-07)
- PaulBlart: security review; SECURITY.md review (2026-12-05); operator access design, D9 (2026-12-07)
- Dinny: operator-experience review, no-prompt boot proposal (2026-12-05)
- Commela: documentation and comment review; README, CHANGELOG 1.1.0, help and comments (2026-12-05)
- Lawra: licensing review; `.NOTES` licence text, terms wording and SECURITY.md (2026-12-05)
- Contesta: confirmed there were no tests; audited the new suite with mutation proofs, green and sound (2026-12-05)
- PaulBlart (2026-12-10): security review of the Linux ISOs, keys and kept ISOs (D16)
- Linny (2026-12-09): Linux ISO research and the three plans; Pshelly and PaulBlart reviewed them
