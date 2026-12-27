# Security policy

## Supported versions
Only the latest release of `ozo-lab-customize-isos` gets security fixes.

## Reporting a vulnerability
Please report security problems privately, not in a public issue:

- **Preferred:** use GitHub's private vulnerability reporting: on this repository's **Security** tab, select **Report a vulnerability**.
- **Or by email:** alievertz@onezeroone.dev.

Say which version you used, what you found and how to reproduce it. This is a one-person project maintained in spare time: reports are read and answered as soon as possible, but there's no guaranteed response time, and fixes come with no warranty (see [License](README.md#license)).

## Attacks from accounts on the same computer
On the computer that runs the lab's scripts, an attack from another account counts as a vulnerability when it works every time, with only a standard user's rights, through a path that such an account controls by default (for example, a folder it's allowed to create). It isn't treated as a vulnerability if it depends on winning a race, on the right to create symbolic links (or Developer Mode), or on code already running as an administrator or as the operator. Finding out whether a file exists, or stalling or failing a run, isn't treated as one either. The operator is the person who runs the lab's scripts; that includes their everyday account once it's in the Hyper-V Administrators group, which is close to full administrator access.

One case that meets this test is known and accepted: a lab folder from earlier versions, `C:\ozo-ad-lab`, which other accounts can change (see [Risks accepted by design](#risks-accepted-by-design)). The [threat model](agents-documentation/THREAT-MODEL.md) gives the details, and what else is in and out of scope. If you aren't sure whether something counts, report it.

## Risks accepted by design
The ISOs this script builds are for a disposable test lab. Some of what they do would be unsafe anywhere else, and it's deliberate. Reports about these alone aren't treated as vulnerabilities:

- **The custom ISOs erase the first disk without asking,** the Linux ones after a 60-second countdown. Boot them only in the lab VMs, never on a physical computer.
- **The lab's passwords are published on purpose,** and the ISOs carry them. Keep the lab on its own disposable network: never connect its switch to your local network (LAN) or expose it with port forwarding, and never reuse these passwords or the lab VMs for anything real.
- **The lab network isn't fully isolated: lab VMs can reach your LAN** through network address translation (NAT), with the host's IP address. So treat them as untrusted, and don't rely on the host's address to protect anything on your LAN.
- **Windows Firewall is off and Remote Desktop is on** in both Active Directory lab VMs.
- **A lab folder that other accounts can change is used, with a warning.** In a `C:\ozo-ad-lab` folder from earlier versions, any account that can sign in to the computer can change the answer files and build scripts that go into the ISOs. It can also change `Mount`, so it could replace `Mount` with a link during a build and redirect the script's elevated writes. The script warns about both and keeps building. To remove both risks, run `ozo-lab-implement-prerequisites -Customization` and build from the new `C:\ozo-lab`.
- **Any Hyper-V VM on the computer can read the custom ISOs.** Each ISO gives read access to Hyper-V's virtual machines, so a VM can start from an ISO rebuilt after it was attached. The ISOs hold only the lab's published passwords and, at most, the SSH public key you chose to add, never a private key; no VM can change them.

A way around one of these safeguards is still worth reporting: for example, a public key file that puts anything but its keys into an ISO, a Linux installer ISO that the script accepts though it isn't the exact version it expects, or a way for another account to redirect the script's elevated writes when only administrators and the operator can change the lab folder, within the [limits on attacks from the same computer](#attacks-from-accounts-on-the-same-computer). So is a script run that, with no attack at all, changes or deletes a file it didn't create.
