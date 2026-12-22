# ozo-lab-customize-isos: AlmaLinux hands-off, plan 1

Status: **Draft** 2026-12-09. Not approved, except item 6 (the guard), which is built; STATUS.md step 5.

**Earlier status: Draft, not approved, except item 6 (the guard), which is built**
(Linny, 2026-12-09; revised the same day, when the lab files moved to OZO-Lab,
after PaulBlart's review (P1, P2 and P7 here, P3 and P6 in the Debian plan),
and after the human's answers in the linux-isos plan). It changes
`Builds/AlmaLinux/ozo-linux-lab-almalinux-10-vm.cfg` in OZO-Lab. The ISO it's
built into is `ozo-lab-customize-isos-linux-isos-plan-1.md`; the Debian half
is `ozo-lab-customize-isos-debian-hands-off-plan-1.md`.

## Goal

After a reinstall of `OZO Linux Lab AlmaLinux`, there's as little as possible
left to do.

**Rules (the human, 2026-12-09):** OZO-Lab is public. Lab names, addresses and
tools are welcome in it; secrets, private keys and the agents' public SSH key
are not. The VM is disposable: a broken one is reinstalled.

## What the installer can do

| # | Item | Installer | What's left by hand |
|---|---|---|---|
| 1 | `lorax` | Fully | Nothing |
| 2 | `/etc/hosts` | Fully | Nothing |
| 3 | Inter-VM key: make this VM's pair | Fully | See 4 |
| 4 | Inter-VM key: trust the other VM | **Not at all** | One workstation command |
| 5 | CirrOS image and nested-KVM test | Fully | Nothing |
| 6 | The guard: Hyper-V VMs only, and its message | **Done** | Nothing |
| 7 | The agents' SSH key | Fully, if the ISO was built with it (linux-isos plan, 3a: **done**) | Give the customizer the key file |
| - | Root's password change | **Not at all**, by design | The human, once: `ssh -t` if the ISO has a key, otherwise at the console |

Without a key on the ISO, adding one over password SSH and closing that again
is still the human's job; the command in 4 closes it.

## Required

All the `%post` lines go before the final `chage`.

### 1. `lorax`

Add `lorax` (for `mkksiso`) to `%packages`; it's in AppStream (**Verified**).
`wget` isn't needed, and `xorriso` is already there as a dependency.

### 2. `/etc/hosts`

```
# The lab VMs' names
cat >> /etc/hosts <<'EOF_HOSTS'
172.16.1.3  ozo-lab-alma10
172.16.1.4  ozo-lab-debian13
EOF_HOSTS
```

### 3. This VM's inter-VM key pair

```
# This VM's own key, for SSH to the lab's other VM; the other VM must be told to trust it
mkdir -p /root/.ssh
chmod 0700 /root/.ssh
ssh-keygen -q -t ed25519 -N '' -C 'root@ozo-lab-alma10 inter-VM' -f /root/.ssh/id_ed25519
restorecon -R /root/.ssh
```

Made on the VM, so nothing secret is published. **To check:** the SELinux
type is `ssh_home_t` after the first boot.

### 4. Closing password SSH, and trusting the other VM

The installer can't do the second: the other VM may not exist yet, and its key
could only be learned over an unauthenticated network, giving root to whoever
answered. The first waits until the human has added the key.

Instead, one idempotent workstation script, in the Orchestrator repository
(proposed `claude/labs/ozo-lab-pair.sh`), run over the agents' key. It goes in
this order, and nothing is sent to a VM before its host key is trusted (P2):

1. **Check the host key.**
   - **Without `--reinstalled`:** the key must match
     `~/.ssh/ozo-lab/known_hosts` (`StrictHostKeyChecking=yes`). A changed key
     on a VM that wasn't rebuilt stops the script.
   - **With `--reinstalled <host>`:** read the new ED25519 key with
     `ssh-keyscan`, replace that host's lines in `known_hosts` with it, and
     print its fingerprint. Every later connection is checked against it. It
     refuses to run without a terminal. The key **isn't compared with the VM's
     console first**. That's the human's answer to PaulBlart's P2 (2026-12-09):
     it's a private, disposable lab. The documentation may carry a short
     caution.
2. **Close password SSH on each VM, before any pairing** (P7). Rewrite the
   installer's drop-in (keys only), run `sshd -t`, and restart. Then confirm
   both: `sshd -T` says `permitrootlogin` `prohibit-password` or
   `without-password`, `passwordauthentication no` and
   `kbdinteractiveauthentication no`; and a login attempt with no key is
   refused without `password` in its list. A failure on one VM doesn't stop
   the other's, and later steps failing never undo it. Any failure: exit 1.
3. **Pair them.** Over those trusted connections, write each VM's public key
   into the other's `authorized_keys`, replacing the old line, and its host
   key into the other's `known_hosts`:

   ```
   restrict,from="172.16.1.4" ssh-ed25519 AAAA... root@ozo-lab-debian13 inter-VM
   ```

   `restrict` turns off forwarding and terminals (P7). `zfs receive`,
   rdiff-backup, rsync and `ssh <host> <command>` need neither. Add `pty`
   only if someone needs an interactive login between the VMs.
4. Set up the test relay's public parts (see the Debian plan).

`ozo-lab-sync.sh` can call it without `--reinstalled` when it's needed.

### 5. CirrOS and the nested-KVM test

```
# CirrOS, a tiny image for testing nested virtual machines, checked against its release's SHA-256
cirros=/var/lib/libvirt/images/cirros.qcow2
curl -fsSL -o "$cirros" https://github.com/cirros-dev/cirros/releases/download/0.6.3/cirros-0.6.3-x86_64-disk.img
echo "7d6355852aeb6dbcd191bcda7cd74f1536cfe5cbf8a10495a7283a8396e4b75b  $cirros" | sha256sum -c --quiet -
restorecon "$cirros"
```

The SHA-256 matches the file and the release's `SHA256SUMS` (**Verified**).
Then write `/usr/local/bin/ozo-lab-nested-kvm-test` (the script in
`ozo-linux-lab.md`) with a quoted here-document, mode 0755. It stays inline:
files in the ISO's initrd are gone by the time `%post` runs.

### 6. The guard: Hyper-V VMs only, and a message (done)

Built 2026-12-09 in OZO-Lab. `%pre` refuses the install, before anything is
written, unless the SMBIOS strings are exactly `Microsoft Corporation` and
`Virtual Machine` and `sda` is at least 70 GiB. There's **no override**: nested
test guests get Hyper-V's strings from QEMU (`-smbios type=1,...`), so the
shipped file is tested unchanged. It also refuses an ISO whose SSH key file is
damaged, or missing when the boot line has `ozo.rootkey=1`.

A refused install shows a plain message on console 9, brings that console to
the front, and waits for good, so it neither restarts nor shows Anaconda's
traceback. The results are in OZO-Lab's `KNOWLEDGE-ALMALINUX.md`.

It can't tell the lab VM from any other Hyper-V VM; the human accepts that.

### 7. Root's SSH key from the ISO (done)

See the linux-isos plan, 3a. Showing the VM's host key fingerprint on the login
screen, which this item used to be, is dropped: the human doesn't want a
console check first ("For the human", 4 and 5).

### 8. Tests (OZO-Lab `Tests/Linux/AlmaLinux`)

- Every file `%post` downloads, not only packages, needs a top-level
  `sha256sum -c` after it. Two cases: no check, and a check before the
  download. The old checker passes both.
- Pin the two `/etc/hosts` lines; a wrong address fails.
- ShellCheck the here-documents that become scripts; a broken one fails.
- **The guard (P1) and the key:** done (the `g14`-`g31` and `key` cases).
- **The pairing script** (Bats, with a stub `ssh`): a host key that changed
  without `--reinstalled` sends nothing and changes no file; password SSH is closed before any
  `authorized_keys` is written, and stays closed when pairing then fails; every
  line written has `restrict` and `from=`; `--reinstalled` with no terminal
  refuses.

### 9. Documentation (Commela)

The kickstart's header, and OZO-Lab's README for the Linux lab.

## Decisions for the human

None.

## Parity with Debian

Same: hosts lines, inter-VM key, the guard and its message, root's key from the
ISO, one pairing script. Deliberately different:
`lorax`, CirrOS and nested KVM are AlmaLinux only; the relay and the swap fix
(done) are Debian only. Debian's guard can check only that the key file is there:
its installer has no `ssh-keygen` yet, so a damaged key stops the install later,
in `late_command`.

## Verify

1. `pwsh -NoProfile -File .\Tests\Invoke-LinuxTests.ps1` in OZO-Lab exits 0.
2. A nested install, then at the next reinstall:
   - `rpm -q lorax`; `getent hosts ozo-lab-debian13`;
   - `/root/.ssh/id_ed25519` is 0600 and `ssh_home_t`;
   - `ozo-lab-nested-kvm-test` gets a lease and answers ping;
   - `ozo-lab-pair.sh --reinstalled`, then `sshd -T` shows key-only, and
     `ssh root@ozo-lab-debian13 true` works from this VM with no prompt, but
     `ssh -tt` gets no terminal.

## Who does what

Linny: kickstart, checker, pairing script. PaulBlart: items 3 and 4
first. Contesta: audit and official run. Commela: item 9. The human: the reinstall.
