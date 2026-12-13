# Test helpers for the Linux ISOs: a tiny ISO written from the ISO 9660 and Joliet standards, apart from the script's own code so the two don't share a mistake, and SSH public keys generated when the tests run, so no key is ever in this repository.

# New-OZOTestISO function; returns the bytes of a 40-sector ISO with a primary and a Joliet directory tree. In each, the folder boot spans two sectors; it holds menu.cfg, in the second sector, and the folder deep, which holds unused.h. Sector 30 stands in for an EFI boot image that no directory lists, and can hold a copy of the menu.
Function New-OZOTestISO {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only returns bytes.')]
    [CmdletBinding()]
    Param (
        [String]$Menu = ("old menu`n" * 30),
        [Boolean]$HiddenMenu = $true,
        [ValidateSet("", "NoJoliet", "NoMenu", "TwoMenus", "Disagree", "NoTerminator", "BadRecord")][String]$Defect = ""
    )
    # Int32 in both byte orders
    Function ConvertTo-BothEndian {
        Param ([Int64]$Number)
        [Byte[]]@(($Number -band 0xFF), (($Number -shr 8) -band 0xFF), (($Number -shr 16) -band 0xFF), (($Number -shr 24) -band 0xFF), (($Number -shr 24) -band 0xFF), (($Number -shr 16) -band 0xFF), (($Number -shr 8) -band 0xFF), ($Number -band 0xFF))
    }
    # A directory record, in an object so its bytes aren't unrolled
    Function New-Record {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only returns bytes.')]
        Param ([Byte[]]$Name, [Int32]$Sector, [Int32]$Size, [Boolean]$Folder)
        $Length = 33 + $Name.Length
        If ($Length % 2 -ne 0) { $Length++ }
        $Record = New-Object -TypeName Byte[] -ArgumentList $Length
        $Record[0] = $Length
        [Array]::Copy((ConvertTo-BothEndian -Number $Sector), 0, $Record, 2, 8)
        [Array]::Copy((ConvertTo-BothEndian -Number $Size), 0, $Record, 10, 8)
        If ($Folder) { $Record[25] = 2 }
        $Record[28] = 1; $Record[31] = 1
        $Record[32] = $Name.Length
        [Array]::Copy($Name, 0, $Record, 33, $Name.Length)
        [PSCustomObject]@{ Bytes = $Record }
    }
    # Put a folder's records into the image from a sector; a record never crosses into the next sector
    Function Set-Folder {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only changes bytes in memory.')]
        Param ([Byte[]]$Image, [Int32]$Sector, [Object[]]$Records)
        $Position = $Sector * 2048
        ForEach ($Record in $Records) {
            If (($Position % 2048) + $Record.Bytes.Length -gt 2048) { $Position += 2048 - ($Position % 2048) }
            [Array]::Copy($Record.Bytes, 0, $Image, $Position, $Record.Bytes.Length)
            $Position += $Record.Bytes.Length
        }
    }
    $Ascii = [System.Text.Encoding]::ASCII
    $Image = New-Object -TypeName Byte[] -ArgumentList (40 * 2048)
    $MenuBytes = $Ascii.GetBytes($Menu)
    [Array]::Copy($MenuBytes, 0, $Image, 27 * 2048, $MenuBytes.Length)
    If ($HiddenMenu) { [Array]::Copy($MenuBytes, 0, $Image, 30 * 2048 + 100, $MenuBytes.Length) }
    [Array]::Copy($Ascii.GetBytes("unused file"), 0, $Image, 28 * 2048, 11)
    # Fill the rest, so a stray change anywhere shows in the hash
    For ($Index = 31 * 2048; $Index -lt $Image.Length; $Index++) { $Image[$Index] = ($Index * 7) % 251 }
    ForEach ($Tree in @(
        @{ Type = 1; Sector = 16; Root = 21; Boot = 22; Deep = 32; Encoding = $Ascii; Names = @("BOOT", "DEEP", "MENU.CFG;1", "UNUSED.H;1", "FILL{0:000}.TXT;1") }
        @{ Type = 2; Sector = 18; Root = 24; Boot = 25; Deep = 33; Encoding = [System.Text.Encoding]::BigEndianUnicode; Names = @("boot", "deep", "menu.cfg", "unused.h", "fill{0:000}.txt") }
    )) {
        $GetName = { Param ($Text) , $Tree.Encoding.GetBytes($Text) }
        # The descriptor
        $At = $Tree.Sector * 2048
        $Image[$At] = $Tree.Type
        [Array]::Copy($Ascii.GetBytes("CD001"), 0, $Image, $At + 1, 5)
        $Image[$At + 6] = 1
        # Like the AlmaLinux ISO's, the Joliet volume's size leaves some sectors out
        $Sectors = 40
        If ($Tree.Type -eq 2) { $Sectors = 38; [Array]::Copy([Byte[]]@(0x25, 0x2F, 0x45), 0, $Image, $At + 88, 3) }
        [Array]::Copy((ConvertTo-BothEndian -Number $Sectors), 0, $Image, $At + 80, 8)
        $Image[$At + 129] = 8; $Image[$At + 130] = 8
        $Root = New-Record -Name ([Byte[]]@(0)) -Sector $Tree.Root -Size 2048 -Folder $true
        [Array]::Copy($Root.Bytes, 0, $Image, $At + 156, 34)
        # The folders
        $Self = { Param ($Sector, $Size) New-Record -Name ([Byte[]]@(0)) -Sector $Sector -Size $Size -Folder $true }
        $Up = { Param ($Sector, $Size) New-Record -Name ([Byte[]]@(1)) -Sector $Sector -Size $Size -Folder $true }
        Set-Folder -Image $Image -Sector $Tree.Root -Records @((& $Self $Tree.Root 2048), (& $Up $Tree.Root 2048), (New-Record -Name (& $GetName $Tree.Names[0]) -Sector $Tree.Boot -Size 4096 -Folder $true))
        $Records = @((& $Self $Tree.Boot 4096), (& $Up $Tree.Root 2048), (New-Record -Name (& $GetName $Tree.Names[1]) -Sector $Tree.Deep -Size 2048 -Folder $true))
        For ($Index = 0; $Index -lt 45; $Index++) { $Records += New-Record -Name (& $GetName ($Tree.Names[4] -f $Index)) -Sector 29 -Size 10 -Folder $false }
        If ($Defect -ne "NoMenu") { $Records += New-Record -Name (& $GetName $Tree.Names[2]) -Sector 27 -Size $MenuBytes.Length -Folder $false }
        If ($Defect -eq "TwoMenus") { $Records += New-Record -Name (& $GetName $Tree.Names[2]) -Sector 27 -Size $MenuBytes.Length -Folder $false }
        Set-Folder -Image $Image -Sector $Tree.Boot -Records $Records
        # The fill above covered these two sectors
        [Array]::Clear($Image, $Tree.Deep * 2048, 2048)
        $UnusedSector = 28
        If ($Defect -eq "Disagree" -and $Tree.Type -eq 2) { $UnusedSector = 29 }
        Set-Folder -Image $Image -Sector $Tree.Deep -Records @((& $Self $Tree.Deep 2048), (& $Up $Tree.Boot 4096), (New-Record -Name (& $GetName $Tree.Names[3]) -Sector $UnusedSector -Size 11 -Folder $false))
    }
    # The boot record and the terminator
    ForEach ($Pair in @(@(17, 0), @(19, 255))) {
        $Image[$Pair[0] * 2048] = $Pair[1]
        [Array]::Copy($Ascii.GetBytes("CD001"), 0, $Image, $Pair[0] * 2048 + 1, 5)
    }
    [Array]::Copy($Ascii.GetBytes("EL TORITO SPECIFICATION"), 0, $Image, 17 * 2048 + 7, 23)
    $Image[17 * 2048 + 71] = 20
    # The boot catalog's validation entry
    $Image[20 * 2048] = 1; $Image[20 * 2048 + 30] = 0x55; $Image[20 * 2048 + 31] = 0xAA
    Switch ($Defect) {
        "NoJoliet" { $Image[18 * 2048 + 88] = 0 }
        "NoTerminator" { $Image[19 * 2048 + 1] = 0 }
        "BadRecord" { $Image[22 * 2048 + 34] = 20 }
    }
    , $Image
}
# Get-OZOTestHash function; returns the SHA-256 of bytes
Function Get-OZOTestHash {
    Param ([Byte[]]$Bytes)
    $SHA256 = [System.Security.Cryptography.SHA256]::Create()
    [BitConverter]::ToString($SHA256.ComputeHash($Bytes)).Replace("-", "").ToLowerInvariant()
}
# New-OZOTestDefinition function; returns the tiny ISO's entry in the script's table of Linux ISOs
Function New-OZOTestDefinition {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only returns a table.')]
    Param ([Byte[]]$Image, [String]$Distribution = "AlmaLinux", [String]$Source = "almalinux.iso", [String]$Entry = "ks.cfg", [String]$File = "ozo-linux-lab-almalinux-10-vm.cfg", [Int32]$MenuCount = 2)
    @{
        Label        = "OZO-Linux-Lab-" + $Distribution
        SourceName   = $Source
        SourceTitle  = "the pinned ISO"
        SHA256       = Get-OZOTestHash -Bytes $Image
        BuildFolder  = $Distribution
        Files        = [Ordered]@{ $Entry = $File }
        MenuCount    = $MenuCount
        MenuPaths    = @{ Primary = @("BOOT", "MENU.CFG;1"); Joliet = @("boot", "menu.cfg") }
        ArchivePaths = @{ Primary = @("BOOT", "DEEP", "UNUSED.H;1"); Joliet = @("boot", "deep", "unused.h") }
        Menu         = @("linux /vmlinuz<ROOTKEY> quiet", ("for " + $Distribution))
    }
}
# New-OZOTestKey function; returns one public key line, whose bytes count up from 0, so its fingerprint is known but no key is in this repository
Function New-OZOTestKey {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it only returns text.')]
    Param ([String]$Type = "ssh-ed25519", [Int32]$Bits = 3072, [String]$InnerType = $Type, [Byte[][]]$Fields, [Byte[]]$Extra = @(), [String]$Comment = " someone@example")
    $Count = { Param ([Int32]$Length, [Int32]$First) $Bytes = New-Object -TypeName Byte[] -ArgumentList $Length; For ($I = 0; $I -lt $Length; $I++) { $Bytes[$I] = ($I + 1) % 256 }; $Bytes[0] = $First; $Bytes[$Length - 1] = $Bytes[$Length - 1] -bor 1; , $Bytes }
    If ($null -eq $Fields) {
        Switch -Regex ($Type) {
            "ed25519" { $Fields = @(, (& $Count 32 0)) }
            # The modulus has its top bit set, so a zero byte comes first
            "rsa" { [Byte[]]$Modulus = @(0) + (& $Count ($Bits / 8) 0x80); $Fields = @([Byte[]]@(1, 0, 1), $Modulus) }
            "nistp256" { $Fields = @([System.Text.Encoding]::ASCII.GetBytes("nistp256"), (& $Count 65 4)) }
            "nistp384" { $Fields = @([System.Text.Encoding]::ASCII.GetBytes("nistp384"), (& $Count 97 4)) }
            "nistp521" { $Fields = @([System.Text.Encoding]::ASCII.GetBytes("nistp521"), (& $Count 133 4)) }
        }
    }
    $Stream = New-Object -TypeName System.IO.MemoryStream
    ForEach ($Field in (@(, [System.Text.Encoding]::ASCII.GetBytes($InnerType)) + $Fields)) {
        $Length = [BitConverter]::GetBytes([UInt32]$Field.Length)
        [Array]::Reverse($Length)
        $Stream.Write($Length, 0, 4)
        $Stream.Write($Field, 0, $Field.Length)
    }
    $Stream.Write($Extra, 0, $Extra.Length)
    $Type + " " + [Convert]::ToBase64String($Stream.ToArray()) + $Comment
}
