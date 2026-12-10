# OZO AD Lab Customize ISOs Change Log

|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-09|1.1.0|Changed: the script reads the build folders under their new names, `Builds\Windows Client` and `Builds\Windows Server`. A lab folder that has only the earlier names, `Builds\Client` and `Builds\Server`, still works.|
|2026-Dec-07|1.1.0|Security: each custom ISO gets its final permissions (full control for the operator, Administrators and SYSTEM, nothing inherited) while it is still in the lab's `ISO` folder, and is then moved; nothing is set by path after the move. The script refuses to save an ISO in a *Downloads* folder that is, or sits below, a junction or symbolic link. The new ISO is unblocked before the move.|
|2026-Dec-07|1.1.0|Security: only Windows' own `explorer.exe` identifies the desktop account; if File Explorer runs as more than one account in this session, the script refuses to build, naming the accounts.|
|2026-Dec-07|1.1.0|Security: the script never writes, moves or deletes anything in `Builds`, which the operator can now edit without elevating. It copies the build folder into an administrators-only staging folder in `Mount` without following links, builds there and removes it at the end. A build folder that holds a junction or symbolic link is refused.|
|2026-Dec-07|1.1.0|Changed: the custom ISOs are saved in the *Downloads* folder of the account signed in to the desktop, not in the elevated account's.|
|2026-Dec-07|1.1.0|Added: a warning when accounts other than administrators and the operator can change the lab folder, as they can an older `C:\ozo-ad-lab`.|
|2026-Dec-07|1.1.0|Changed: each evaluation ISO is mounted without a drive letter, at a folder in the lab's `Mount` folder (for example `C:\ozo-lab\Mount\microsoft-windows-client-evaluation`), instead of to a drive letter, so it no longer appears in File Explorer, where an open window could keep it from being dismounted. The mount point is always removed, even after a failure. A mount point or mounted evaluation ISO left by an interrupted earlier run is cleaned up first.|
|2026-Dec-07|1.1.0|Changed: the lab's `Mount` folder must exist; if it's missing, the script says so and builds nothing. `ozo-lab-implement-prerequisites -Customization` creates it.|
|2026-Dec-07|1.1.0|Changed: a failed dismount message now gives the error and says to close any window using the ISO's files and run the script again.|
|2026-Dec-05|1.1.0|Changed: the default lab folder is `C:\ozo-lab`, which `ozo-lab-implement-prerequisites -Customization` creates. If only the earlier `C:\ozo-ad-lab` exists, the script uses it. A folder given with `-OZOADLabDir` is used exactly. New alias: `-OZOLabDir`.|
|2026-Dec-05|1.1.0|Fixed: `-WhatIf` and `-Confirm` now work; before, `-WhatIf` still built the ISOs.|
|2026-Dec-05|1.1.0|Fixed: oscdimg's paths are quoted, so a lab folder with spaces works, and a failed oscdimg run is reported instead of being treated as success.|
|2026-Dec-05|1.1.0|Fixed: the evaluation ISO is dismounted after any failure; before, a failure could leave it mounted.|
|2026-Dec-05|1.1.0|Fixed: the script no longer adds a second Windows image to an `install.wim` left in the build folder by an earlier run; it stops and asks you to remove the file.|
|2026-Dec-05|1.1.0|Changed: the script exits with 1 when an ISO that doesn't exist yet can't be built, and 0 otherwise; before, it always exited with 0.|
|2026-Dec-05|1.1.0|Changed: an ISO that already exists in your Downloads folder or the lab's ISO folder is reported as skipped, and doesn't change the exit code, so running the script again after a successful run exits with 0.|
|2026-Dec-05|1.1.0|Fixed: when the custom ISO can't be unblocked after the move to your Downloads folder, the script reports an unblock failure; before, it reported a failed move, though the move had worked.|
|2026-Dec-05|1.1.0|Changed: running the script again unblocks a custom ISO it finds in your Downloads folder before skipping it; if the unblock fails, the script reports it and exits with 1 instead of skipping the ISO.|
|2026-Dec-05|1.1.0|Fixed: paths that contain `[` or `]`, such as a lab folder or user profile whose name includes them, now work; before, the script read the brackets as wildcards, so it reported `oscdimg.exe`, the evaluation ISO or the build folder as missing, or failed to move the custom ISO.|
|2026-Dec-05|1.1.0|Fixed: the help message for `-OZOADLabDir` (alias `-OZOLabDir`) now describes the lab folder, matching the parameter's help.|
|2026-Dec-05|1.1.0|Changed: the script requires the OZOLogger 1.1.0 module, and no longer requires the OZO module, which it didn't use. The script's author address is now `alievertz@onezeroone.dev`.|
|2026-Sep-20|1.0.1|Minor bugfix.|
|2026-Sep-20|1.0.0|Initial release.|
|2025-Mar-03|0.1.0|Testing release.|
