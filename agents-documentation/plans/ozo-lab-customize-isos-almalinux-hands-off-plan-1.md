# ozo-lab-customize-isos: AlmaLinux hands-off, plan 1

**Status: Draft, not approved** (Linny, 2026-12-09; revised the same day, when
the lab files moved to OZO-Lab, and after PaulBlart's review: P1, P2 and P7
here, P3 and P6 in the Debian plan). Nothing here is implemented. It changes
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
| 6 | The disk guard: Hyper-V VMs only, and its message | Fully | Nothing |
| 7 | The SSH host key's fingerprint on the console | Fully | The human compares it, in 4 |
| - | Root's password change | **Not at all**, by design | The human, at the console |
| - | Adding the agents' key over password SSH, and closing it | **Not at all**, by decision | The human adds it; the command in 4 closes it |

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
     `ssh-keyscan`, and ask for the first 12 characters after `SHA256:` on
     that VM's console (item 7). It doesn't show the key it received, so
     nobody can just answer yes. 12 characters are 72 bits, too many to forge.
   - **A match** replaces that host's lines in `known_hosts`, and every later
     connection is checked against them. **No match:** stop, change nothing,
     exit 1, and say that password SSH may still be open on that VM: turn it
     off at the console, or turn the VM off.
   - So **a person runs `--reinstalled`**. It refuses to run without a
     terminal.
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

The human's own first password login, to add the agents' key, has the same
risk. Compare the fingerprint `ssh` shows with the console before saying yes.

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

### 6. The disk guard: Hyper-V VMs only, and a message

**Hyper-V VMs only (P1).** The guard tests only the disk's size, so an ISO
booted on an ordinary PC would pass it and erase the PC. Before the size test:

```
vendor=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null) || vendor=
product=$(cat /sys/class/dmi/id/product_name 2>/dev/null) || product=
if test "$vendor" = "Microsoft Corporation" && test "$product" = "Virtual Machine"; then
    hyperv=yes
elif echo " $(cat /proc/cmdline) " | grep -qF ' ozo.guard=any-vm '; then
    hyperv=override
else
    hyperv=no
fi
```

`no` stops, as a small disk does. Those are the lab VMs' values (**Verified**
on `ozo-lab-alma10`). A Microsoft Surface has the same vendor but another
product, so it's refused.

- **Override for nested KVM tests:** `ozo.guard=any-vm`, typed on the boot
  line or given with `virt-install --extra-args`. It skips only this test,
  never the disk size. The ISO's menu never holds it.
- **What it can't do:** tell the lab VM from any other Hyper-V VM. The menu
  entry, the Enter key and the disk size still matter.

**A message.** On 2026-12-09 the guard stopped a nested install before anything
was written, but the operator saw only a Python traceback ending in
`pyanaconda.errors.ScriptError`. The guard's message appeared nowhere on the
screen. Print it to the console as well, and wait, so it can be read:

```
    echo "ozo-disk-guard: ..." > /dev/console
    sleep 60
```

**To check:** which device shows on Hyper-V's console behind Anaconda's tmux
screen (`/dev/console` or `/dev/tty1`).

### 7. The SSH host key's fingerprint on the console (P2)

The pairing script needs it. A oneshot unit, `ozo-lab-console.service`, runs
at each boot after `sshd-keygen.target` and before `getty.target`:

```
echo "SSH host key: $(ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub | cut -d' ' -f2)" > /etc/issue.d/ozo-lab.issue
```

The login screen then shows it. **Verified** on both systems' nested guests
(2026-12-09): `/etc/issue.d` shows on AlmaLinux 10.3, and `/run/issue.d` on
Debian 13. **`/run/issue.d` doesn't show on AlmaLinux** (`/etc/issue` is a
file there), so use `/etc/issue.d` on both. **To check:** the unit itself,
and `/etc/issue.d` on Debian.

### 8. Tests (OZO-Lab `Tests/Linux/AlmaLinux`)

- Every file `%post` downloads, not only packages, needs a top-level
  `sha256sum -c` after it. Two cases: no check, and a check before the
  download. The old checker passes both.
- Pin the two `/etc/hosts` lines; a wrong address fails.
- ShellCheck the here-documents that become scripts; a broken one fails.
- **The guard (P1),** run in the checker's sandbox against a fake `/sys` and a
  fake `/proc/cmdline`, each with a big enough disk. It must **pass** Hyper-V,
  and **refuse**: `QEMU`; `Microsoft Corporation` with a Surface's product;
  `Virtual Machine` from another vendor; and both files missing. The override
  passes `QEMU`, but not with a 10 GiB disk; `ozo.guard=any-vmx` passes
  nothing. Self-test: a copy with the Hyper-V test removed, and one with its
  result ignored, both fail. The sandbox must learn `/sys/class/dmi`,
  `/proc/cmdline`, `sleep` and writing to the console.
- **The pairing script** (Bats, with a stub `ssh`): a wrong fingerprint sends
  nothing and changes no file; password SSH is closed before any
  `authorized_keys` is written, and stays closed when pairing then fails; every
  line written has `restrict` and `from=`; `--reinstalled` with no terminal
  refuses.

### 9. Documentation (Commela)

The kickstart's header, and OZO-Lab's README for the Linux lab.

## Decisions for the human

None.

## Parity with Debian

Same: hosts lines, inter-VM key, the Hyper-V test in the guard, the
fingerprint on the console, one pairing script. Deliberately different:
`lorax`, CirrOS and nested KVM are AlmaLinux only; the relay and the swap fix
(done) are Debian only. Debian's guard already shows its reason on the log
console.

## Verify

1. `pwsh -NoProfile -File .\Tests\Invoke-LinuxTests.ps1` in OZO-Lab exits 0.
2. A nested install, then at the next reinstall:
   - `rpm -q lorax`; `getent hosts ozo-lab-debian13`;
   - `/root/.ssh/id_ed25519` is 0600 and `ssh_home_t`;
   - `ozo-lab-nested-kvm-test` gets a lease and answers ping;
   - the same install **without** `ozo.guard=any-vm` stops before the disk is
     touched;
   - the console's fingerprint equals `ssh-keygen -lf` on the VM;
   - `ozo-lab-pair.sh --reinstalled` refuses a wrong fingerprint; with the
     right one, `sshd -T` shows key-only, and
     `ssh root@ozo-lab-debian13 true` works from this VM with no prompt, but
     `ssh -tt` gets no terminal.

## Who does what

Linny: kickstart, checker, pairing script. PaulBlart: items 3, 4, 6 and 7
first. Contesta: audit and official run. Commela: item 9. The human: the reinstall.
