# OZO-Lab-Customize-ISOs 1.1.0: VMs can read a rebuilt ISO

Status: **Done** 2026-12-19. Released in v1.1.0 and proven by the Linux twins' reinstall; leftovers in STATUS.md.

Final name: `ozo-lab-customize-isos-vm-read-access-plan-1.md`, in `OZO-Lab-Customize-ISOs/agents-documentation/plans/` after approval.

## Context

A Hyper-V VM can't start from an ISO rebuilt after the VM was created: "Access is denied" (0x80070005). Hyper-V gives a VM read access to an ISO only when the ISO is attached, and `SecureISO` (`ozo-lab-customize-isos.ps1:772-790`) deliberately gives each ISO a protected permission list: operator, Administrators and SYSTEM, full control, nothing inherited (D11). The human's requirement (2026-12-19): the lab must tolerate a rebuilt ISO with no warning, prompt or extra step, and no existing ISO may be replaced.

Pshelly's investigation (2026-12-19, read-only) found the cause, and the human chose option (d): `SecureISO` adds two read-only entries, so any Hyper-V VM on the host can read the ISO whenever an administrator attaches it. D11 still holds, and Create-VMs and Downloads don't change. Decided by the human the same day: **version 1.1.0**, **the Live experiment comes first**, and **PaulBlart takes a short look at the scope**.

## Steps

1. **PaulBlart: scope look** (read-only, short). The two read entries in `SecureISO`, compared with the per-VM fallback. A critical or high finding stops the plan until the human decides.
2. **Live experiment, before any code** (Pshelly; the human opens an elevated PowerShell on the host). It uses a throwaway VM `OZO ISO ACL Test <8 hex>` with a tiny ISO in a new temp folder, never a lab VM.
   1. Attach the ISO at path P, delete P, then write a new ISO at P with today's `SecureISO` permissions. `Start-VM` must fail with 0x80070005: the negative control.
   2. Rebuild P with only `S-1-5-83-0` (`NT VIRTUAL MACHINE\Virtual Machines`), Read, and try `Start-VM`.
   3. Rebuild P with `S-1-5-83-0` plus the Hyper-V capability SID `S-1-15-3-1024-2268835264-3721307629-241982045-173645152-1490879176-104643441-2915960892-1612460704`, both Read, and try `Start-VM`. It must start.
   4. Remove only that VM and that folder.
   - **If step 3 fails:** stop and return to the human with the per-VM fallback (b). Customize-ISOs would grant read to each existing VM whose DVD drive points at the ISO, plus the capability entry.
   - If step 2 passes on its own, the capability entry may not be needed. Keep it anyway: it mirrors what Hyper-V itself writes. Record both results.
3. **Code** (Pshelly, `development`):
   - `SecureISO` adds the entries the experiment proved, Allow and Read only, with no inheritance flags. Protection stays on, and the operator, Administrators and SYSTEM keep full control.
   - `.VERSION` goes to 1.1.0. Parameters, output and exit codes don't change.
   - The logic stays local to the script (`knowledge/reusable-code.md`: domain logic). Move it to OZOFiles only if a second script needs it.
4. **Unit tests** (`Tests/Unit/CustomizeISOs.Tests.ps1`; Hyper-V is never called, and the `Get-VM` and `Get-VMDvdDrive` mocks assert 0 calls):
   - Update the exact-entry assertion at about `:1095`. Also check the new entries carry no write bits, and that `Get-OZOAclWriter` still returns only the operator.
   - Regressions: a kept ISO with the new permissions passes `TestKeptISO`; a kept ISO marked `Prepared` doesn't call `Set-Acl` (D15); an existing ISO in Downloads is skipped with no `Set-Acl` (D6, D7); the hard-link victim test (D11) still passes.
   - Bug-fix proof: the new test fails against 1.0.2's `SecureISO`.
   - A Live test (`Tests/Live`) repeats the experiment as a tagged test. It's skipped with a reason when unelevated or without Hyper-V.
5. **Run** `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and its `powershell.exe` 5.1 equivalent, plus PSScriptAnalyzer. Scan the changed files for control characters and check their line endings.
6. **Commela:**
   - Update README.md (about `:155`), the help at `:72` and the `SecureISO` comment.
   - Add the CHANGELOG entry and decision D26 (or the next free number), which amends D11. It records the human's reasoning: a lab run by engineers on their own machines, so friction loses here.
7. **Contesta: official audit** of the suite. Then a `merge-release` for v1.1.0 (the human approves the drafts), the human publishes to the Gallery, and the consultant verifies with `-VerifyOnly` and the nupkg check.
8. **Real-world proof:** with a Linux lab VM existing, the human rebuilds its ISO with 1.1.0, and the VM starts and installs with no extra step. Then re-verify `claude/labs/ozo-linux-lab.md`. The twins' VM IDs changed on 2026-12-19 (AlmaLinux `c203d5d7…`, Debian `d7ee1671…`).
9. **Records:** Customize-ISOs STATUS, KNOWLEDGE and LOG; `claude/global-projects/ozo-lab/STATUS.md` step 6 and `REBUILD-2026-12-19.md` item 6 (the Create-VMs folder design is dropped); the standards tracker.

## Out of scope (noted)

- *Stock* ISOs replaced after a VM exists inherit Downloads' permissions and could hit the same problem. Create-VMs might get a README line about it later; that's the human's call.
- Customize-ISOs 1.0.2 ISOs that already exist don't gain the entries. They already carry their VMs' entries, and only a rebuild hits the problem.

## Verification

- Steps 2 and 8 prove the behaviour on Hyper-V. Steps 4 and 5 hold it in the suite, on 7 and 5.1. Contesta's audit is the reported run.
