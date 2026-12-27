# Threat model

This file says what this repository protects, against whom, and which risks
are accepted. Security findings are rated against it.

Agreed with the human: 2026-12-26. Last security review: 2026-12-25 (round 1).

**Inherits from:** OZO Lab, the threat model shared by the lab's repositories. It's kept privately; what a reader needs from it is in [SECURITY.md](../SECURITY.md).

**Tier:** Published: other people install `ozo-lab-customize-isos` from the PowerShell Gallery and run it as administrator.

This file holds only what this repo adds to the shared model. "The
operator" here is the customization operator; the "earlier layout" is a
lab folder from earlier versions, `C:\ozo-ad-lab`, which the script still
builds from (D2, 2026-12-05).

## Worth protecting

- **The finished ISOs, from the build until they are handed over.** What
  is in them runs as SYSTEM or root in every VM installed from them,
  perhaps on another person's computer.
- **The network credentials of the elevated account.** An elevated read of
  a path on another computer would send them there, which is why the
  script refuses a network path for `-LabPath` and `-PublicKeyPath`.

## In scope

- **Another account on a computer that uses the earlier layout.** That
  folder inherits its permissions from the drive, so any account that can
  sign in can change it: a path such an account controls by default.
  Rows 1 and 2 below are accepted against this attacker.
- **Whoever wrote a file the operator gives the script,** such as a
  colleague's public key file. An elevated script reads it and part of it
  goes into the ISOs. In scope: harm to the computer from reading it, and
  anything but a key reaching the ISO.

- **The modules the script loads into the elevated run** (OZO, OZOFiles,
  OZOLogger). From version 1.2.1 the script requires an exact version of
  each, and `Install-Script` installs those versions beside any others.
  This limits accidents and drift: a newer version published under those
  names isn't loaded until a release of this script moves the pin. It
  isn't a defence against someone who can publish as the author, who can
  publish this script with any pin. It is a version number, not a hash:
  nothing checks a module's files or signature when it loads. A fix in a
  module reaches operators only with a release of this script. (A minimum
  version was accepted for OZOLogger on 2026-12-10, D16 I4; withdrawn on
  2026-12-26.)

## Out of scope

- **What the operator chooses to build in:** the answer files and build
  scripts in `Builds`, and the keys given with `-PublicKeyPath`. The
  script checks their form, not their intent.
- **An ISO this run didn't build.** A file with a finished ISO's name
  already in *Downloads* is skipped, not checked (D6, 2026-12-05); if it
  is marked as downloaded, the script warns (D16 F4, 2026-12-10). Whoever
  receives an ISO trusts whoever built it.
- **How the ISOs travel between operators.** The script publishes no hash
  or signature for them; they stay within one organisation (D22,
  2026-12-13).
- **The live tests.** They are for developers, change the computer they
  run on and run only when asked for (D29, 2026-12-25).

## Safety mechanisms

- **Nothing that exists is replaced:** a file already in *Downloads* is
  skipped; the same name in *Downloads* and the lab's `ISO` folder
  touches neither (D15); a folder with an ISO's name fails that ISO
  (D17); a folder in `Mount` with files in it is refused, never emptied
  (D8).
- **Key mistakes:** a key pasted where a path belongs is refused; with
  `-PublicKeyPath`, a Linux ISO that already exists fails the run, so
  nobody takes an old ISO for one with the key (D15); `-AD` with a key
  says the key was ignored (D14).
- **Two desktop accounts stop the run:** with File Explorer running as
  more than one account, the script builds nothing rather than guess
  whose *Downloads* folder to use.
- **Clean-up:** a mount point left by an interrupted run is removed
  first (D8), and so is a leftover staging folder, unless it is or holds
  a link (D9).
- **The "marked as downloaded" warning shows once,** because the skip
  unblocks the ISO (D16 F4, kept by the human, 2026-12-10).

Not safety mechanisms, but security controls: the build folders are only
read, and copied without following links into a staging folder that only
administrators can change (D9, D24); the SHA-256 pin of the two Linux
installer ISOs (the Windows evaluation ISOs are checked when
`ozo-lab-implement-prerequisites` downloads them, not again here); the
finished ISO's permissions are set before the move and never by path
after it (D11); a kept ISO is moved only when nobody but administrators
can change its folders (D15); every key line is rebuilt from its type and
data, never copied (D28).

## Accepted risks

"D" numbers are entries in `DECISIONS.md`.

| # | Risk accepted | Why | Accepted | Reopen when |
|---|---|---|---|---|
| 1 | Medium. A `Mount` folder that other accounts can change is used, with a warning. In the earlier layout, any account that can sign in to the computer can change `Mount`, so it could replace `Mount` with a link during a build and redirect the script's elevated writes. (D25) | Backwards compatibility: the earlier layout is supported, and refusing it would stop existing operators. `ozo-lab-implement-prerequisites -Customization` creates a lab folder without the risk. | 2026-12-16 | The earlier layout stops being supported. |
| 2 | A lab folder that other accounts can change is used, with a warning: another account could change the answer files and build scripts that go into the ISOs. (D9) | As row 1 (D2). | 2026-12-07 | As row 1. |
| 3 | Any Hyper-V VM on the computer can read the finished ISOs; none can change them. (D26, which amends D11) | A VM must start from an ISO rebuilt after it was attached, with no extra step. The ISOs hold only the lab's published passwords and, at most, a public key. | 2026-12-19 | An ISO ever carries a real secret, or Windows stops honouring the Hyper-V virtual machines group on a file's permissions. |

## Noted, no change

Lows and informational findings on record that are still true. "Out of
scope since 2026-12-26" means the shared model, agreed that day, no
longer counts the attacker; the decision named is where the human
accepted the finding before that.

- **The move to *Downloads* is a check, then a move** (Low; D11 residual,
  D16 F2, accepted again as D20 with the operator keeping full control of
  the ISO; reviews of 2026-12-07 and 2026-12-10). Precondition: code
  running as the operator that wins a race of milliseconds. (out of scope
  since 2026-12-26)
- **Hard links in `Builds` are copied as files** (D11 F2, not fixed;
  review of 2026-12-07). Precondition: write access to `Builds`, which
  the operator has by design. (out of scope since 2026-12-26)
- **The kept-ISO check doesn't test whether the lab folder itself is a
  link** (Low; D16 F3; review of 2026-12-10). The owner half of that
  finding was closed in 1.0.2 (D24). Precondition: an account that can
  replace the lab folder, so an administrator; in the earlier layout a
  kept ISO is never moved. (out of scope)
- **A local link that leads to a network share passes the `-LabPath`
  check** (Low; D16 F5 residual; 2026-12-10), **and so does a key file
  that is such a link** (Informational; D16 I3; 2026-12-10).
  Precondition: the operator names that path, and the link needs the
  symbolic-link right. (out of scope since 2026-12-26)
- **A kept ISO swapped for a link between the check and the move**
  (Informational; D15 residual, D16 I1; 2026-12-10). Precondition: the
  operator's account, with the symbolic-link right. (out of scope since
  2026-12-26)
- **A symbolic link to a file, with an ISO's name, in *Downloads* is
  skipped like a file, and unblocked** (D17, "Not covered"; 2026-12-10).
  Precondition: as the line above. (out of scope since 2026-12-26)
- **The owner rule can count an administrator's own account as a
  writer** when that account, not the Administrators group, owns the
  folder (Informational; review of 2026-12-16). It fails closed: a
  warning, or a kept ISO that isn't moved. Precondition: none; no
  attacker.
- **Every key gets the same comment, and any one key gives root on every
  VM built from the ISOs** (Informational I-1; review of 2026-12-25). The
  log's fingerprints tell the keys apart. Precondition: the operator adds
  someone else's key file. The README says so.
- **`OZO_LIVE_TESTS` is shared with OZO-Lab-Implement-Prerequisites**
  (Informational I-2; review of 2026-12-25). Precondition: a developer
  leaves it set, and a later test run changes their computer. The README
  says to set it for one session.
- **A module with the required version number in a folder that comes
  earlier on the module path is loaded in place of the installed one**
  (review of 2026-12-26). Precondition: write access to the module
  folders or the module path of the account that runs the script, which
  is that account or an administrator. (out of scope)
- **In a PowerShell session that has also loaded a newer version of a
  required module** (by `Import-Module`, or by calling a command that
  only the newer version has), **a later run in that session calls the
  newer version** (Informational; review of 2026-12-26). Precondition:
  none; no attacker. A new session loads only the required versions.
