# OZO Lab Customize ISOs Change Log

|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-09|1.0.0|Initial release. Replaces `ozo-ad-lab-customize-isos` 1.0.1, and also builds `OZO-Linux-Lab-AlmaLinux.iso` and `OZO-Linux-Lab-Debian.iso` for the Linux lab. With neither `-AD` nor `-Linux`, or with both, it builds all four ISOs; `-AD` alone builds the two Windows ISOs that the earlier script built.|
|2026-Dec-09|1.0.0|Added: `-PublicKeyPath` adds an SSH public key for root to the Linux ISOs.|
|2026-Dec-09|1.0.0|Changed from the earlier script: the Windows ISOs are named `OZO-AD-Lab-Windows-Client.iso` and `OZO-AD-Lab-Windows-Server.iso`, and are built from `Builds\Windows Client` and `Builds\Windows Server`. A lab folder that has only the earlier names, `Builds\Client` and `Builds\Server`, still works.|
|2026-Dec-09|1.0.0|Changed from the earlier script: the lab folder parameter is `-LabPath`; `-OZOADLabDir` and `-OZOLabDir` still work. The default is `C:\ozo-lab`, or `C:\ozo-ad-lab` if only that folder exists.|
|2026-Dec-09|1.0.0|Changed from the earlier script: `-WhatIf` and `-Confirm` work. The exit code is 1 when an ISO that doesn't exist yet can't be built, and 0 otherwise. An ISO that already exists is skipped. A failure is logged as an error. The evaluation ISOs are mounted in the lab's `Mount` folder instead of to drive letters, and are always dismounted.|
|2026-Dec-09|1.0.0|Fixed from the earlier script: a failed `oscdimg` run is reported, paths with spaces or brackets work, and a run that fails no longer leaves an ISO that the next run skips.|
|2026-Dec-09|1.0.0|Security: `Builds` is only read, through a staging folder that only administrators can change, and junctions and symbolic links are refused. The ISOs are saved in the *Downloads* folder of the account signed in to the desktop, with their own permissions.|
|2026-Dec-09|1.0.0|Requires the OZOLogger 1.1.0 module, and no longer the OZO module.|
