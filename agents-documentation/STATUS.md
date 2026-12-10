# Status: resume here

Last handoff: 2026-12-10

**This repo replaces OZO-AD-Lab-Customize-ISOs (D12).** The script is now
`ozo-lab-customize-isos.ps1` **1.0.0**. It builds the two Windows ISOs and,
new, the AlmaLinux and Debian ones from OZO-Lab's `Builds/AlmaLinux` and
`Builds/Debian`, with an optional SSH public key for root. Pshelly built the
[linux-isos plan](plans/ozo-lab-customize-isos-linux-isos-plan-1.md)'s steps
1-3a, and Linny the guards and key blocks in OZO-Lab. The Windows ISOs are now
`OZO-AD-Lab-Windows-Client.iso` and `OZO-AD-Lab-Windows-Server.iso`. Part of
the OZO Lab rework: `~/Git/Orchestrator/claude/global-projects/ozo-lab/`.

**Tests:** 269/269 on 7 and 5.1, PSSA 0 (2026-12-09, Pshelly; 14 mutants, 13
killed, and the survivor is defence in depth). **Contesta hasn't audited them.**
Commands in [KNOWLEDGE.md](KNOWLEDGE.md).

## Blocker

None.

## Next steps

Small jobs, one at a time, each to a fresh copy (the global `CLAUDE.md`).

1. **Pshelly:**
   - Keep a finished ISO that can't be saved to *Downloads* (the human,
     2026-12-10): it stays in `<lab>\ISO\`, the message says where it is and
     why, exit 1, and the next run retries the unblock, permissions and move
     instead of rebuilding or skipping. Today it's deleted. With a key, an
     existing Linux ISO still fails the run.
   - `-AD` with a key says in the log that the key was ignored (the human).
   - `[Main]::new()` at script level has no `Try`, so an exception out of
     `Main` can exit 0 under `-File` (`powershell-pitfalls.md`).
   - A relative `-LabPath` resolves against the process folder, not
     PowerShell's location.
   - If the human confirms the pins: OZOLogger 1.2.1 (global `PINS.md`).
2. **PaulBlart:** `OzoPublicKey`, `[Main]::ResolveKeyPath` and `ReadKeyFile`,
   `OzoLinuxISO.CreateISO`, `OzoISOPatch`; a local symlink to a UNC key file
   is followed; and `extendedKeyUsage` on the relay's CA.
3. **Contesta** audits the new tests.
4. **First install on Hyper-V. Ask the human before any ISO is booted.** Then
   Linny's checks: both ISOs eject, boot order, Secure Boot, the refusal
   message on console 9 in VMConnect, 80-column menu.
5. **Linny** updates the Debian hands-off plan for the opt-in relay, and
   builds both hands-off plans.
6. **Commela's full pass,** including comments in the five classes, older
   README passages that assume only Windows ISOs, and stale KNOWLEDGE entries.
   No console fingerprint-check advice.
7. **Lawra, before release:** handing customized Linux ISOs to others; the
   README's Trademarks section names neither AlmaLinux, Debian nor Linux.

Smaller, older:

- **The human:** `icacls "$HOME\Downloads\OZO-AD-Lab-Windows-Server.iso"`
  shows the operator, Administrators and SYSTEM, none `(I)`.
- **Pshelly, low:** a fixed well-known SID, `$PesterBoundParameters`, and a
  test that a hidden child reparse point is refused
  (`Tests\Unit\CustomizeISOs.Tests.ps1`).
- **Elevated Live set** (`Invoke-Pester -Path .\Tests\Live -Output Detailed`).
- **At release:** CHANGELOG dates, *Downloads* italic, `merge-release`.

## Done but unverified

- Both real ISOs were patched without a key, byte-identical on 5.1 and 7, and
  not booted. A real ISO patched with a key: never tried (tiny test ISOs only).
- A real elevated run of the script; the Live set.
- A key of the right shape with wrong bytes passes the customizer; the
  installers' `ssh-keygen` may refuse it.

## Open questions

- None.
