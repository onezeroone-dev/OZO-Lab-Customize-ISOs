# OZO-Lab-Customize-ISOs: history

Finished work moved out of STATUS.md so that resuming reads less. Newest snapshot first; each is verbatim.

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
