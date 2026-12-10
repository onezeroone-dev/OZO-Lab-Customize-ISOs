# ozo-lab-customize-isos: Linux ISOs, plan 1

**Status: reviewed; not built.** The human's decisions are made apart from
the six in "For the human to decide". Where the text below still says
one Enter, "Decisions" wins: **a 60-second countdown**. Written as a draft (Linny, 2026-12-09; PowerShell side by Pshelly
and security review by PaulBlart the same day). The PowerShell isn't written.
The ISO method was tried with throwaway prototypes: Linny's in Python, which
booted, and Pshelly's in PowerShell, which didn't need to (see "Evidence").

## Goal

`ozo-lab-customize-isos.ps1` builds four ISOs on an operator's Windows host:
the two Windows ones, as today, and two for the OZO Linux Lab:

| ISO | From | Built in |
|---|---|---|
| `OZO-Linux-Lab-AlmaLinux.iso` | `ISO\almalinux.iso` (10.3 boot ISO) | `Builds\AlmaLinux` (OZO-Lab) |
| `OZO-Linux-Lab-Debian.iso` | `ISO\debian.iso` (13.8.0 netinst ISO) | `Builds\Debian` (OZO-Lab) |

A person boots one, and after a 60-second countdown the install runs to the end. There's
nothing to type on the boot line, and nothing comes from OZO's web server.

**Rules (the human, 2026-12-09):** everything the ISOs need is in OZO-Lab's
`Builds`. It's public, so no secret goes in it, and neither does the agents'
public SSH key; an operator can add a key of their own (step 3a). The VMs are disposable.

**Companion plans:** what each installed VM sets up is in
`ozo-lab-customize-isos-almalinux-hands-off-plan-1.md` and
`ozo-lab-customize-isos-debian-hands-off-plan-1.md`. Neither has to be finished
first: the files in `Builds` install as they are.

## Safety

A booted lab ISO erases the first disk. So:

- **The menu counts down 60 seconds** (`timeout=60`); Enter starts it at once
  ("Decisions", 1). Its one entry says it erases the disk.
- **The disk guards stay** in the kickstart and preseed. They're no
  protection against booting the right VM by mistake.
- **The guards must also check for a Hyper-V VM** (PaulBlart P1, Medium; Linny
  builds it). They test only the disk's size today, so an ordinary PC passes.
  `%pre` and `partman/early_command` also require
  `/sys/class/dmi/id/sys_vendor` = `Microsoft Corporation` and `product_name` =
  `Virtual Machine`. The menu entry names the VM it's for. Step 3b adds to this.
- **UEFI only.** The lab VMs are Generation 2. On a BIOS computer, the lab's
  hands-off install must not start (step 3 below). Debian's ISOLINUX may still
  offer a `boot:` prompt for the stock, interactive installer (untested).
- Nothing on the ISO is secret, but it's still labelled and not published.

## How to rebuild a Linux ISO on Windows

**Recommended: patch the ISO in PowerShell, with no other tool.** Copy the
original byte for byte, then:

1. **Add one small archive.** Append a cpio ("newc") archive to the end of the
   file, holding `/preseed.cfg` (Debian) or `/ks.cfg` (AlmaLinux), and Debian's
   companion files under `/ozo/`. Not gzipped: it's about 13 KB, the kernel
   reads plain cpio after a compressed one (**Inferred**; Linny tests it), and
   the file can be checked by eye. If it doesn't boot, gzip it with
   `GZipStream`. List a folder (`ozo`) before its files, because the kernel
   doesn't create missing folders.
2. **Replace the boot menu in place.** Overwrite `grub.cfg` with a one-entry
   menu of the same length, padded with newlines. Debian has one copy
   (`/boot/grub/grub.cfg`, 6,115 bytes). AlmaLinux has two identical ones
   (1,600 bytes): `/EFI/BOOT/grub.cfg`, and one inside the hidden EFI boot
   image, which is the one the firmware uses. Find them by content, scanning
   the whole file (2 seconds), and check that one hit is where the directory
   record says.
3. **Point a file at the archive.** Change one directory record (its start
   and size, in both byte orders), in the ISO 9660 and the Joliet tree, and
   the volume's size in both descriptors (AlmaLinux's differ today, because
   its Joliet one leaves out the EFI image; set both to the new total). Pad the
   end to 2,048 bytes. Use a file only BIOS boot needs
   (AlmaLinux `/boot/grub2/grub.cfg`, Debian `/isolinux/isolinux.cfg`): the
   menu then loads it as a second initrd, and BIOS boot loses its menu, which
   is what we want.

Everything else, boot records included, stays as the distribution made it.
Pshelly's verdict: **sound and maintainable on 5.1 and 7**. It's 8 small writes
for AlmaLinux and 7 for Debian. Allow 250-300 lines in house style with error
handling, plus tests. PaulBlart endorses it over an elevated, unsigned
`xorriso`.

| Alternative | Why not |
|---|---|
| `oscdimg`, already installed | Writes no Rock Ridge, so names and symbolic links change. AlmaLinux's EFI boot image isn't a file on the ISO, so `oscdimg` has nothing to boot from |
| `xorriso` or `mkksiso` in WSL | The normal tools, but operators may have no WSL |
| A Windows build of `xorriso` | A third-party binary, run as administrator: a supply-chain risk for 300 lines of code |
| Build on a lab VM | The VM doesn't exist until the ISO does |
| An `OEMDRV` disk (OZO-Linux-Lab-Install-VMs) | AlmaLinux only; Debian's installer looks for nothing similar |

### Evidence (2026-12-09, nested UEFI guests on `ozo-lab-alma10`)

The prototype repointed the initrd itself at a copy with the archive added,
instead of step 3's small file. Both original ISOs, patched that way:

- **Verified:** both boot, and both menus wait for Enter.
- **Verified:** Debian reads `/preseed.cfg` with only `priority=critical` on
  the boot line: static network, no questions.
- **Verified:** Debian's disk guard stops at "Starting up the partitioner" for
  a 10 GiB `sda`. That's the first time it ran in the real installer.
- **Verified:** AlmaLinux reads `inst.ks=file:/ks.cfg` from the initrd, and
  the kickstart's static address works **with no `ip=`** on the boot line.
- **Verified:** AlmaLinux's guard stops for a 10 GiB `sda` before writing
  anything, but **the operator sees a Python traceback ending in
  `ScriptError`, not the guard's message** (see the AlmaLinux plan).
- **Verified:** the lab preseed in the initrd needs no boot parameters at all
  with the stock Debian installer (a separate network-boot test).
- **Verified:** the patched AlmaLinux ISO installed the whole lab kickstart
  (addresses changed) and the VM started with its host name and key-only SSH.
- **Verified:** after that install, the guest started from the ISO again,
  although the kickstart says `reboot --eject`, and stopped at the menu. With
  no wait, it would have reinstalled itself in a loop. Hyper-V did eject the
  stock ISOs on 2026-12-09.
- **Since tried (Linny, later that day), Verified:** step 3's small-file
  variant and its plain archive boot on both, and the 60-second countdown
  starts the install by itself.
- **Not tried:** Hyper-V itself; whether the patched ISO ejects there; a full Debian install
  from the patched ISO.

### Evidence: the PowerShell prototype (2026-12-09, ZA-XPS-8940)

Steps 1-3 exactly as written above (plain archive, small-file variant), on the
two real ISOs, with a placeholder menu. Not booted.

- **Verified:** 5.1.26100 and 7.6.10 write byte-identical ISOs.
- **Verified:** the source hashes match the pins below; the menu is found once
  (Debian) and twice (AlmaLinux: 7,763,968 and 949,796,864, the second inside
  the EFI image that the boot catalog names).
- **Verified:** Linux mounts both (WSL, loop device). Only the menu and the
  repointed file differ from the original, and `cpio` lists the repointed
  file's contents.
- **Verified:** putting the original bytes back in the patched places, in
  memory, gives the source's SHA-256.

| 953 MB AlmaLinux ISO | 5.1 | 7 |
|---|---|---|
| Copy and hash the source | 3.3 s | 2.8 s |
| Scan all of it for the menu | 1.8 s | 0.9 s |
| Build (copy, hash, scan, patch) | 4.6 s | 3.9 s |
| Read back and check | 5.3 s | 3.4 s |

## Work

### 1. Rename the script (Pshelly)

- `ozo-ad-lab-customize-isos.ps1` becomes `ozo-lab-customize-isos.ps1`,
  **version 1.0.0**, with a **new GUID**: the Gallery ties a GUID to the old
  name. The old script stays on the Gallery under its own name, from the frozen
  repo.
- New `PROJECTURI`, `LICENSEURI`, `RELEASENOTES`, `TAGS` and help; a fresh
  CHANGELOG; README, SECURITY.md, `PSScriptAnalyzerSettings.psd1`'s comment,
  tests and `agents-documentation/` renamed to match. The version, GUID and
  file-name tests (`Tests/Unit/CustomizeISOs.Tests.ps1:11,17,94-97`,
  `Tests/Live/MountFolder.Live.Tests.ps1:10-11`) change with it.
- **Folder parameter** (decision 6): `-LabPath`, as in Implement-Prerequisites,
  with the aliases `OZOLabDir` and `OZOADLabDir`. **Trap:** the last lines read
  `$PSBoundParameters.ContainsKey("OZOADLabDir")`, and `$PSBoundParameters`
  holds a parameter's main name, never its alias. If the check isn't renamed
  too, a folder the operator gives is no longer "used exactly", silently. Test
  all three names.
- Keep the `C:\ozo-ad-lab` fallback for the Windows ISOs. That folder has no
  Linux files, so `-Linux` reports them missing.
- Existing commands need the new name, plus `-AD` to build only what they built
  before (decision 5).

### 2. Choose what to build

`-AD` and `-Linux`, as in `ozo-lab-create-vms`; neither means both. Two plain
switches: no parameter sets are needed. Each ISO keeps today's rules: skipped if
it exists, staged in admin-only `Mount`, given its own permissions, moved to the
operator's Downloads. `ShouldProcess` in `Main` guards each ISO; that is the
only `-WhatIf` protection, because .NET file calls ignore `-WhatIf`. A Linux
failure doesn't stop the Windows ISOs, but the exit code is still 1. A Linux ISO
needs no ADK, so a missing `oscdimg.exe` doesn't fail it.

### 3. Build the Linux ISOs

**Where it goes:** in the script, not a module. A module would be one more
thing to sign, publish and keep in step, for one caller. Five classes, four of them new (with step 3a's `OzoPublicKey`):

| Class | Does |
|---|---|
| `OzoISOBase` (new) | What both kinds share, moved from `OzoISO` unchanged: staging, link checks, robocopy, permissions, unblock, Downloads check, move |
| `OzoISO : OzoISOBase` | The Windows ISO, name and constructor unchanged |
| `OzoLinuxISO : OzoISOBase` | Checks, staging and outcome of one Linux ISO |
| `OzoISOPatch` (new) | The patching: no logging, no paths to Windows tools, works on any `Stream`, throws on every surprise |

`OzoISO`'s constructor does all the work, so a Linux class can't inherit from it
directly. Move the shared methods first, in a commit of its own, with the
existing 98 tests passing unchanged; then add Linux.

**No `Add-Type`:** the speed doesn't need it, and 5.1 compiles it through the
user-writable TEMP folder while elevated (PaulBlart P5). Read 16 MB at a time,
overlapping by the menu's length less one; turn each block into a string with
encoding 28591 (one byte, one character), and use
`IndexOf(..., [StringComparison]::Ordinal)`. Never loop over a large block byte
by byte in PowerShell: patch small arrays, and move ranges with `[Array]::Copy`.

**The sequence, failing closed:**

1. **Stage the build files** (PaulBlart P4): the Windows path's admin-only
   staging, `robocopy /XJ /SL` and second link check. Everything after this
   reads the staged copy only, never `Builds`, where an operator could swap a
   file after it was checked.
2. **Check the staged files:** no CR, no byte-order mark and not empty, in
   `*.cfg` and `*.sh` (Notepad can add both, and both break the installers). The
   message names the file in `Builds` and says how to fix it.
3. **Build the archive from a fixed list** of file names in the script: the
   `.cfg` for each distribution, and Debian's companion files. A missing one
   fails; any other file is ignored with a warning, so a stray "Copy of" never
   reaches an ISO. So a new companion file needs a customizer release.
4. **Copy the source to `<label>.staging\<label>.iso`, hashing as it copies,
   through one handle.** The hash must equal the customizer's own pin. This pin
   is load-bearing: Implement-Prerequisites skips its check when a source has no
   `Sha256` (`:1681`). The same pin applies to a file the operator supplied,
   with **no parameter to bypass it**.
5. **Patch.** Stop unless every directory record, both volume descriptors and
   the expected number of menus are found, and the new menu fits. Record each
   write's place and original bytes.
6. **Check the result:** read it all, put the original bytes back in memory, and
   hash the source's length: it must equal the pin, so every byte outside the
   recorded places is the distribution's. Then reopen it, find the records
   again, and compare the menu and the archive with what was meant.
7. **Only then** move it to `ISO\`, and use today's unblock, permissions and
   move to Downloads. On any failure, staging is deleted with the partial ISO in
   it. Nothing partial may ever sit in `ISO\`: the script takes a file there for
   a finished ISO, skips it and exits 0.

**Pins** (file name, SHA-256, menu paths, expected menu count, repointed file,
new menu) sit in one table in the script. Updating them: check the
distribution's **GPG signature** on its checksum file, change the table, test
boot, release. Both current pins were checked against GPG-signed hashes
(PaulBlart).

- Boot lines:
  - AlmaLinux: `inst.stage2=hd:LABEL=AlmaLinux-10-3-x86_64-dvd inst.ks=file:/ks.cfg quiet`,
    no `rd.live.check` (the patched ISO would fail its media check);
  - Debian: `priority=critical vga=788 --- quiet`.
- Keep each ISO's volume label: AlmaLinux finds its own files by it.

**Tests** (Pshelly; none needs a real ISO, Hyper-V or elevation):

- A helper writes a tiny ISO (about 40 sectors): both descriptors, a boot
  catalog, both directory trees with nested folders, a record list that crosses
  a sector, and a menu stored once or twice. Written from the standard, apart
  from the patcher, so they don't share a mistake. `OzoISOPatch` takes a
  `MemoryStream`, so most tests write no file.
- **The scan:** a menu across two blocks (block size is a parameter, so a test
  uses a tiny one); 0, 1, 2 and 3 hits.
- **Refusals, each proven to write nothing to `ISO\`:** wrong hash; a path
  missing, or there twice; no Joliet tree; a truncated ISO; a menu that's too
  long; CR, byte-order mark, empty file; link; unexpected and missing files; a
  patch that also changes one other byte.
- **The archive:** against a fixed expected byte array, checked once with Linux
  `cpio`; sizes 0, 1, 2 and 3 over a multiple of 4; a folder before its files.
- **Both editions** write the same bytes: a pinned hash of the patched tiny ISO,
  asserted on 5.1 and 7.
- **Orchestration:** `-AD`, `-Linux`, neither, both, `-WhatIf`; a Linux failure
  with Windows built, and the reverse; Linux with no ADK; a leftover partial.
- The `.cfg` names in the fixed list exist in OZO-Lab's `Builds`: skipped, with
  a reason, when that repo isn't beside this one.
- **Live, only when asked:** the two real ISOs, in staging; mount the result
  read-only and compare the files. Then Linny's boots.

### 3a. An optional SSH public key for root (the human's idea, 2026-12-09)

**Reviewed 2026-12-09** by Pshelly, Linny and PaulBlart: sound, build it as
described here. It replaces the consultant's first draft.

A new optional parameter (`-PublicKeyPath`) takes the path of a local SSH
public key. Given one, the customizer adds it to both Linux ISOs, and the
installers put it in root's `authorized_keys`. Without it, no key.

**Evidence (Linny, Verified):** four nested UEFI installs from ISOs patched
as in steps 1-3 (plain cpio, small file repointed, both menus), AlmaLinux and
Debian, with a key and without. Key login worked on both. Trimmed copies of
the lab's files; not Hyper-V; Secure Boot not tried.

**The customizer (Pshelly; about 120 lines, 250 of tests):**

- **Parse each key and write a new line; never copy the file's bytes.** The
  line is `<type> <base64> ozo-lab-operator`, LF, with a final newline. (A
  missing one would join the next key appended to it.) So a private key, an
  option, a control character or a `user@host` comment can't reach the ISO.
  A fifth class, `OzoPublicKey`: bytes in, lines and fingerprints out, throws.
- **`ssh-keygen -l` can't be the check:** it exits 0 on a private key
  (**Verified** by all three).
- Accept ed25519, ECDSA nistp256/384/521, and RSA 2048-16384 (warn below
  3072). Decode the base64: canonical, inner type equals outer, exact field
  lengths, no bytes left over. Refuse everything else, including options
  (dropping `from=` would widen access), certificates, DSA and PuTTY files.
  One bad line refuses the file. At most 16 KB and 10 keys; zero keys refuses.
- Accept CRLF, a byte-order mark, no final newline, and UTF-16LE (Windows
  PowerShell 5.1's `ssh-keygen -y > file` writes it: **Verified**). Harmless,
  because the line is rebuilt. Step 3.2's no-CR rule doesn't apply to it.
- **Read the file once, into memory,** before any ISO is started, and never
  open it again. So there's no swap after the check, and no staging.
- **Never show the file's content** in a message or log: path, line number and
  a fixed reason only. The script is elevated, and OZOLogger writes to the
  event log. Nor the parameter's value, when it looks like a pasted key.
- `[ValidateNotNullOrEmpty()]` (so `-PublicKeyPath $unset` fails instead of
  building without a key); no `ValidateScript`. Resolve with
  `$PSCmdlet.GetUnresolvedProviderPathFromPSPath`; FileSystem only; refuse
  UNC and device paths, which would send the elevated account's credentials to
  that server. Log the full path and SHA-256 fingerprint (computed in .NET).
- **Order:** after staging is checked, before the archive is built. The log
  says the key was added only after step 3.6's check passes.
- **Refuse a build file that doesn't handle the key:** with a key given, the
  staged `.cfg` must contain `/ozo-root-keys.cfg`. `Builds` is operator-edited
  and can be older than the customizer.

**On the ISO:** an optional archive entry, **`/ozo-root-keys.cfg`**, mode
0644, at the top level, on both distributions. Not `/ozo/authorized_keys`:
AlmaLinux loses that. Its initrd copies only top-level names ending in `cfg`
or `ks` (`pre-pivot/50-anaconda-copy-ks.sh`) into the installer's own root
(**Verified**). Pshelly and PaulBlart suggested a kickstart `sshkey` line
instead; the file was chosen because it's tested and the same on both.

**AlmaLinux,** before the existing `%post` (**Verified**; labels and modes come
out right with SELinux enforcing, no `restorecon` needed):

```
# Optional SSH public key for root. Runs in the installer, not the new system.
%post --nochroot --interpreter=/usr/bin/bash --erroronfail --log=/mnt/sysroot/root/ozo-root-key.log
set -euo pipefail
key_file=/ozo-root-keys.cfg
if test -s "$key_file"; then
    fingerprints=$(ssh-keygen -lf "$key_file")
    mkdir -p -m 0700 /mnt/sysroot/root/.ssh
    cat "$key_file" >> /mnt/sysroot/root/.ssh/authorized_keys
    chmod 0600 /mnt/sysroot/root/.ssh/authorized_keys
    echo "ozo-root-key: added for root: $fingerprints"
else
    echo "ozo-root-key: none; this ISO has no SSH public key"
fi
%end
```

**Debian,** in `late_command` before the `chage` line (**Verified**):

```
    if test -s /ozo-root-keys.cfg; then \
        mkdir -p /target/root/.ssh; \
        chmod 0700 /target/root/.ssh; \
        cat /ozo-root-keys.cfg >> /target/root/.ssh/authorized_keys; \
        chmod 0600 /target/root/.ssh/authorized_keys; \
        { \
            echo 'ozo-root-key: added for root:'; \
            chroot /target ssh-keygen -lf /root/.ssh/authorized_keys; \
        } > /target/root/ozo-root-key.log; \
    else \
        echo 'ozo-root-key: none; this ISO has no SSH public key' > /target/root/ozo-root-key.log; \
    fi; \
```

- The log name is the same on both (Linny's tests used
  `ks-post-root-key.log` on AlmaLinux).
- **To add (the consultant's idea; Linny checks):** with a key, the
  customizer also puts `ozo.rootkey=1` on the boot line, and each installer
  fails if that's there and the file isn't. Otherwise a later AlmaLinux
  without the copy step would install with no key and say only "none".
- **Untested:** a damaged key file should stop both installs; OZO-Lab's Linux
  suites against these blocks.
- **Everything appends to `authorized_keys`;** the pairing script must change
  only its own line.

**Root's expired password: the console isn't needed to change it**
(**Verified** on both). A key login without a terminal fails ("Password change
required but no TTY available"); `ssh -t` asks for a new password, never the
old one, then disconnects. So both installer headers, "from the console", are
wrong for a keyed ISO. **First compare the host key's fingerprint on the VM's
console:** the key proves the operator to the VM, not the VM to the operator,
and an impostor would receive the new password.

**The mail relay tester's key doesn't use this** (PaulBlart P3). It needs a
forced command, and here it would become an unrestricted root key. The pairing
script's `--relay` keeps it.

**Help and README (Commela):** give a full path; compare the fingerprint with
`ssh-keygen -lf`; whoever holds the private key is root on every VM built from
that ISO, so don't hand it out; comments aren't kept; to add, change or
**revoke** a key, delete the old ISO, rebuild **and reinstall**.
**Lawra:** a key can identify its owner even without the comment.

**Tests** (Pshelly, about 35, both editions): each accepted type against a
pinned fingerprint; every refusal above, each proven to write nothing and leak
nothing (a marker that appears in no message, with a positive control);
a comment holding `%post`, quotes or ESC; a pasted key as the path; the file
changed after it was read; the two build-file checks; the no-key archive
unchanged byte for byte; and the outcomes in "For the human" below.
Generate private-key-like test input at run time, so secret scanners stay quiet.

### 3b. The countdown's safeguards (PaulBlart, 2026-12-09)

**Verdict: adequate once P1 is built and tested. Before that it's High, so
make no countdown ISO, even for a Hyper-V test.** Both guards run before
anything is written to disk (**Verified**).

- **P1 misses every wrong Hyper-V VM (Medium).** The AD lab VMs' 128 GB disks
  pass both guards, and the Debian ISO passes on the AlmaLinux VM. **Proposed:
  check the VM's whole set of disks** ("For the human", 1), which Create-VMs
  fixes (`ozo-lab-create-vms.ps1:400-401`): AlmaLinux `sda` 70-80 GiB and
  exactly four 10 GiB disks; Debian `sda` 36-40 GiB and exactly two.
  `udevadm settle` first. With it, what's left is Low.
- **Delete the `ozo.guard=any-vm` override (Medium).** It would pass on a
  physical PC. Give the nested test guest Hyper-V's SMBIOS strings and the
  same disks instead, so the shipped ISO is tested unchanged (Linny tries it).
  If that fails, require the `hypervisor` CPU flag, and never skip the disk
  check. This changes both hands-off plans' guard sections and tests.
- **The countdown stops at any key but Enter** (GRUB's `menu.c:707-711`,
  source read; Linny confirms in VMConnect). The text may say "press an arrow
  key to stop". `timeout_style=menu`. The title names the VM, says it erases
  the disk, and fits 80 columns.
- **A refused install** must not restart by itself, and says nothing was
  written and to turn the VM off.
- **BIOS:** AlmaLinux's BIOS GRUB would run the archive as a script. Point at
  a file nothing runs, or start it with a harmless line. Test on a
  Generation 1 VM with no disk.
- GRUB's editor (`e`, `c`) is accepted: console access already owns the VM.

### For the human to decide

The team recommends **yes** to each.

1. **The disk check in 3b.** A lab VM whose disks were resized or added to is
   refused.
2. **A key, and that Linux ISO already exists:** fail, exit 1, and say which
   file to delete. (Skipping would look as if the key had been added.)
3. **A bad key, or a key with `-AD` only:** stop everything, the Windows ISOs
   too, exit 1.
4. **Show "root key SHA256:..." or "no SSH key"** on the boot menu, and on the
   VM's login screen.
5. **Still expire root's password when there's a key,** and the human, not an
   agent, changes it once with `ssh -t`.
6. **Leave hardware security keys (FIDO, `sk-*`) out of 1.0.0.** Pshelly
   recommends it; PaulBlart would accept them.

### 4. The other repositories

Neither Implement-Prerequisites nor Create-VMs is on the Gallery under its new
name (checked 2026-12-09), so these changes break no published caller.

- **OZO-Lab-Implement-Prerequisites, `-Customization`:**
  - Fetch the two Linux ISOs into `<lab>\ISO` with a **new `-LinuxISOs`**
    hashtable of the same shape as `-EvaluationISOs`, and one shared method
    behind both. Adding them to `-EvaluationISOs` would misname them, and
    anyone who passes their own hashtable would silently lose them. `Uri` may
    also be a list, tried in order, so the archive address comes second; a
    `Sha256` is required here. A separate result, `LinuxISOs`. The printed rerun
    command (`:2120`, `:2157`) must handle the new hashtable too.
  - The two new Builds folders (decision 7): keep **one list** of the four
    folders, used at `:1406` (where an operator may have Modify) and `:1606`
    (where it's granted); they must never differ, or the script refuses the
    permissions it gave. **Leave `:1324` (required folders) alone:** lab folders
    made before these exist would be refused as incomplete. Grant only where the
    folder exists (`Get-Acl` throws otherwise), and warn where it doesn't.
    PaulBlart accepts this (Low) with the same rights cap, OWNER RIGHTS entry
    and link walk (D20, D22), and permission tests for all four folders.
  - A lab folder that lacks them gets them only by the operator moving it aside
    and running the script again, carrying over any edits: say so in the
    warning and the customizer's message.
  - Text that says "Builds\Client and Builds\Server" or
    `ozo-ad-lab-customize-isos`: `:28`, `:66`, `:1168`, `:1278`, `:1755`.
- **OZO-Lab-Implement-Prerequisites, `-Installation`:** `-CustomISOPaths` keeps
  its two Windows defaults and its meaning: what it lists must exist. Without
  it, a missing Linux ISO gets a warning only (decision 8).
- **OZO-Lab-Create-VMs:** only the defaults of `-AlmaLinuxISOPath` and
  `-DebianISOPath` change (decision 3). Fall back only when the parameter
  wasn't given; a path the operator gives is used exactly.
- **OZO-Lab:** its release must hold `Builds\AlmaLinux` and `Builds\Debian`
  before the customizer can use them, with LF line endings in the archive.
  Its `.gitattributes` says so; check the real archive.

Current hashes, from each project's checksum file over HTTPS (2026-12-09):

```
d842df0dca98a3bf79c84cfcce49505ba7a7f56f03dcb02639b8377410154f4d  AlmaLinux-10.3-x86_64-boot.iso
3770c7a54890f7574a68a8b402e553806a81d6bccfb379554caad3a9a857931e  debian-13.8.0-amd64-netinst.iso
```

**They go stale:** Debian moves an ISO to its archive at each point release,
about every two months, and AlmaLinux at each minor release. Use versioned
URLs, try the archive location second, and let the operator give their own
copy of the same file.

## Decisions (the human, 2026-12-09)

1. **A 60-second countdown.** The menu's one entry starts by itself after 60
   seconds; Enter starts it at once. The pause gives the operator a moment to
   correct a mistaken boot. (The human first chose no keypress at all, then
   this compromise the same day.)
   - **Safe from a reinstall loop, Verified** 2026-12-09 on Hyper-V with the
     stock ISOs: both VMs' DVD drives were empty after their installs, and
     both firmwares list the installed system ("File") ahead of the DVD. The
     nested KVM guest that came back to the menu isn't Hyper-V. The first
     Hyper-V install confirms that the *customized* ISOs eject too.
   - **The menu text says** which VM it's for, that it erases the disk, how
     long is left, and how to stop it: turn the VM off. GRUB also stops
     counting at most other keys (**Inferred**; Linny tests it, then the text
     may say so).
   - **No other menu entry.** A preseed in Debian's initrd loads on every
     entry, so a "manual install" entry wouldn't be safe
     (`claude/knowledge/linux-pitfalls.md`, "Installers").
   - An unattended wrong machine still installs after a minute, so **the
     Hyper-V check (P1) must be built before the first countdown ISO**. It
     can't tell one Hyper-V VM from another. PaulBlart reviews this.
   The Windows ISOs keep "Press any key" (D10).
2. **Pin the ISO versions, no bypass.** Version upgrades are coordinated for
   the Linux lab, as they are for Windows in the AD lab.
3. **Create-VMs defaults to the customized ISOs,** falling back to stock with
   a warning.
4. **Archive OZO-Linux-Lab-Install-VMs.** Done the same day.
5. **Both labs' ISOs by default, with `-AD` and `-Linux` switches,** just like
   Create-VMs.
6. **`-LabPath`,** with `-OZOLabDir` and `-OZOADLabDir` still working.
7. **Operators may edit `Builds\AlmaLinux` and `Builds\Debian`.**
8. **`-Installation` with no Linux ISOs warns,** and doesn't fail.
9. **The test mail relay is opt-in** (the Debian hands-off plan, decision 2).
10. **ISO names and folders** (the human, later on 2026-12-09), to match how
    the Windows ISOs work. Implement-Prerequisites downloads the originals to
    `<lab>\ISO\almalinux.iso` and `<lab>\ISO\debian.iso`. The finished ISOs go
    to Downloads as `OZO-Linux-Lab-AlmaLinux.iso` and
    `OZO-Linux-Lab-Debian.iso`; Create-VMs' defaults point there. The pins still
    name the exact version, by hash.
11. **`Builds\Client` and `Builds\Server` become `Builds\Windows Client` and
    `Builds\Windows Server`.** Built 2026-12-09 in OZO-Lab,
    Implement-Prerequisites and Customize-ISOs (which still accepts the old
    names).

## Who does what

| Work | Who |
|---|---|
| PowerShell in all three scripts, and its tests | Pshelly |
| Boot lines, menus, build files; trying step 3 and Hyper-V | Linny |
| Security review: the patching, the downloads, the new writable folders | PaulBlart |
| Handing customized AlmaLinux and Debian ISOs to others: trademarks, source offer | Lawra |
| Audit and official test run | Contesta |
| README, help and write-up | Commela |

## Verify

1. The unit suites pass on PowerShell 7 and 5.1.
2. Both ISOs boot in a nested UEFI guest, wait at the menu, and install.
3. On Hyper-V: rebuild both lab VMs from them. Each installs after the countdown,
   ejects the ISO and starts from disk; then the companion plans' checks.
4. In a BIOS (Generation 1) VM, neither ISO starts the lab's install.
5. On a computer that isn't the right Hyper-V VM (a nested guest without
   Hyper-V's SMBIOS strings, or with the wrong disks), the guards stop both.
