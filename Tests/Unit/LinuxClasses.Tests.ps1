# Unit tests of the classes OzoISOBase, OzoISOPatch, OzoPublicKey and OzoLinuxISO on their own; the tests of whole runs of the script are in CustomizeISOs.Tests.ps1
BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestISO.ps1")
    # Import the OZOLogger, OZO and OZOFiles modules at the exact versions the script requires, from their repositories' tags; the classes call their functions
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    # Load the classes from a copy of the script without its #Requires lines and its main part, so nothing, not even a mutant of the script, can start a real run here, where nothing is mocked
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1")).ProviderPath
    $Copy = Join-Path -Path $TestDrive -ChildPath "ozo-lab-customize-isos.ps1"
    $Text = Get-Content -LiteralPath $script:ScriptPath -Raw
    $Main = $Text.IndexOf("`n# MAIN")
    If ($Main -lt 0) { throw "The script no longer marks its main part as the tests expect; update the test copy." }
    Set-Content -LiteralPath $Copy -Value ($Text.Substring(0, $Main) -replace '(?m)^#Requires .*\r?$', '') -Encoding Ascii
    . $Copy
    # New-TestStream function; returns an expandable stream that holds an image
    Function New-TestStream {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only returns a stream in memory.')]
        Param ([Byte[]]$Image)
        $Stream = New-Object -TypeName System.IO.MemoryStream
        $Stream.Write($Image, 0, $Image.Length)
        , $Stream
    }
    $script:Menu = [System.Text.Encoding]::ASCII.GetBytes("new menu`n")
    $script:Archive = [Byte[]](1..200)
}

Describe "OzoISOBase" {
    Describe "Moving an ISO (PaulBlart F1)" {
        BeforeEach {
            # A folder with a space and wildcard characters
            $Root = Join-Path -Path $TestDrive -ChildPath ("move " + [Guid]::NewGuid().Guid.Substring(0, 8) + " [1]")
            ForEach ($Name in @("From", "To")) { $null = New-Item -ItemType Directory -Path (Join-Path -Path $Root -ChildPath $Name) }
            $From = Join-Path -Path $Root -ChildPath "From\lab.iso"
            $script:To = Join-Path -Path $Root -ChildPath "To\lab.iso"
            [System.IO.File]::WriteAllText($From, "iso")
            $ISO = [OzoISOBase]::new()
            # Leave out the unblock and the permissions, as for a kept ISO that an earlier run prepared
            $ISO.Prepared = $true
        }
        It "moves an ISO with <Method>" -ForEach @(@{ Method = "PublishISO" }, @{ Method = "MoveISO" }) {
            If ($Method -eq "PublishISO") { $ISO.PublishISO($From, $script:To) | Should -BeTrue } Else { $ISO.MoveISO($From, $script:To, "") | Should -BeTrue }
            [System.IO.File]::ReadAllText($script:To) | Should -Be "iso"
            [System.IO.File]::Exists($From) | Should -BeFalse
            $ISO.Published | Should -Be ($Method -eq "PublishISO")
            $ISO.Messages.Count | Should -Be 0
        }
        It "regression: <Method> never moves an ISO into, or replaces, <Case> that has its name" -ForEach @(
            ForEach ($Method in @("PublishISO", "MoveISO")) {
                @{ Method = $Method; Case = "a folder" }
                @{ Method = $Method; Case = "a junction" }
                @{ Method = $Method; Case = "a junction that leads nowhere" }
                @{ Method = $Method; Case = "a file" }
            }
        ) {
            # Outside that folder, because Windows PowerShell 5.1 reads a junction's target as a wildcard pattern
            $Elsewhere = Join-Path -Path $TestDrive -ChildPath ("elsewhere " + [Guid]::NewGuid().Guid.Substring(0, 8))
            $null = New-Item -ItemType Directory -Path $Elsewhere
            Switch ($Case) {
                "a folder" { $null = New-Item -ItemType Directory -Path $script:To }
                "a file" { [System.IO.File]::WriteAllText($script:To, "theirs") }
                Default { $null = New-Item -ItemType Junction -Path $script:To -Value $Elsewhere }
            }
            If ($Case -eq "a junction that leads nowhere") { [System.IO.Directory]::Delete($Elsewhere) }
            [String] $Message = "Failed to move the finished ISO from "
            If ($Method -eq "PublishISO") {
                $ISO.PublishISO($From, $script:To) | Should -BeFalse
            } Else {
                $ISO.MoveISO($From, $script:To, "") | Should -BeFalse
                $Message = "Failed to move the custom ISO from "
            }
            [System.IO.File]::ReadAllText($From) | Should -Be "iso"
            $ISO.Published | Should -BeFalse
            $ISO.Messages.Count | Should -Be 1
            $ISO.Messages[0] | Should -BeLike ($Message + "*\From\lab.iso to *\To\lab.iso with error *")
            # Nothing reached the folder or the junction's target, and a file kept its content
            If ([System.IO.File]::Exists($script:To) -eq $true) { [System.IO.File]::ReadAllText($script:To) | Should -Be "theirs" }
            If ($Case -in @("a folder", "a junction")) { @([System.IO.Directory]::GetFileSystemEntries($script:To)).Count | Should -Be 0 }
            # Remove a junction, so Pester's clean-up never follows it
            If (([System.IO.File]::GetAttributes($script:To) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { [System.IO.Directory]::Delete($script:To) }
        }
    }
    Describe "A folder with an ISO's name" {
        It "says that <Case> isn't in the way" -ForEach @(@{ Case = "a file"; Exists = $true }, @{ Case = "nothing" ; Exists = $false }) {
            $Path = Join-Path -Path $TestDrive -ChildPath ("name " + [Guid]::NewGuid().Guid.Substring(0, 8) + " [1].iso")
            If ($Exists -eq $true) { [System.IO.File]::WriteAllText($Path, "iso") }
            $ISO = [OzoISOBase]::new()
            $ISO.TestISOName($Path) | Should -BeTrue
            $ISO.Messages.Count | Should -Be 0
        }
        It "refuses, and says why, when it can't check the name" {
            $ISO = [OzoISOBase]::new()
            # A null character makes the check itself fail, on both editions
            $ISO.TestISOName("C:\lab`0.iso") | Should -BeFalse
            $ISO.Messages.Count | Should -Be 1
            $ISO.Messages[0] | Should -Match "^Failed to check C:.*lab.*with error ."
        }
    }
    Describe "Writing an ISO to the disk" {
        # Whether Windows really wrote it can't be seen from here, so the calls are checked in the script's text
        It "regression: flushes a Linux ISO all the way to the disk after customizing it and before closing it" {
            $Text = Get-Content -LiteralPath $script:ScriptPath -Raw
            $Text | Should -Match '\$Patch\.Apply\(\$Definition,\$Menu,\$Archive\)\s+\$Target\.Flush\(\$true\)\s+\$Target\.Dispose\(\)'
        }
        It "regression: flushes a Windows ISO all the way to the disk, and only once oscdimg succeeded" {
            $Text = Get-Content -LiteralPath $script:ScriptPath -Raw
            $Text | Should -Match 'FlushFile\(\[String\]\$Path\) \{[^}]*\$Stream\.Flush\(\$true\)\s+\} Finally \{\s+\$Stream\.Dispose\(\)'
            $Text | Should -Match '\} Else \{\s+# oscdimg succeeded;[^\r\n]*\s+\[OzoISOBase\]::FlushFile\(\$ciop\)'
        }
        It "changes nothing in the file, and lets go of it" {
            $Path = Join-Path -Path $TestDrive -ChildPath "flush.iso"
            [System.IO.File]::WriteAllText($Path, "iso")
            [OzoISOBase]::FlushFile($Path)
            [System.IO.File]::ReadAllText($Path) | Should -Be "iso"
            [System.IO.File]::Delete($Path)
        }
        It "flushes a file that another program has open, as an antivirus scanner may" {
            $Path = Join-Path -Path $TestDrive -ChildPath "scanned.iso"
            [System.IO.File]::WriteAllText($Path, "iso")
            $Scanner = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
            Try {
                { [OzoISOBase]::FlushFile($Path) } | Should -Not -Throw
            } Finally {
                $Scanner.Dispose()
            }
        }
    }
    Describe "Shared functions (1.0.2)" {
        It "keeps no copy of a function that the OZO and OZOFiles modules provide, and calls the module's instead" {
            $Text = Get-Content -LiteralPath $script:ScriptPath -Raw
            ForEach ($Old in @("GetDesktopSids", "GetDownloadsDirectory", "GetAccountName", "TestSidFormat", "TestDownloadMark", "NewAdminOnlySecurity", "NewDirectoryWithSecurity", "TestAdminOnlyAcl")) { $Text | Should -Not -Match ("\b" + $Old + "\(") }
            ForEach ($New in @("Get-OZODesktopUserSid", "Get-OZOUserDownloadsPath", "Resolve-OZOAccountName", "Test-OZOZoneIdentifier", "New-OZOAdminOnlyDirectorySecurity", "New-OZODirectoryWithSecurity", "Test-OZOAdminOnlyAcl", "Get-OZOAclWriter", "Get-OZOReparsePoint")) { $Text | Should -Match ("\b" + $New + "\b") }
        }
        It "says whether <Case> is a reparse point: <Expected>" -ForEach @(
            @{ Case = "a folder"; Kind = "Folder"; Expected = $false }
            @{ Case = "a junction"; Kind = "Junction"; Expected = $true }
            @{ Case = "a junction whose target is gone"; Kind = "Dangling"; Expected = $true }
        ) {
            $Path = Join-Path -Path $TestDrive -ChildPath ("item " + [Guid]::NewGuid().Guid.Substring(0, 8) + " [1]")
            $Target = Join-Path -Path $TestDrive -ChildPath ("target " + [Guid]::NewGuid().Guid.Substring(0, 8))
            $null = New-Item -ItemType Directory -Path $Target
            If ($Kind -eq "Folder") { $null = New-Item -ItemType Directory -Path $Path } Else { $null = New-Item -ItemType Junction -Path $Path -Value $Target }
            If ($Kind -eq "Dangling") { [System.IO.Directory]::Delete($Target) }
            Try {
                [OzoISOBase]::TestReparsePoint($Path) | Should -Be $Expected
            } Finally {
                [System.IO.Directory]::Delete($Path)
            }
        }
        It "throws, rather than say no, when the item doesn't exist" {
            { [OzoISOBase]::TestReparsePoint((Join-Path -Path $TestDrive -ChildPath "missing")) } | Should -Throw
        }
        It "finds the first link in a folder, or the folder itself, never entering a link, and returns an empty string when there is none" {
            $Root = Join-Path -Path $TestDrive -ChildPath ("find " + [Guid]::NewGuid().Guid.Substring(0, 8))
            $null = New-Item -ItemType Directory -Path (Join-Path -Path $Root -ChildPath "a\b")
            [OzoISOBase]::FindReparsePoint($Root) | Should -BeExactly ""
            $Link = Join-Path -Path $Root -ChildPath "a\b\link"
            $null = New-Item -ItemType Junction -Path $Link -Value $TestDrive
            Try {
                [OzoISOBase]::FindReparsePoint($Root) | Should -BeExactly $Link
                [OzoISOBase]::FindReparsePoint($Link) | Should -BeExactly $Link
            } Finally {
                [System.IO.Directory]::Delete($Link)
            }
        }
        It "returns the SIDs of the accounts that can change an item, a non-admin owner included, but not Administrators or SYSTEM" {
            Mock -CommandName Get-Acl -MockWith {
                $Security = New-Object -TypeName System.Security.AccessControl.DirectorySecurity
                $Security.SetSecurityDescriptorSddlForm("O:S-1-5-21-1111111111-2222222222-3333333333-1001D:P(A;;FA;;;BA)(A;;FA;;;SY)(A;;0x2;;;BU)(A;;FR;;;WD)")
                $Security
            }
            @([OzoISOBase]::GetWriterSids("C:\any")) | Should -Be @("S-1-5-32-545", "S-1-5-21-1111111111-2222222222-3333333333-1001")
        }
        It "throws when an item's permissions can't be read" {
            Mock -CommandName Get-Acl -MockWith { Write-Error -Message "Injected ACL failure" -ErrorAction Stop }
            { [OzoISOBase]::GetWriterSids("C:\any") } | Should -Throw -ExpectedMessage "*Injected ACL failure*"
        }
    }
}

Describe "OzoISOPatch" {
    It "replaces both copies of the menu, points the file at the archive in both trees, sets both sizes and changes nothing else" {
        $Image = New-OZOTestISO
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        $Patch.Apply((New-OZOTestDefinition -Image $Image), $script:Menu, $script:Archive)
        $Result = $Stream.ToArray()
        $Result.Length | Should -Be (41 * 2048)
        # Work out, from the standard, every byte that should differ
        $Expected = New-Object -TypeName Byte[] -ArgumentList (41 * 2048)
        [Array]::Copy($Image, $Expected, $Image.Length)
        [Array]::Copy($script:Archive, 0, $Expected, 40 * 2048, 200)
        ForEach ($At in @((27 * 2048), (30 * 2048 + 100))) {
            For ($I = 0; $I -lt 270; $I++) { $Expected[$At + $I] = 10 }
            [Array]::Copy($script:Menu, 0, $Expected, $At, $script:Menu.Length)
        }
        ForEach ($At in @(16, 18)) { $Expected[$At * 2048 + 80] = 41; $Expected[$At * 2048 + 87] = 41 }
        # In the folder deep, the file's record follows the two 34-byte records of the folder and its parent
        ForEach ($At in @(32, 33)) { $Expected[$At * 2048 + 70] = 40; $Expected[$At * 2048 + 77] = 40; $Expected[$At * 2048 + 78] = 200; $Expected[$At * 2048 + 85] = 200 }
        $Different = @(For ($I = 0; $I -lt $Result.Length; $I++) { If ($Result[$I] -ne $Expected[$I]) { $I } })
        $Different | Should -BeNullOrEmpty
        # Pinned, so PowerShell 7 and Windows PowerShell 5.1 are known to write the same bytes
        Get-OZOTestHash -Bytes $Result | Should -Be "4d79888c3a333e22df3f3bd68fa38cc54817bc6f6bad400270b1d7d4caaf7483"
        { $Patch.Verify((New-OZOTestDefinition -Image $Image), $script:Menu, $script:Archive) } | Should -Not -Throw
    }
    It "adds no padding when the archive fills whole sectors" {
        $Image = New-OZOTestISO
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        $Archive = New-Object -TypeName Byte[] -ArgumentList 2048
        $Patch.Apply((New-OZOTestDefinition -Image $Image), $script:Menu, $Archive)
        $Stream.Length | Should -Be (41 * 2048)
        { $Patch.Verify((New-OZOTestDefinition -Image $Image), $script:Menu, $Archive) } | Should -Not -Throw
    }
    It "refuses <Case>, and writes nothing" -ForEach @(
        @{ Case = "an ISO with no Joliet tree"; ISO = @{ Defect = "NoJoliet" }; Count = 2; Message = "*primary and a Joliet*" }
        @{ Case = "an ISO without the menu"; ISO = @{ Defect = "NoMenu" }; Count = 2; Message = "*doesn't have BOOT/MENU.CFG;1*" }
        @{ Case = "an ISO that lists the menu twice"; ISO = @{ Defect = "TwoMenus" }; Count = 2; Message = "*lists BOOT/MENU.CFG;1 twice*" }
        @{ Case = "an ISO whose trees disagree"; ISO = @{ Defect = "Disagree" }; Count = 2; Message = "*disagree about boot/deep/unused.h*" }
        @{ Case = "a file that isn't an ISO"; ISO = @{ Defect = "NoTerminator" }; Count = 2; Message = "*isn't an ISO*" }
        @{ Case = "a damaged folder"; ISO = @{ Defect = "BadRecord" }; Count = 2; Message = "*is damaged*" }
        @{ Case = "fewer copies of the menu than expected"; ISO = @{ HiddenMenu = $false }; Count = 2; Message = "*1 copies of its boot menu instead of 2*" }
        @{ Case = "more copies of the menu than expected"; ISO = @{}; Count = 1; Message = "*2 copies of its boot menu instead of 1*" }
        @{ Case = "a menu shorter than its replacement"; ISO = @{ Menu = "old menu" }; Count = 2; Message = "*longer than the one it replaces*" }
    ) {
        $Image = New-OZOTestISO @ISO
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        $Definition = New-OZOTestDefinition -Image $Image -MenuCount $Count
        { $Patch.Apply($Definition, $script:Menu, $script:Archive) } | Should -Throw -ExpectedMessage $Message
        Get-OZOTestHash -Bytes $Stream.ToArray() | Should -Be (Get-OZOTestHash -Bytes $Image)
    }
    It "refuses an ISO cut short to <Length> bytes, and writes nothing" -ForEach @(@{ Length = 81919 }, @{ Length = 79872 }, @{ Length = 45000 }, @{ Length = 34000 }, @{ Length = 100 }) {
        $Image = [Byte[]]((New-OZOTestISO) | Select-Object -First $Length)
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        { $Patch.Apply((New-OZOTestDefinition -Image $Image), $script:Menu, $script:Archive) } | Should -Throw -ExpectedMessage "*cut short*"
        $Stream.Length | Should -Be $Length
    }
    It "fails the check after <Case>" -ForEach @(
        @{ Case = "one other byte changed"; Offsets = @(63500); Message = "*unexpected place*" }
        @{ Case = "a byte of the archive changed"; Offsets = @(81925); Message = "*archive is wrong*" }
        @{ Case = "a byte of the menu in the directory changed"; Offsets = @(55298); Message = "*boot menu is wrong*" }
        @{ Case = "a byte of the hidden menu changed"; Offsets = @(61550); Message = "*boot menu is wrong*" }
        @{ Case = "the primary volume's size changed in one byte order"; Offsets = @(32848); Message = "*damaged*" }
        @{ Case = "the primary volume's size changed in both byte orders"; Offsets = @(32848, 32855); Message = "*wrong size*" }
        @{ Case = "the Joliet volume's size changed in both byte orders"; Offsets = @(36944, 36951); Message = "*wrong size*" }
        @{ Case = "the file's start changed in both byte orders in both trees"; Offsets = @(65606, 65613, 67654, 67661); Message = "*archive is wrong*" }
    ) {
        $Image = New-OZOTestISO
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        $Definition = New-OZOTestDefinition -Image $Image
        $Patch.Apply($Definition, $script:Menu, $script:Archive)
        ForEach ($Offset in $Offsets) {
            $Stream.Position = $Offset
            $Byte = $Stream.ReadByte()
            $Stream.Position = $Offset
            $Stream.WriteByte($Byte -bxor 1)
        }
        { $Patch.Verify($Definition, $script:Menu, $script:Archive) } | Should -Throw -ExpectedMessage $Message
    }
    It "fails the check when a sector is added at the end" {
        $Image = New-OZOTestISO
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        $Definition = New-OZOTestDefinition -Image $Image
        $Patch.Apply($Definition, $script:Menu, $script:Archive)
        $Stream.SetLength($Stream.Length + 2048)
        { $Patch.Verify($Definition, $script:Menu, $script:Archive) } | Should -Throw -ExpectedMessage "*wrong size*"
    }
    It "puts writes back correctly when they cross the blocks that it hashes (block size <_>)" -ForEach @(7, 270, 2047, 2049) {
        $Image = New-OZOTestISO
        $Stream = New-TestStream -Image $Image
        $Patch = [OzoISOPatch]::new($Stream)
        $Patch.Apply((New-OZOTestDefinition -Image $Image), $script:Menu, $script:Archive)
        $Patch.BlockSize = $_
        $Patch.GetOriginalHash() | Should -Be (Get-OZOTestHash -Bytes $Image)
    }
    It "finds every copy of a pattern, with blocks of <BlockSize> bytes: <Expected>" -ForEach @(
        @{ BlockSize = 4; Text = "xxabcdxx"; Expected = "2" }
        @{ BlockSize = 5; Text = "xxxabcd"; Expected = "3" }
        @{ BlockSize = 5; Text = "abcdabcdxabcd"; Expected = "0,4,9" }
        @{ BlockSize = 100; Text = "abcdabcdxabcd"; Expected = "0,4,9" }
        @{ BlockSize = 6; Text = "abcxabdabc"; Expected = "" }
        @{ BlockSize = 6; Text = "abc"; Expected = "" }
    ) {
        $Patch = [OzoISOPatch]::new((New-TestStream -Image ([System.Text.Encoding]::ASCII.GetBytes($Text))))
        $Patch.BlockSize = $BlockSize
        ($Patch.FindAll([System.Text.Encoding]::ASCII.GetBytes("abcd")) -join ",") | Should -Be $Expected
    }
    It "compares bytes, not text, when it searches: 0, 173 and 255 are ordinary" {
        $Patch = [OzoISOPatch]::new((New-TestStream -Image ([Byte[]]@(0, 173, 255, 65, 173, 255, 0))))
        ($Patch.FindAll([Byte[]]@(173, 255, 0)) -join ",") | Should -Be "4"
    }
    It "copies a stream and returns its SHA-256" {
        $Image = New-OZOTestISO
        $Target = New-Object -TypeName System.IO.MemoryStream
        [OzoISOPatch]::CopyWithHash((New-Object -TypeName System.IO.MemoryStream -ArgumentList (, $Image)), $Target) | Should -Be (Get-OZOTestHash -Bytes $Image)
        Get-OZOTestHash -Bytes $Target.ToArray() | Should -Be (Get-OZOTestHash -Bytes $Image)
    }
    It "writes a newc archive exactly, for a file <Over> bytes over a multiple of 4" -ForEach @(@{ Over = 0; Pad = 0 }, @{ Over = 1; Pad = 3 }, @{ Over = 2; Pad = 2 }, @{ Over = 3; Pad = 1 }) {
        $Data = [System.Text.Encoding]::ASCII.GetBytes("abcd" + ("x" * $Over))
        # Header, 13 fields: inode, mode, owner, group, links, time, size, 4 device numbers, name length, checksum; then the name, its zero, and padding to 4 bytes
        $Expected = "070701" + "00000001" + "000081A4" + "00000000" + "00000000" + "00000001" + "00000000" + "0000000" + (4 + $Over) + ("00000000" * 4) + "00000007" + "00000000" + "ks.cfg" + [Char]0 + ([String][Char]0 * 3) + "abcd" + ("x" * $Over) + ([String][Char]0 * $Pad)
        $Expected += "070701" + "00000002" + "00000000" + "00000000" + "00000000" + "00000001" + "00000000" + "00000000" + ("00000000" * 4) + "0000000B" + "00000000" + "TRAILER!!!" + [Char]0 + ([String][Char]0 * 3)
        $Actual = [OzoISOPatch]::NewArchive([Ordered]@{ "ks.cfg" = $Data })
        [System.Text.Encoding]::ASCII.GetString($Actual) | Should -BeExactly $Expected
    }
    It "archives a second file after the first" {
        $Text = [System.Text.Encoding]::ASCII.GetString([OzoISOPatch]::NewArchive([Ordered]@{ "preseed.cfg" = [Byte[]]@(65); "ozo-root-keys.cfg" = [Byte[]]@(66, 67) }))
        $Text | Should -Match '(?s)^07070100000001.*preseed\.cfg\x00+A\x00+07070100000002.*ozo-root-keys\.cfg\x00+BC\x00+07070100000003.*TRAILER!!!\x00+$'
        $Text.Length % 4 | Should -Be 0
    }
}

Describe "The table of Linux ISOs" {
    BeforeAll {
        $script:Definitions = [OzoLinuxISO]::GetDefinitions()
    }
    It "pins both source ISOs by SHA-256, and names the ISOs, the source files, the archive's entries and the build folders" {
        ($script:Definitions | ForEach-Object { $_.Label + "|" + $_.SourceName + "|" + $_.SHA256 + "|" + (@($_.Files.Keys) -join ",") + "|" + $_.MenuCount + "|" + $_.BuildFolder + "|" + $_.SourceTitle }) | Should -BeExactly @(
            "OZO-Linux-Lab-AlmaLinux|almalinux.iso|d842df0dca98a3bf79c84cfcce49505ba7a7f56f03dcb02639b8377410154f4d|ks.cfg|2|AlmaLinux|AlmaLinux-10.3-x86_64-boot.iso",
            "OZO-Linux-Lab-Debian|debian.iso|3770c7a54890f7574a68a8b402e553806a81d6bccfb379554caad3a9a857931e|preseed.cfg|1|Debian|debian-13.8.0-amd64-netinst.iso"
        )
    }
    It "replaces the boot menu that UEFI reads, in both directory trees" {
        ($script:Definitions | ForEach-Object { ($_.MenuPaths.Primary -join "/") + "|" + ($_.MenuPaths.Joliet -join "/") }) | Should -BeExactly @("EFI/BOOT/GRUB.CFG;1|EFI/BOOT/grub.cfg", "BOOT/GRUB/GRUB.CFG;1|boot/grub/grub.cfg")
    }
    It "points at the archive a file that neither UEFI nor BIOS reads" {
        ($script:Definitions | ForEach-Object { ($_.ArchivePaths.Primary -join "/") + "|" + ($_.ArchivePaths.Joliet -join "/") }) | Should -Be @("BOOT/GRUB2/I386_PC/CONFIG.H;1|boot/grub2/i386-pc/config.h", "ISOLINUX/WIN32_LO.INI;1|isolinux/win32-loader.ini")
    }
    It "writes the whole of <Label>'s boot menu, and nothing else, <Case>" -ForEach @(
        @{ Label = "AlmaLinux"; Index = 0; Case = "with no key"; HasKey = $false; Size = 1600; Lines = @(
            "set default=0",
            "set timeout_style=menu",
            "set timeout=60",
            "insmod efi_gop",
            "insmod efi_uga",
            "insmod all_video",
            "set gfxpayload=keep",
            "search --no-floppy --set=root -l 'AlmaLinux-10-3-x86_64-dvd'",
            "menuentry 'Erase disk and install OZO Linux Lab AlmaLinux (turn VM off to stop)' {",
            "`tlinuxefi /images/pxeboot/vmlinuz inst.stage2=hd:LABEL=AlmaLinux-10-3-x86_64-dvd inst.ks=file:/ks.cfg ip=172.16.1.3::172.16.1.1:255.255.255.0:::none nameserver=1.1.1.1 quiet",
            "`tinitrdefi /images/pxeboot/initrd.img /boot/grub2/i386-pc/config.h",
            "}",
            ""
        ) }
        @{ Label = "AlmaLinux"; Index = 0; Case = "with a key"; HasKey = $true; Size = 1600; Lines = @(
            "set default=0",
            "set timeout_style=menu",
            "set timeout=60",
            "insmod efi_gop",
            "insmod efi_uga",
            "insmod all_video",
            "set gfxpayload=keep",
            "search --no-floppy --set=root -l 'AlmaLinux-10-3-x86_64-dvd'",
            "menuentry 'Erase disk and install OZO Linux Lab AlmaLinux (turn VM off to stop)' {",
            "`tlinuxefi /images/pxeboot/vmlinuz inst.stage2=hd:LABEL=AlmaLinux-10-3-x86_64-dvd inst.ks=file:/ks.cfg ip=172.16.1.3::172.16.1.1:255.255.255.0:::none nameserver=1.1.1.1 ozo.rootkey=1 quiet",
            "`tinitrdefi /images/pxeboot/initrd.img /boot/grub2/i386-pc/config.h",
            "}",
            ""
        ) }
        @{ Label = "Debian"; Index = 1; Case = "with no key"; HasKey = $false; Size = 6115; Lines = @(
            "set default=0",
            "set timeout_style=menu",
            "set timeout=60",
            "insmod efi_gop",
            "insmod efi_uga",
            "insmod all_video",
            "set gfxpayload=keep",
            "menuentry 'Erase disk and install OZO Linux Lab Debian (turn VM off to stop)' {",
            "`tlinux /install.amd/vmlinuz priority=critical vga=788 --- quiet",
            "`tinitrd /install.amd/initrd.gz /isolinux/win32-loader.ini",
            "}",
            ""
        ) }
        @{ Label = "Debian"; Index = 1; Case = "with a key"; HasKey = $true; Size = 6115; Lines = @(
            "set default=0",
            "set timeout_style=menu",
            "set timeout=60",
            "insmod efi_gop",
            "insmod efi_uga",
            "insmod all_video",
            "set gfxpayload=keep",
            "menuentry 'Erase disk and install OZO Linux Lab Debian (turn VM off to stop)' {",
            "`tlinux /install.amd/vmlinuz priority=critical vga=788 ozo.rootkey=1 --- quiet",
            "`tinitrd /install.amd/initrd.gz /isolinux/win32-loader.ini",
            "}",
            ""
        ) }
    ) {
        # Compare every line, because the menu erases the disk and GRUB uses the last value it reads: a second timeout or default anywhere would undo the 60-second countdown
        $Text = [System.Text.Encoding]::ASCII.GetString([OzoLinuxISO]::GetMenu($script:Definitions[$Index], $HasKey))
        $Text | Should -BeExactly ($Lines -join "`n")
        # It fits where the distribution's menu is
        $Text.Length | Should -BeLessOrEqual $Size
    }
    It "finds AlmaLinux's files by the volume label in its own menu" {
        [System.Text.Encoding]::ASCII.GetString([OzoLinuxISO]::GetMenu($script:Definitions[0], $false)) | Should -MatchExactly "(?m)^search --no-floppy --set=root -l 'AlmaLinux-10-3-x86_64-dvd'$"
    }
    It "gives AlmaLinux's installer a static address and name server, <Case>, because OZO Lab NAT has no DHCP when the domain controller is off" -ForEach @(
        @{ Case = "with no key"; HasKey = $false }
        @{ Case = "with a key"; HasKey = $true }
    ) {
        [System.Text.Encoding]::ASCII.GetString([OzoLinuxISO]::GetMenu($script:Definitions[0], $HasKey)) | Should -MatchExactly "(?m)^\tlinuxefi /images/pxeboot/vmlinuz .* ip=172\.16\.1\.3::172\.16\.1\.1:255\.255\.255\.0:::none nameserver=1\.1\.1\.1( |$)"
    }
    It "gives AlmaLinux's installer the address, gateway, mask and name server of the kickstart's network line" {
        $Kickstart = Join-Path -Path (Split-Path -Path $script:ScriptPath -Parent) -ChildPath "..\OZO-Lab\Builds\AlmaLinux\ozo-linux-lab-almalinux-10-vm.cfg"
        # Determine if OZO-Lab isn't beside this repository
        If ((Test-Path -LiteralPath $Kickstart) -eq $false) { Set-ItResult -Skipped -Because "the OZO-Lab repository isn't beside this one"; return }
        $Network = @([System.IO.File]::ReadAllLines($Kickstart) | Where-Object { $_ -match "^network " })
        $Network.Count | Should -Be 1
        $Settings = @{}
        ForEach ($Name in @("ip","gateway","netmask","nameserver")) {
            $Network[0] -match ("--" + $Name + "=(\S+)") | Should -BeTrue -Because ("the network line sets --" + $Name)
            $Settings[$Name] = $Matches[1]
        }
        $Expected = " ip=" + $Settings.ip + "::" + $Settings.gateway + ":" + $Settings.netmask + ":::none nameserver=" + $Settings.nameserver + " "
        [System.Text.Encoding]::ASCII.GetString([OzoLinuxISO]::GetMenu($script:Definitions[0], $false)).Contains($Expected) | Should -BeTrue
    }
    It "uses build files that OZO-Lab has, in their folders, ready for the installers" {
        $Builds = Join-Path -Path (Split-Path -Path $script:ScriptPath -Parent) -ChildPath "..\OZO-Lab\Builds"
        # Determine if OZO-Lab isn't beside this repository
        If ((Test-Path -LiteralPath $Builds) -eq $false) { Set-ItResult -Skipped -Because "the OZO-Lab repository isn't beside this one"; return }
        ForEach ($Definition in $script:Definitions) {
            ForEach ($File in @($Definition.Files.Values)) {
                $Path = Join-Path -Path $Builds -ChildPath ($Definition.BuildFolder + "\" + $File)
                Test-Path -LiteralPath $Path -PathType Leaf | Should -BeTrue
                [System.IO.File]::ReadAllText($Path) | Should -Match "/ozo-root-keys\.cfg"
            }
        }
    }
}

Describe "OzoPublicKey" {
    BeforeAll {
        # Read-TestKey function; returns an OzoPublicKey for a file's text
        Function Read-TestKey {
            Param ([String]$Text)
            [OzoPublicKey]::new([System.Text.Encoding]::UTF8.GetBytes($Text))
        }
        # Get-NumberedKey function; returns an Ed25519 key line that differs for each number, with a comment
        Function Get-NumberedKey {
            Param ([Int32]$Number, [String]$Comment = " someone@example")
            New-OZOTestKey -Fields (, [Byte[]]@(1..32 | ForEach-Object { ($_ + $Number) % 256 })) -Comment $Comment
        }
        # Get-KeyLine function; returns the line that the ISO gets for a key line
        Function Get-KeyLine {
            Param ([String]$Line)
            ($Line -replace " [^ ]+$", "") + " ozo-lab-operator"
        }
    }
    It "accepts <Type> <Bits>, with its pinned fingerprint" -ForEach @(
        @{ Type = "ssh-ed25519"; Bits = 0; Fingerprint = "SHA256:YthoqqPw5H4RhXXx+9sqFPG+OqJfZziHaX63QZrI0kw" }
        @{ Type = "ecdsa-sha2-nistp256"; Bits = 0; Fingerprint = "SHA256:AZoLlZF2IgWAXPkUIvlIqA+SXvvxobKud44hiPNEqZ4" }
        @{ Type = "ecdsa-sha2-nistp384"; Bits = 0; Fingerprint = "SHA256:JpArWz7sZCoWD2stAk23mcjj57cVVt36wkLRiFW4k/Q" }
        @{ Type = "ecdsa-sha2-nistp521"; Bits = 0; Fingerprint = "SHA256:RyA5dKmeBsBn7per6QFFtXmX5djyAN+w6zOVgZRoyx8" }
        @{ Type = "ssh-rsa"; Bits = 3072; Fingerprint = "SHA256:bsU9M0Svy44RNoPMVQMgjWHtjLaLl65O923vIpZCyyU" }
        @{ Type = "ssh-rsa"; Bits = 16384; Fingerprint = "SHA256:pfwXh+R4ajO/uN5hGmdejjMOaGT8b34R8Y0GXG6NoQ8" }
    ) {
        $Line = New-OZOTestKey -Type $Type -Bits $Bits
        $Key = Read-TestKey -Text ($Line + "`n")
        $Key.Fingerprints | Should -Be @($Fingerprint)
        $Key.Warnings.Count | Should -Be 0
        [System.Text.Encoding]::ASCII.GetString($Key.GetBytes()) | Should -BeExactly (($Line -replace " someone@example$", "") + " ozo-lab-operator`n")
    }
    It "warns about an RSA key of 2048 bits, but accepts it" {
        $Key = Read-TestKey -Text (New-OZOTestKey -Type "ssh-rsa" -Bits 2048)
        $Key.Lines.Count | Should -Be 1
        $Key.Warnings | Should -BeLike "line 1 is an RSA key of 2048 bits*"
    }
    It "writes exactly one line per key, each with a newline, and no blank line, comment line or comment, from <Case>" -ForEach @(
        @{ Case = "a file with LF and a final newline"; Join = "`n"; End = "`n" }
        @{ Case = "a file with CRLF"; Join = "`r`n"; End = "`r`n" }
        @{ Case = "a file with CR alone"; Join = "`r"; End = "`r" }
        @{ Case = "a file with no final newline"; Join = "`n"; End = "" }
    ) {
        $First = New-OZOTestKey
        $Second = New-OZOTestKey -Type "ssh-rsa"
        $Text = (@("# a comment", $First, "", "  `t", $Second, "  # another") -join $Join) + $End
        $Expected = ((@($First, $Second) | ForEach-Object { ($_ -replace " someone@example$", "") + " ozo-lab-operator`n" }) -join "")
        $Key = Read-TestKey -Text $Text
        [System.Text.Encoding]::ASCII.GetString($Key.GetBytes()) | Should -BeExactly $Expected
    }
    It "accepts a file saved as <Case>" -ForEach @(
        @{ Case = "UTF-8 with a byte-order mark"; Encoding = [System.Text.UTF8Encoding]::new($true) }
        @{ Case = "UTF-16LE, as Windows PowerShell 5.1 writes"; Encoding = [System.Text.Encoding]::Unicode }
    ) {
        $Key = [OzoPublicKey]::new([Byte[]]($Encoding.GetPreamble() + $Encoding.GetBytes((New-OZOTestKey) + "`r`n")))
        $Key.Lines.Count | Should -Be 1
    }
    It "drops a comment that holds <Case>" -ForEach @(
        @{ Case = "%post"; Comment = " %post" }
        @{ Case = "quotes and a command"; Comment = " '; `$(reboot) `"" }
        @{ Case = "an escape character"; Comment = " " + [Char]27 + "[2J" }
        @{ Case = "another key"; Comment = " ssh-rsa AAAAB3Nz" }
        @{ Case = "accented letters"; Comment = " caf" + [Char]233 }
        @{ Case = "nothing"; Comment = "" }
    ) {
        $Key = Read-TestKey -Text (New-OZOTestKey -Comment $Comment)
        [System.Text.Encoding]::ASCII.GetString($Key.GetBytes()) | Should -BeExactly ((New-OZOTestKey -Comment "") + " ozo-lab-operator`n")
    }
    It "accepts 10 keys and refuses 11" {
        $Line = New-OZOTestKey
        (Read-TestKey -Text ((@($Line) * 10) -join "`n")).Lines.Count | Should -Be 10
        { Read-TestKey -Text ((@($Line) * 11) -join "`n") } | Should -Throw -ExpectedMessage "*more than 10 keys*"
    }
    It "keeps one file's keys as they are, a repeated key included, as before several files were allowed" {
        $Line = Get-NumberedKey -Number 1
        $Key = Read-TestKey -Text ((@($Line, $Line) -join "`n"))
        $Merged = [OzoPublicKey]::Merge(@($Key))
        [Object]::ReferenceEquals($Merged, $Key) | Should -BeTrue
        $Merged.Lines.Count | Should -Be 2
    }
    It "merges several files' keys in the order given, keeping each key once, whatever its comment, with its fingerprint" {
        $First = Read-TestKey -Text ((@((Get-NumberedKey -Number 1), (Get-NumberedKey -Number 2), (Get-NumberedKey -Number 1 -Comment " again")) -join "`n"))
        $Second = Read-TestKey -Text ((@((Get-NumberedKey -Number 2 -Comment " colleague@host"), (Get-NumberedKey -Number 3)) -join "`n"))
        $Merged = [OzoPublicKey]::Merge(@($First, $Second))
        [System.Text.Encoding]::ASCII.GetString($Merged.GetBytes()) | Should -BeExactly ((@(1, 2, 3) | ForEach-Object { (Get-KeyLine -Line (Get-NumberedKey -Number $_)) + "`n" }) -join "")
        $Merged.Fingerprints | Should -Be @($First.Fingerprints[0], $First.Fingerprints[1], $Second.Fingerprints[1])
        # Each file's own set is unchanged, and the warnings stay with each file
        $First.Lines.Count | Should -Be 3
        $Merged.Warnings.Count | Should -Be 0
    }
    It "merges the same file given twice into its keys, once each" {
        $Text = (@((Get-NumberedKey -Number 1), (New-OZOTestKey -Type "ssh-rsa")) -join "`n")
        $Merged = [OzoPublicKey]::Merge(@((Read-TestKey -Text $Text), (Read-TestKey -Text $Text)))
        $Merged.Lines | Should -Be @((Get-KeyLine -Line (Get-NumberedKey -Number 1)), (Get-KeyLine -Line (New-OZOTestKey -Type "ssh-rsa")))
    }
    It "accepts 10 different keys across files once repeats are dropped, and refuses 11, without showing any key" {
        $Six = Read-TestKey -Text ((1..6 | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
        $FourAndTwoAgain = Read-TestKey -Text ((@(5..10) | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
        ([OzoPublicKey]::Merge(@($Six, $FourAndTwoAgain))).Lines.Count | Should -Be 10
        $Five = Read-TestKey -Text ((7..11 | ForEach-Object { Get-NumberedKey -Number $_ }) -join "`n")
        $Failure = $null
        Try { $null = [OzoPublicKey]::Merge(@($Six, $Five)) } Catch { $Failure = $_.Exception.GetBaseException() }
        $Failure | Should -Not -BeNullOrEmpty
        $Failure.GetType().FullName | Should -Be "System.IO.InvalidDataException"
        $Failure.Message | Should -BeExactly "together they have 11 different keys, more than the 10 allowed"
    }
    It "accepts 16 KB and refuses one byte more" {
        $Text = (New-OZOTestKey) + "`n#"
        (Read-TestKey -Text ($Text + ("x" * (16384 - $Text.Length)))).Lines.Count | Should -Be 1
        { Read-TestKey -Text ($Text + ("x" * (16385 - $Text.Length))) } | Should -Throw -ExpectedMessage "*longer than 16 KB*"
    }
    It "refuses <Case>, naming the line but showing none of it" -ForEach @(
        @{ Case = "an empty file"; Build = { "" }; Message = "*no public key*" }
        @{ Case = "only comments"; Build = { "# MARKER`n`n" }; Message = "*no public key*" }
        @{ Case = "a private key"; Build = { "-----BEGIN OPENSSH PRIV" + "ATE KEY-----`nMARKER" }; Message = "line 1 starts a private key*" }
        @{ Case = "a PuTTY file"; Build = { "PuTTY-User-Key-File-3: MARKER" }; Message = "line 1 starts a private key*" }
        @{ Case = "a key with options"; Build = { 'from="MARKER" ' + (New-OZOTestKey) }; Message = "line 1 has options*" }
        @{ Case = "a certificate"; Build = { "ssh-ed25519-cert-v01@openssh.com AAAA MARKER" }; Message = "line 1 is a certificate*" }
        @{ Case = "a DSA key"; Build = { "ssh-dss AAAA MARKER" }; Message = "line 1 is a DSA key*" }
        @{ Case = "a FIDO key"; Build = { "sk-ssh-ed25519@openssh.com AAAA MARKER" }; Message = "line 1 is a hardware security key*" }
        @{ Case = "other text"; Build = { "MARKER" }; Message = "line 1 isn't an OpenSSH public key*" }
        @{ Case = "a good key and then a bad one"; Build = { (New-OZOTestKey) + "`nMARKER" }; Message = "line 2 isn't*" }
        @{ Case = "a type in capitals"; Build = { (New-OZOTestKey).Replace("ssh-ed25519", "SSH-ED25519") }; Message = "line 1 isn't*" }
        @{ Case = "base64 of the wrong length"; Build = { "ssh-ed25519 AAAAC MARKER" }; Message = "line 1 is damaged*" }
        @{ Case = "base64 that isn't in its standard form"; Build = { "ssh-ed25519 " + [Convert]::ToBase64String([Byte[]](1..4)).Replace("BA==", "BB==") }; Message = "line 1 is damaged*" }
        @{ Case = "an inner type that differs"; Build = { New-OZOTestKey -InnerType "ssh-rsa" }; Message = "line 1 is damaged*" }
        @{ Case = "bytes left over"; Build = { New-OZOTestKey -Extra ([Byte[]]@(0)) }; Message = "line 1 is damaged*" }
        @{ Case = "a field left over"; Build = { New-OZOTestKey -Extra ([Byte[]]@(0, 0, 0, 1, 1)) }; Message = "line 1 is damaged*" }
        @{ Case = "a field longer than the key"; Build = { "ssh-ed25519 " + [Convert]::ToBase64String([Byte[]]@(255, 255, 255, 255, 1)) }; Message = "line 1 is damaged*" }
        @{ Case = "an Ed25519 key one byte short"; Build = { New-OZOTestKey -Fields (, [Byte[]](1..31)) }; Message = "line 1 is damaged*" }
        @{ Case = "an Ed25519 key one byte too long"; Build = { New-OZOTestKey -Fields (, [Byte[]](1..33)) }; Message = "line 1 is damaged*" }
        @{ Case = "an ECDSA key on the wrong curve"; Build = { New-OZOTestKey -Type "ecdsa-sha2-nistp256" -Fields @([System.Text.Encoding]::ASCII.GetBytes("nistp384"), [Byte[]](@(4) + (1..64))) }; Message = "line 1 is damaged*" }
        @{ Case = "a compressed ECDSA point"; Build = { New-OZOTestKey -Type "ecdsa-sha2-nistp256" -Fields @([System.Text.Encoding]::ASCII.GetBytes("nistp256"), [Byte[]](@(2) + (1..64))) }; Message = "line 1 is damaged*" }
        @{ Case = "an ECDSA point one byte short, on the right curve"; Build = { New-OZOTestKey -Type "ecdsa-sha2-nistp256" -Fields @([System.Text.Encoding]::ASCII.GetBytes("nistp256"), [Byte[]](@(4) + (1..63))) }; Message = "line 1 is damaged*" }
        @{ Case = "an RSA key of 1024 bits"; Build = { New-OZOTestKey -Type "ssh-rsa" -Bits 1024 }; Message = "line 1 is an RSA key of 1024 bits*" }
        @{ Case = "an RSA key of 16392 bits"; Build = { (New-OZOTestKey -Type "ssh-rsa" -Bits 16392) }; Message = "line 1 is an RSA key of 16392 bits*" }
        @{ Case = "an RSA key with a negative modulus"; Build = { New-OZOTestKey -Type "ssh-rsa" -Fields @([Byte[]]@(1, 0, 1), [Byte[]](@(128) + (@(255) * 383))) }; Message = "line 1 is damaged*" }
        @{ Case = "an RSA key with a needless zero"; Build = { New-OZOTestKey -Type "ssh-rsa" -Fields @([Byte[]]@(1, 0, 1), [Byte[]](@(0, 1) + (@(255) * 383))) }; Message = "line 1 is damaged*" }
        @{ Case = "an RSA key with exponent 1"; Build = { New-OZOTestKey -Type "ssh-rsa" -Fields @([Byte[]]@(1), [Byte[]](@(1) + (@(255) * 383))) }; Message = "line 1 is damaged*" }
        @{ Case = "an RSA key with an even exponent"; Build = { New-OZOTestKey -Type "ssh-rsa" -Fields @([Byte[]]@(1, 0, 2), [Byte[]](@(1) + (@(255) * 383))) }; Message = "line 1 is damaged*" }
        @{ Case = "an RSA key with an even modulus"; Build = { New-OZOTestKey -Type "ssh-rsa" -Fields @([Byte[]]@(3), [Byte[]](@(1) + (@(254) * 383))) }; Message = "line 1 is damaged*" }
        @{ Case = "UTF-16BE"; Build = { ([String][Char]0) + "s" + ([String][Char]0) + "MARKER" }; Message = "line 1 isn't*" }
    ) {
        $Failure = $null
        Try { $null = Read-TestKey -Text (. $Build) } Catch { $Failure = $_.Exception }
        $Failure | Should -Not -BeNullOrEmpty
        $Failure.GetType().FullName | Should -Be "System.IO.InvalidDataException"
        $Failure.Message.Length | Should -BeLessThan 120
        $Failure.Message | Should -Not -Match "MARKER|AAAA"
        $Failure.Message | Should -BeLike $Message
    }
}
