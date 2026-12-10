# ozo-lab-customize-isos: Debian hands-off, plan 1

**Status: Draft, not approved**, except the swap fix and the guard (item 6),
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
setting as a case. The same rule is in ozo-preseed-library. Results of the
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
with the fixes below, and runs it. `/root/ozo-relay-verify.sh` was lost in the
reinstall and its source isn't in the notes: rewrite it or drop it.

**No tester key in OZO-Lab (P3),** and not through the ISO's key either, which
would make it an unrestricted root key. `--relay` copies
`ozo-relay-tester_ed25519.pub` from the workstation to `/root/ozo-relay/` before
it runs the script. Its `authorized_keys` line allows one command, a filtered
log reader, from the lab's network only. The script changes only its own line.

| Thing | Made | Who needs it, and how |
|---|---|---|
| `ozosmtp` password | On the VM, 0600 | The human **and no agent** (P6), at test time, with `cat /root/ozo-relay/ozosmtp.password` in the human's own session. The pairing script never reads it. This is a rule, not a barrier: the agents' key is root's |
| Lab CA key | On the VM, in memory only, destroyed after signing | Nobody |
| Lab CA certificate | On the VM | The AD client, imported into `LocalMachine\Root` after each reinstall; the pairing script fetches and checks it |
| Tester private key | On the workstation, as now | Nobody else |
| Relay's SSH host key | On the VM | The AD client's `known_hosts`; the pairing script refreshes the copy, from the `known_hosts` it uses |

**Fixes to the script (P6):**

- It fails as it stands on an install with no key: `sed -i` on
  `/root/.ssh/authorized_keys`, which doesn't exist yet, under `set -e`. Before
  it:

  ```
  install -d -m 0700 /root/.ssh
  touch /root/.ssh/authorized_keys
  chmod 0600 /root/.ssh/authorized_keys
  ```

- The CA key can survive a failed run, because `ca.crt` is written first, to
  its final place, so a retry skips the block that would shred the key. Work
  in memory, clean up on any exit, and install `ca.crt` last:

  ```
  work="$(mktemp -d /run/ozo-relay.XXXXXX)"
  cleanup() { rm -rf "$work"; }
  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM
  # ... ca.key, ca.crt, trusted.key, trusted.csr and trusted.crt, all in $work ...
  openssl verify -CAfile "$work/ca.crt" "$work/trusted.crt"
  install -m 0600 "$work/trusted.key" "$TLS/trusted.key"
  install -m 0644 "$work/trusted.crt" "$TLS/trusted.crt"
  rm -f "$work/ca.key"
  # Last, because its presence means that all the above worked
  install -m 0644 "$work/ca.crt" "$SECRETS/ozo-test-lab-ca.crt"
  ```

  `/run` is a RAM disk, so the key never reaches the disk and a power cut
  destroys it. `shred` promises neither on ext4. Put the traps at the top of
  the script, so they cover all of it.
- Add `extendedKeyUsage=critical,serverAuth` to the CA. Its name constraints
  limit web and mail servers' names, not code signing, and this CA goes in a
  Windows trusted root store. (Linny's addition; PaulBlart to confirm.)

**Fetching the CA (P2).** The pairing script fetches it only over a connection
whose host key is in `~/.ssh/ozo-lab/known_hosts` (which isn't compared with
the console: the human's answer to P2, in the AlmaLinux plan's item 4), and
**refuses it** unless all of these hold:

- one certificate, self-signed, subject `O=OZO Linux Lab`, valid for no more
  than 180 days;
- `basicConstraints` critical, `CA:TRUE, pathlen:0`;
- `keyUsage` critical, certificate and CRL signing only;
- `extendedKeyUsage` server authentication only;
- **`nameConstraints` critical, permitting exactly `DNS:ozo-test.lab` and
  `IP:172.16.1.4/255.255.255.255`.**

Compare the text of `openssl x509 -noout -ext ...` with a fixed expected text,
so anything extra fails too. A refused CA is deleted, and the script exits 1.
Otherwise it prints the SHA-256 thumbprint.

**Importing it (Pshelly).** The import step takes that thumbprint and refuses
any other certificate. It then **removes every earlier lab CA** from
`LocalMachine\Root` (subject starting `OZO test relay lab CA`, in
`O=OZO Linux Lab`, with another thumbprint), and only then imports the new one.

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
  and no `ca.crt`, and the next run succeeds. The script as it stands fails
  this.

For the pairing script's CA check: the real certificate passes; one without
name constraints, with them not critical, with an extra permitted name, or with
no `extendedKeyUsage` is refused.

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

## Verify

1. `pwsh -NoProfile -File .\Tests\Invoke-LinuxTests.ps1` in OZO-Lab exits 0.
2. A nested install, then at the next reinstall:
   - `lvs --units m debian`: swap 3812 MiB; `vgs`: about 6048 MiB free;
   - `getent hosts ozo-lab-alma10`; `/root/.ssh/id_ed25519` is 0600;
   - if the relay is wanted: ports 2525, 2526 and 587 listen, open to
     172.16.1.0/24 only; no `ca.key` is left on the VM; and after the import,
     the AD client trusts one lab CA, the new one;
   - the pairing script, then `ssh root@ozo-lab-alma10 true` from this VM with
     no prompt.

## Who does what

Linny: preseed, relay script, checker. PaulBlart: items 4 and 5 first. Contesta:
audit and official run. Pshelly: the CA import step in OZO-PowerShell-Module's
live tests. Commela: item 8. The human: decision 1 and the reinstall.

## PaulBlart's findings on the mail relay (2026-12-10)

For Linny, before the relay CA is next built or imported:

- **F2, Medium:** the published script (`claude/labs/ozo-linux-lab.md:475-497`)
  still lacks this plan's P6 and EKU lines. If it stops after its line 477,
  `ca.key` stays in `/tmp/tmp.*` and a rerun never shreds it. Without
  `extendedKeyUsage=critical,serverAuth`, whoever holds the key can sign code
  that the AD client trusts. **Verified** with .NET's `X509Chain` on
  PowerShell 7: the EKU refuses code signing, e-mail and no-EKU certificates.
- **F3, Low:** the planned CA check compares `openssl x509 -ext` output, which
  shows only the extensions named, and reads only the file's first
  certificate. Also compare the full list, expected exactly SKI, AKI,
  basicConstraints, keyUsage, nameConstraints and extendedKeyUsage; require
  one `BEGIN CERTIFICATE`; import that checked file.
- **I4:** the *untrusted* test certificate (`ozo-linux-lab.md:500-505`) comes
  out `CA:TRUE`: add `basicConstraints=critical,CA:FALSE`.
- **Optional, the human's call (Pshelly):** remove the CA from the client when
  the live test ends.
