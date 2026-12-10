# ozo-lab-customize-isos: Debian hands-off, plan 1

> **Decided (the human, 2026-12-09): the test SMTP relay is opt-in.** It runs
> only on request, so it isn't built by every install. See the linux-isos
> plan, "Decisions", 9. Linny updates the relay items below to match.

**Status: Draft, not approved**, except the swap fix, which is done (Linny,
2026-12-09; revised the same day, when the lab files moved to OZO-Lab, and
after PaulBlart's review). It
changes `Builds/Debian/ozo-linux-lab-debian-13-vm.cfg` in OZO-Lab. The ISO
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
| 5 | Test SMTP relay, if it's wanted (decision 2) | Mostly, at first boot | The pairing script adds the tester's key; import its new CA on the AD client, only before a live relay test |
| 6 | Disk guard: Hyper-V VMs only | Fully | Nothing |
| 7 | SSH host key's fingerprint on the console | Fully | The human compares it |
| - | Trusting the other VM; root's password; the agents' key | **Not at all** | As in the AlmaLinux plan |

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

### 5. The test SMTP relay, built at first boot

`late_command` can't build it: it restarts services and runs `firewall-cmd`,
and the preseed parser forbids `[`, `*`, `?` and here-documents. So:

- **`Builds/Debian/ozo-relay-setup.sh`:** the script now in
  `ozo-linux-lab.md`, which then links to it, with the fixes below. `/root/ozo-relay-verify.sh` was
  lost in the reinstall and its source isn't in the notes: rewrite it or drop
  it.
- **`Builds/Debian/ozo-lab-firstboot.service`:** a oneshot unit, after
  `network-online.target`, `time-sync.target` and `firewalld.service`, with
  `ConditionPathExists=!/var/lib/ozo-lab/firstboot-done`. If it fails, it shows
  in `systemctl --failed` and runs again at the next boot. Its `apt-get` waits
  for the daily update's lock (`-o DPkg::Lock::Timeout=600`).
- **No tester key in OZO-Lab (P3).** A public key there would give our key
  root's `authorized_keys` in every stranger's lab. The pairing script copies
  `ozo-relay-tester_ed25519.pub` from the workstation to `/root/ozo-relay/` and
  runs the setup script again, which adds its line. That line still allows one
  command, a filtered log reader, from the lab's network only.
- The customizer puts both files in the ISO's initrd, under `/ozo/`, and
  `late_command` copies them to `/target` and enables the unit. Nothing is
  downloaded.

| Thing | Made | Who needs it, and how |
|---|---|---|
| `ozosmtp` password | On the VM, 0600 | The human **and no agent** (P6), at test time, with `cat /root/ozo-relay/ozosmtp.password` in the human's own session. The pairing script never reads it. This is a rule, not a barrier: the agents' key is root's |
| Lab CA key | On the VM, in memory only, destroyed after signing | Nobody |
| Lab CA certificate | On the VM | The AD client, imported into `LocalMachine\Root` after each reinstall; the pairing script fetches and checks it |
| Tester private key | On the workstation, as now | Nobody else |
| Relay's SSH host key | On the VM | The AD client's `known_hosts`; the pairing script refreshes the copy, from the key the human checked |

**Fixes to the script (P6):**

- It fails as it stands: `sed -i` on `/root/.ssh/authorized_keys`, which
  doesn't exist yet, under `set -e`. Before it:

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
whose host key the human checked, and **refuses it** unless all of these hold:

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

### 6. The disk guard, and the fingerprint on the console

The same as the AlmaLinux plan's items 6 (P1) and 7 (P2).

- In `partman/early_command`, with the same override, `ozo.guard=any-vm`.
  Every line needs `; \` and none may hold `*`, `?` or `[`: the AlmaLinux plan's
  test is written to that rule. **To check:** that the installer's kernel
  fills in `/sys/class/dmi/id`.
- `late_command` writes the unit with `echo`. Debian makes its host keys while
  it installs `openssh-server`, so the unit only has to come before the login
  screen.

### 7. Tests (OZO-Lab `Tests/Linux/Debian`)

ShellCheck on `Builds/Debian/*.sh`; a rule that every `/ozo/` file
`late_command` copies exists in `Builds/Debian`, with a case; a rule that no
`*.pub` file and no `ssh-ed25519 AAAA` text is in `Builds`, with a case; a
pinned `/etc/hosts` line; and the guard's cases from the AlmaLinux plan (P1).

For the relay script (Bats, with stub commands):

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
2. **Should every public lab build run the SMTP relay, or only when it's
   asked for?** Recommended (PaulBlart and Linny): **only when asked for.** It
   serves one software project's live tests; everyone else would get three open
   mail ports, a root service and a password they don't know about. The
   simplest way to ask is `ozo-lab-pair.sh --relay`, which copies the setup
   script from the Orchestrator repository and runs it. Then the first-boot
   unit and the `/ozo/` files go away, and so does the customizer's work for
   them. The cost: one option to remember after a reinstall.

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
   - an install without `ozo.guard=any-vm` stops at the partitioner;
   - the console shows the host key's fingerprint;
   - if the relay is wanted: `ozo-lab-firstboot` succeeded; ports 2525, 2526
     and 587 listen, open to 172.16.1.0/24 only; no `ca.key` is left on the
     VM; and after the import, the AD client trusts one lab CA, the new one;
   - the pairing script, then `ssh root@ozo-lab-alma10 true` from this VM with
     no prompt.

## Who does what

Linny: preseed, relay files, checker. PaulBlart: items 4 to 6 first. Contesta:
audit and official run. Pshelly: the CA import step in OZO-PowerShell-Module's
live tests. Commela: item 8. The human: the decisions, the reinstall and the
fingerprint.
