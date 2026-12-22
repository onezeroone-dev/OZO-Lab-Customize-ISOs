# OZO AD Lab Customize ISOs: onboarding plan (variant 1)

Status: **Superseded** 2026-12-05. Never approved; the OZO Lab rework took over its work (PLAN.md M5 to M7).

> **Superseded (2026-12-05).** This draft was never approved. The OZO Lab rework took over its work: sections (a) and (b) through the phase 1 reviews (PLAN.md M5), the fixes and (d)'s unit suite through M6 (1.1.0), and (c) through M7. The opt-in `Tests/Live` set in (d) wasn't built; the real run on rebuild day covers it. The text below is kept as written, for history: it describes 1.0.1 and the old repo names and is out of date.

Author: Pshelly, 2026-12-04.

## Context

`ozo-ad-lab-customize-isos.ps1` (v1.0.1, GPL-2.0, published to the PowerShell Gallery) is step 2 of the OZO AD Lab family:

1. OZO-AD-Lab-Implement-Customization-Prerequisites (ADK, `C:\ozo-ad-lab`, Microsoft ISOs)
2. **this repo** (builds `OZO-AD-Lab-Client.iso` and `OZO-AD-Lab-Server.iso`)
3. OZO-AD-Lab-Implement-Installation-Prerequisites
4. OZO-AD-Lab-Create-VMs (boots VMs from these ISOs)
5. OZO-AD-Lab-Install-VMs (empty placeholder so far)

It's published: keep the parameter, defaults, output file names and skip-if-exists behaviour. New behaviour (exit codes, output objects) goes behind opt-in switches.

## (a) Read and understand

Order:

1. `../README.md`, `../CHANGELOG.md`.
2. The script (first read done 2026-12-04).
3. Write-up page: https://onezeroone.dev/active-directory-lab-part-ii-customize-the-installer-isos/
4. OZO-AD-Lab: `Builds/Client` and `Builds/Server` (answer files and first-boot scripts that end up on the ISO), `WIM/` catalogs, `.gitignore` (shows what the build writes).
5. `oscdimg` command-line reference (Microsoft Learn) for `-u2 -udfver102 -t -l -b` and its exit codes; `Export-WindowsImage` reference.

Questions to answer:

- Why index 1 (client) and 2 (server)? Which editions are they on the current evaluation media, and what happens if Microsoft reorders them?
- Is the ISO meant to be BIOS-and-UEFI bootable or UEFI only (`-b` with `efisys.bin` only)? The VMs are Generation 2, so UEFI only is probably intended.
- What should happen on re-run after a partial failure?
- Does `-WhatIf` need to work (see KNOWLEDGE.md)?

## (b) Initial code review (Pshelly)

Scope: the script, its help and `PSScriptInfo`. Checks:

- `Invoke-ScriptAnalyzer -Path . -Recurse` (baseline 2026-12-04: 8 Information, nothing at Warning or Error).
- `ShouldProcess` actually wired up wherever the script changes disk state.
- External process handling: quoting of paths, exit code, captured output for the log.
- Cleanup on every failure path (mounted ISO, copied build contents, moved WIM), ideally with `Try/Finally` for the dismount.
- `Export-WindowsImage` append behaviour when the destination exists.
- Type use in the classes (`[Int16]` initialised to `$null`, untyped constructor parameters).
- Output: return per-ISO result objects (opt-in) so callers and tests can assert results.

Early findings to confirm (details in `../KNOWLEDGE.md`):

- **Must fix:** `SupportsShouldProcess` declared but never used (line 31).
- **Must fix:** `oscdimg` exit code ignored (line 260).
- **Should fix:** unquoted paths in the `oscdimg` argument string; ISO left mounted if `Get-Volume` fails; partial-failure leftovers; no exit code.
- **Consider:** remove unused `CustomISOMountDir` and `$sourceIndex`; `Set-StrictMode`.

Output: one report grouped **must fix / should fix / consider**, each with `path:line`, why, and the fix as code. No code changes until the human approves.

## (c) Comments and documentation pass (Commela)

- House comment style; empty comments ("Try to", "Success;"), "for user with" typo in `.DESCRIPTION`, `.SYNOPSIS` "See description.", no `.EXAMPLE` in help although the README has two.
- README: links to OZO-AD-Lab release v0.0.3 although 1.0.0 is current (the previous step downloads `releases/latest`, so the link should probably point there); "One zero One" capitalisation; disk-space and run-time notes.
- `PSScriptInfo`: empty `.TAGS`; author email differs from the sibling scripts (raise with the human, not a doc decision).
- README credits section (the consultant and Pshelly, from `agents-documentation/README.md`).

## (d) Tests

**CRITICAL: there is no automated test suite.** Per the global testing standard this is a critical missing element.

Proposed Pester 5/6 suite in `tests/`:

- `tests/Unit/` runs on any workstation, unelevated, with no ISOs:
  - Mock `Test-Path`, `Mount-DiskImage`, `Get-DiskImage`, `Get-Volume`, `Dismount-DiskImage`, `Copy-Item`, `Move-Item`, `Export-WindowsImage`, `Start-Process` (returning an object with `ExitCode`), `Unblock-File`, and `New-OZOLogger`.
  - Cases: both ISOs already built (skip); source ISO missing; `oscdimg` missing; mount fails; copy fails (must dismount); export fails; `oscdimg` returns non-zero (must not report Success); paths containing spaces reach `oscdimg` quoted; `-WhatIf` makes no changes.
  - Assert the `oscdimg` argument list exactly, since it's the riskiest string in the script.
- `tests/Live/` (opt-in, tagged `Live`): build a tiny ISO from a fixture folder with the real `oscdimg.exe` if the ADK is installed, and check it mounts. A full build with the real evaluation media is a manual step when the human rebuilds the lab.
- Command to document once it exists: `Invoke-Pester -Path .\tests\Unit -Output Detailed`.

## Teammates

- **Linny:** edition indexes on the current Windows evaluation media, UEFI-only boot for Generation 2 VMs, and how "press any key to boot from CD" is handled (the `-b efisys.bin` choice versus `efisys_noprompt.bin` matters for unattended VM boots).
- **Lawra:** the author email in `PSScriptInfo` and the README's employer acknowledgement; a quick check that attribution is what the human intends.
- **Contesta:** once M4's suite is meant to be complete.
