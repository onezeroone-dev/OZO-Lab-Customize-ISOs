# ozo-lab-customize-isos: Debian hands-off, plan 1

Status: **Draft** 2026-12-09. Not approved, except the swap fix and the guard (item 6), which are done; STATUS.md step 5.

**Earlier status: Draft, not approved**, except the swap fix and the guard (item 6),
which are done (Linny, 2026-12-09; revised the same day, when the lab files
moved to OZO-Lab, after PaulBlart's review, and after the human's answers: the
test relay is opt-in, and those in the linux-isos plan). It changes
`Builds/Debian/ozo-linux-lab-debian-13-vm.cfg` in OZO-Lab. The ISO
it's built into is `ozo-lab-customize-isos-linux-isos-plan-1.md`; the AlmaLinux
half, with the rules and the pairing script, is
`ozo-lab-customize-isos-almalinux-hands-off-plan-1.md`.

## What the installer can do

| # | Item | Installer | What's left by hand |
|---|---|---|---|
| 1 | Swap and free space | **Done** | Nothing |
| 2 | `xorriso` | Fully | Nothing |
| 3 | `/etc/hosts` line for `ozo-lab-alma10` | Fully | Nothing |
| 4 | Inter-VM key: make this VM's pair | Fully | The pairing script |
| 5 | Test SMTP relay | **Not at all**: opt-in (the human) | `ozo-lab-pair.sh --relay` when a test needs it; import its new CA on the AD client before a live relay test |
| 6 | The guard: Hyper-V VMs only, and its message | **Done** | Nothing |
| 7 | The agents' SSH key | Fully, if the ISO was built with it (**done**) | Give the customizer the key file |
| - | Trusting the other VM; root's password | **Not at all** | As in the AlmaLinux plan |

## 1. Swap: done

`guided_size max` gave the last volume, swap, all the free space: 9,860 MiB,
with 0 left in the volume group (**Verified** on the installed VM). It's now
`36 GB`: at least the volumes' 35,000 MB, or the install stops at a hidden
question, and less than the group's free space, or the bug returns. The
checker fails a size that fills the group, and the self-test has the old
setting as a case. The same rule is in OZO-Preseed-Library. Results of the
nested install are in "Evidence".

## Required

All `late_command` lines go before the `chage` line.

### 2. `xorriso`

Add it to `pkgsel/include`.

### 3. `/etc/hosts`

```
    echo '172.16.1.3  ozo-lab-alma10' >> /target/etc/hosts; \
```

### 4. This VM's inter-VM key pair

```
    mkdir -p /target/root/.ssh; \
    chmod 0700 /target/root/.ssh; \
    in-target ssh-keygen -q -t ed25519 -N '' -C 'root@ozo-lab-debian13 inter-VM' -f /root/.ssh/id_ed25519; \
```

### 5. The test SMTP relay, only when it's asked for

The human decided on 2026-12-09 that no install builds it. So there's no
first-boot unit, and the ISO carries no relay files.
`ozo-lab-pair.sh --relay` copies the setup script, now in `ozo-linux-lab.md`,
from the Orchestrator repository (proposed `claude/labs/ozo-relay-setup.sh`),
which has the fixes below, and runs it. `/root/ozo-relay-verify.sh` was lost in
the reinstall and its source isn't in the notes: rewrite it or drop it.

**No tester key in OZO-Lab (P3),** and not through the ISO's key either, which
would make it an unrestricted root key. `--relay` copies
`ozo-relay-tester_ed25519.pub` from the workstation to `/root/ozo-relay/` before
it runs the script. Its `authorized_keys` line allows one command, a filtered
log reader, from the lab's network only. The script changes only its own line.

| Thing | Made | Who needs it, and how |
|---|---|---|
| `ozosmtp` password | On the VM, 0600 | The human **and no agent** (P6), at test time, with `cat /root/ozo-relay/ozosmtp.password` in the human's own session. The pairing script never reads it. This is a rule, not a barrier: the agents' key is root's |
| Lab CA key | On the VM, in memory only, destroyed after signing | Nobody |
| Lab CA certificate | On the VM | The AD client, imported into `LocalMachine\Root` before a live test, and removed when it ends; the pairing script fetches and checks it |
| Tester private key | On the workstation, as now | Nobody else |
| Relay's SSH host key | On the VM | The AD client's `known_hosts`; the pairing script refreshes the copy, from the `known_hosts` it uses |

**Fixes to the script (P6): done** (Linny, 2026-12-10), in `ozo-linux-lab.md`:

- It failed on an install with no key: `sed -i` on
  `/root/.ssh/authorized_keys`, which didn't exist yet, under `set -e`. It now
  makes the directory and the file first.
- The CA key could survive a failed run, because `ca.crt` was written first,
  to its final place, so a retry skipped the block that would shred the key.
  Now:
  - the key is made in `/run`, which is in memory. (Memory can be swapped out,
    so "never on the disk" isn't guaranteed, but it's there for seconds);
  - traps at the top delete that directory however the script ends, and the
    key goes as soon as the certificate is signed;
  - every run starts by deleting what a killed run left (nothing can trap
    `SIGKILL`), and any `/tmp/tmp.*/ca.key` from the script's older version.
    A CA whose key was left is thrown away too;
  - `ca.crt` is installed last, and both certificates are rebuilt unless the
    587 certificate verifies against it. So they're also rebuilt once they
    expire, and then need a new import.
- The CA has `extendedKeyUsage=critical,serverAuth`. Its name constraints
  limit web and mail servers' names, not code signing, and this CA goes in a
  Windows trusted root store. (PaulBlart confirmed it: F2.)

**Fetching the CA (P2).** The pairing script fetches it only over a connection
whose host key is in `~/.ssh/ozo-lab/known_hosts` (which isn't compared with
the console: the human's answer to P2, in the AlmaLinux plan's item 4), and
**refuses it** unless all of these hold:

- the file holds exactly one `BEGIN CERTIFICATE` and no other PEM block;
- self-signed, subject `O=OZO Linux Lab`, valid for no more than 180 days;
- `basicConstraints` critical, `CA:TRUE, pathlen:0`;
- `keyUsage` critical, certificate and CRL signing only;
- `extendedKeyUsage` critical, server authentication only;
- **`nameConstraints` critical, permitting exactly `DNS:ozo-test.lab` and
  `IP:172.16.1.4/255.255.255.255`**;
- **no other extension** but the subject and authority key identifiers. The CA
  as the script makes it has exactly these six (**Verified**, OpenSSL 3.5 on
  Debian 13).

This compares the certificate's raw extensions (`openssl asn1parse`) with a
fixed text, because `openssl x509 -ext` shows only the extensions it's asked
for. It checks a DER copy, which can hold only one certificate, and **that
copy is the file to import**, never the fetched one. A refused CA is deleted,
and the script exits 1. Otherwise it prints the SHA-256 thumbprint. For
`ozo-lab-pair.sh` (**Verified** in Git Bash and Debian, with a real CA and 20
bad files):

```sh
# check_relay_ca FETCHED CHECKED: accept only the relay's CA. Writes CHECKED (DER), the file to import.
check_relay_ca() {
    # One certificate, and nothing else that has a PEM header
    [ "$(grep -c 'BEGIN' "$1")" = 1 ] || return 1
    grep -qx -e '-----BEGIN CERTIFICATE-----' "$1" || return 1
    # From here on, only the copy is checked; DER holds one certificate and no more
    openssl x509 -in "$1" -outform DER -out "$2" || return 1
    openssl x509 -inform DER -in "$2" -out "$2.pem" || return 1
    openssl x509 -in "$2.pem" -noout -subject -nameopt RFC2253 | tr -d '\r' |
        grep -Eqx 'subject=CN=OZO test relay lab CA \(disposable [0-9-]{10}\),O=OZO Linux Lab' || return 1
    # Self-signed and in date, with no more than 180 days left (and an hour for clocks that differ)
    openssl verify -x509_strict -check_ss_sig -CAfile "$2.pem" "$2.pem" >/dev/null || return 1
    if openssl x509 -in "$2.pem" -noout -checkend 15555600 >/dev/null; then return 1; fi
    # Every extension, its critical flag and its value, with the two key identifiers masked
    [ "$(openssl asn1parse -in "$2.pem" | tr -d '\r' | sed -n '
        /cont \[ 3 \]/,$ {
            /:d=5 /!d
            s/.*prim: //; s/  */ /g
            s/^\(OCTET STRING \[HEX DUMP\]:0414\)[0-9A-F]\{40\}$/\1(key id)/
            s/^\(OCTET STRING \[HEX DUMP\]:30168014\)[0-9A-F]\{40\}$/\1(key id)/
            p
        }')" = 'OBJECT :X509v3 Subject Key Identifier
OCTET STRING [HEX DUMP]:0414(key id)
OBJECT :X509v3 Authority Key Identifier
OCTET STRING [HEX DUMP]:30168014(key id)
OBJECT :X509v3 Basic Constraints
BOOLEAN :255
OCTET STRING [HEX DUMP]:30060101FF020100
OBJECT :X509v3 Key Usage
BOOLEAN :255
OCTET STRING [HEX DUMP]:03020106
OBJECT :X509v3 Extended Key Usage
BOOLEAN :255
OCTET STRING [HEX DUMP]:300A06082B06010505070301
OBJECT :X509v3 Name Constraints
BOOLEAN :255
OCTET STRING [HEX DUMP]:301EA01C300E820C6F7A6F2D746573742E6C6162300A8708AC100104FFFFFFFF' ] || return 1
    openssl x509 -in "$2.pem" -noout -fingerprint -sha256 | tr -d ':\r' | sed 's/.*=//'
}
```

**Importing it (Pshelly).** The import step takes the checked DER file and
that thumbprint, and refuses any other certificate. It then **removes every
earlier lab CA** from `LocalMachine\Root` (subject starting `OZO test relay lab
CA`, in `O=OZO Linux Lab`, with another thumbprint), and only then imports the
new one.

**Removing it (Pshelly).** The human decided on 2026-12-10: **the CA is removed
from the AD client when the live test ends**, pass or fail. On the client, as
an administrator, with the thumbprint that the check printed:

```powershell
$CaSha256 = "<the SHA-256 thumbprint>"
Get-ChildItem -Path Cert:\LocalMachine\Root |
    Where-Object { $_.GetCertHashString("SHA256") -eq $CaSha256 } |
    Remove-Item -ErrorAction Stop
```

It matches the thumbprint, never the name. Windows shows a certificate's SHA-1
as its `Thumbprint`, which is why this doesn't use that property. (**Verified**
in Windows PowerShell 5.1 and PowerShell 7, with `-WhatIf` only.)

For Pshelly to add to OZO-PowerShell-Module's `Tests/Invoke-LiveTests.ps1`,
which neither imports nor removes a CA today:

- two parameters together, for the checked DER file and its SHA-256
  thumbprint; without them, nothing changes;
- the import before Pester runs, inside a `try`;
- the removal in that `try`'s `finally`, so that a failed or stopped run (Ctrl+C)
  removes it too. It then looks again, and exits 1 if the CA is still there.

A client that's switched off in mid-test keeps the CA until the next import
removes it, or until the command above is run by hand.

### 6. The guard (done)

The same as the AlmaLinux plan's item 6, in `partman/early_command`, with 36 GiB
and no override. Two differences:

- it runs later, once the network and mirror are set up, so a refusal shows
  after two or three minutes;
- it checks that the SSH key file is there, but not that it's undamaged:
  `late_command` does that.

### 7. Tests (OZO-Lab `Tests/Linux/Debian`)

A pinned `/etc/hosts` line. The guard's and the key's cases, and the rule that
no public key is in the preseed, are done.

For the relay script (Bats, with stub commands, in the Orchestrator
repository):

- it runs with no `/root/.ssh` at all;
- a stub `openssl` that fails at each call in turn leaves no `ca.key` anywhere
  and no `ca.crt`, and the next run succeeds. (Run by hand on 2026-12-10, with
  the published script: see "Evidence". The Bats tests aren't written.)

For the pairing script's CA check: the real certificate passes; one without
name constraints, with them not critical, with an extra permitted name, with no
`extendedKeyUsage`, with any extra extension, or with a second certificate in
the file is refused.

### 8. Documentation (Commela)

The preseed's header, and OZO-Lab's README for the Linux lab. Security updates
come from `http://security.debian.org`, signed by Debian: the installer always
uses HTTP there, and the human chose to keep it.

## Decisions for the human

1. **The relay's CA: new at each reinstall, or kept?** Recommended: **new**, as
   now. Its key is destroyed, so the root the AD client trusts can sign nothing
   else. The cost is one import before the next live test. Keeping it would
   mean a CA key on the workstation.
2. **Should every public lab build run the SMTP relay?** Answered 2026-12-09:
   **no, only when asked for** (item 5).

## Evidence

Nested install of the whole preseed (2026-12-09, `ozo-lab-alma10`, UEFI, 40 GiB
disk plus two 10 GiB ones), with the addresses changed, items 3 and 4's lines
added, a test key, the preseed in the initrd and **no boot parameters**:

- **Verified:** swap 3,812 MiB and 6,048 MiB free, as predicted; system
  `running`, ZFS loaded with its cap.
- **Verified:** the host name is `ozo-lab-debian13`, with nothing on the boot
  line.
- **Verified:** items 3 and 4 work as written. The installer's own network step
  doesn't overwrite `/etc/hosts`, and the key is 0600.
- `sdb` and `sdc` again came up out of order; `sda` was right.

The relay script (2026-12-10, WSL Debian 13, in a sandbox: paths changed, real
OpenSSL, the system commands stubbed). **Verified:**

- a run with each of its 44 command calls failing in turn, before or after
  doing its work, or with the script sent `SIGTERM` there (132 runs), leaves no
  `ca.key`, and the next run succeeds;
- with `SIGKILL` at each of the 44, the key survived at 8 or 9 points, and
  the next run deleted it, even if that run failed at `apt-get`;
- the old script left the key at 3 points, even after a rerun; the new one
  cleaned up and made a new CA;
- a rerun after a good run changes no certificate, and `shellcheck` is clean.

## Verify

1. `pwsh -NoProfile -File .\Tests\Invoke-LinuxTests.ps1` in OZO-Lab exits 0.
2. A nested install, then at the next reinstall:
   - `lvs --units m debian`: swap 3812 MiB; `vgs`: about 6048 MiB free;
   - `getent hosts ozo-lab-alma10`; `/root/.ssh/id_ed25519` is 0600;
   - if the relay is wanted: ports 2525, 2526 and 587 listen, open to
     172.16.1.0/24 only; no `ca.key` is left on the VM; and after the import,
     the AD client trusts one lab CA, the new one. Once the live test ends, it
     trusts none;
   - the pairing script, then `ssh root@ozo-lab-alma10 true` from this VM with
     no prompt.

## Who does what

Linny: preseed, relay script, checker. PaulBlart: items 4 and 5 first. Contesta:
audit and official run. Pshelly: the CA import and removal steps in
OZO-PowerShell-Module's live tests. Commela: item 8. The human: decision 1 and
the reinstall.

## PaulBlart's findings on the mail relay (2026-12-10)

All fixed or decided on 2026-12-10, before the relay's CA is next built or
imported. The lab VMs weren't touched.

- **F2, Medium: fixed** (Linny). The published script in
  `claude/labs/ozo-linux-lab.md` lacked this plan's P6 and EKU lines. If it
  stopped partway, `ca.key` stayed in `/tmp/tmp.*` and a rerun never shredded
  it. Without `extendedKeyUsage=critical,serverAuth`, whoever holds the key
  can sign code that the AD client trusts. **Verified** with .NET's
  `X509Chain` on PowerShell 7: the EKU refuses code signing, e-mail and no-EKU
  certificates.
- **F3, Low: fixed** in item 5's design (Linny). The planned CA check compared
  `openssl x509 -ext` output, which shows only the extensions named, and read
  only the file's first certificate. `ozo-lab-pair.sh` isn't written yet: it
  must use item 5's function.
- **I4: fixed** (Linny). The *untrusted* test certificate came out `CA:TRUE`;
  it now has `basicConstraints=critical,CA:FALSE`.
- **Removing the CA from the client when the live test ends** (PaulBlart called
  it optional): **decided by the human on 2026-12-10: yes.** The step is in
  item 5; Pshelly hasn't added it to the live tests yet.
