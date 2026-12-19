# Security policy

## Supported versions
Only the latest release of `ozo-lab-customize-isos` gets security fixes.

## Reporting a vulnerability
Please report security problems privately, not in a public issue:

- **Preferred:** use GitHub's private vulnerability reporting: on this repository's **Security** tab, select **Report a vulnerability**.
- **Or by email:** alievertz@onezeroone.dev.

Say which version you used, what you found and how to reproduce it. This is a one-person project maintained in spare time: reports are read and answered as soon as possible, but there's no guaranteed response time, and fixes come with no warranty (see [License](README.md#license)).

## Risks accepted by design
The ISOs this script builds are for a disposable test lab. Some of what they do would be unsafe anywhere else, and it's deliberate. Reports about these alone aren't treated as vulnerabilities:

- **The custom ISOs erase the first disk without asking,** the Linux ones after a 60-second countdown. Boot them only in the lab VMs, never on a physical computer.
- **The lab's passwords are published on purpose,** and the ISOs carry them. Keep the lab on its own disposable network: never connect its switch to your local network (LAN) or expose it with port forwarding, and never reuse these passwords or the lab VMs for anything real.
- **The lab network isn't fully isolated: lab VMs can reach your LAN** through network address translation (NAT), with the host's IP address. So treat them as untrusted, and don't rely on the host's address to protect anything on your LAN.
- **Windows Firewall is off and Remote Desktop is on** in both Active Directory lab VMs.
- **A `Mount` folder that other accounts can change is used, with a warning.** In a `C:\ozo-ad-lab` folder from earlier versions, any account that can sign in to the computer can change `Mount`, so it could replace `Mount` with a link during a build and redirect the script's elevated writes. The script warns and keeps building. To remove the risk, run `ozo-lab-implement-prerequisites -Customization` and build from the new `C:\ozo-lab`.
- **Any Hyper-V VM on the computer can read the custom ISOs.** Each ISO gives read access to Hyper-V's virtual machines, so a VM can start from an ISO rebuilt after it was attached. The ISOs hold only the lab's published passwords and, at most, the SSH public key you chose to add, never a private key; no VM can change them.

A way around one of these safeguards is still worth reporting: for example, a script run that changes or deletes a file it didn't create.
