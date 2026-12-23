# Tests of the script's #Requires module prerequisites and exit codes, in a -File child of each edition, with the development OZO and OZOFiles modules and a fake OZOLogger (1.0.2)
BeforeAll {
    # Refuse to run elevated, so the child, which runs without its elevation line, can never reach anything an administrator could change
    If ((New-Object -TypeName Security.Principal.WindowsPrincipal -ArgumentList ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -eq $true) {
        throw "Run the unit tests in a session that isn't elevated."
    }
    # Check and import the development modules; the child doesn't use them, but every test file's session stays the same
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestModules.ps1")
    $script:ScriptPath = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\ozo-lab-customize-isos.ps1")).ProviderPath
    $script:Lines = [System.IO.File]::ReadAllLines($script:ScriptPath)
    $script:DevOZOBase = Split-Path -Path $script:OZODevModule["OZO"].Manifest -Parent
    $script:DevOZOFilesBase = Split-Path -Path $script:OZODevModule["OZOFiles"].Manifest -Parent
    # Read each development module's version from its manifest, so the tests follow its releases, and the minimum the script's #Requires asks for, which that version must meet
    $script:DevModuleVersion = @{}
    $script:RequiredModuleMinimum = @{}
    ForEach ($ModuleName in @("OZO", "OZOFiles")) { $script:DevModuleVersion[$ModuleName] = [Version](Import-PowerShellDataFile -LiteralPath $script:OZODevModule[$ModuleName].Manifest).ModuleVersion }
    ForEach ($Module in [System.Management.Automation.Language.Parser]::ParseFile($script:ScriptPath, [ref]$null, [ref]$null).ScriptRequirements.RequiredModules) { $script:RequiredModuleMinimum[$Module.Name] = $Module.Version }
    $script:Root = Join-Path -Path $TestDrive -ChildPath "Child"
    $null = New-Item -ItemType Directory -Path $script:Root -Force

    # Write a fake module under Root\<Folder>\<Name>\<Version>; the fake OZOLogger's New-OZOLogger prints each message, and nothing runs while a fake loads (powershell-pitfalls.md: exit code 0 under #Requires)
    Function New-FakeModule {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper; it writes files under the Pester TestDrive only.')]
        [CmdletBinding()]
        Param ([String]$Folder, [String]$Name, [String]$Version, [String]$Guid, [String]$Body)
        $Base = Join-Path -Path $script:Root -ChildPath ($Folder + "\" + $Name + "\" + $Version)
        $null = New-Item -ItemType Directory -Path $Base -Force
        [System.IO.File]::WriteAllText((Join-Path -Path $Base -ChildPath ($Name + ".psm1")), $Body, [System.Text.Encoding]::ASCII)
        [System.IO.File]::WriteAllText((Join-Path -Path $Base -ChildPath ($Name + ".psd1")), ("@{ RootModule = '" + $Name + ".psm1'; ModuleVersion = '" + $Version + "'; GUID = '" + $Guid + "'; FunctionsToExport = '*' }"), [System.Text.Encoding]::ASCII)
        return (Join-Path -Path $script:Root -ChildPath $Folder)
    }
    $script:LoggerFolder = New-FakeModule -Folder "Logger" -Name "OZOLogger" -Version "1.2.1" -Guid "bfac40de-f4c1-4607-b0e6-ebd1ce8ca9a3" -Body 'Function New-OZOLogger { $Logger = [PSCustomObject]@{}; $Logger | Add-Member -MemberType ScriptMethod -Name Write -Value { Param ([String]$Message, [String]$Level) [Console]::WriteLine("LOG " + $Level + ": " + $Message) }; $Logger }'
    # Create versions just below the minimums, so a script that still asks for the older minimums fails RQ3
    $script:OldOZOFolder = New-FakeModule -Folder "OldOZO" -Name "OZO" -Version "1.9.1" -Guid "c3ef00b7-bd75-482f-bbe1-9291799943b9" -Body 'Function Get-OZOFakeOld { "old" }'
    $script:OldOZOFilesFolder = New-FakeModule -Folder "OldOZOFiles" -Name "OZOFiles" -Version "1.2.0" -Guid "00000000-0000-0000-0000-0000000000f1" -Body 'Function Test-OZOPath { $true }'
    $script:SystemModules = Join-Path -Path ([Environment]::SystemDirectory) -ChildPath "WindowsPowerShell\v1.0\Modules"

    # Write the child copy: the script without its elevation line, so it runs unelevated, with stubs before its main part; the CIM stubs are global functions, which the OZO module's own calls find before the real cmdlets, and print a marker, so a passing run proves the stub answered; every command that changes the computer throws
    $script:Lines[0] | Should -BeExactly "#Requires -Version 5.1"
    $script:Lines[1] | Should -BeExactly '#Requires -Modules @{ModuleName="OZO";ModuleVersion="1.10.0"},@{ModuleName="OZOFiles";ModuleVersion="1.3.0"},@{ModuleName="OZOLogger";ModuleVersion="1.2.1"}'
    $script:Lines[2] | Should -BeExactly "#Requires -RunAsAdministrator"
    $Stub = [System.Collections.Generic.List[String]]::new()
    $Stub.Add('# --- TEST STUBS ---')
    $Stub.Add('Function global:Get-CimInstance { [CmdletBinding()] Param ([String]$ClassName, [String]$Filter) [Console]::WriteLine("STUB Get-CimInstance " + $ClassName) }')
    $Stub.Add('Function global:Invoke-CimMethod { [CmdletBinding()] Param ([Parameter(ValueFromRemainingArguments = $true)] $Rest) throw "STUB: unexpected Invoke-CimMethod" }')
    ForEach ($Name in @("Unblock-File", "Set-Acl", "Move-Item", "Copy-Item", "Start-Process", "Mount-DiskImage", "Dismount-DiskImage", "Export-WindowsImage", "Remove-Item")) { $Stub.Add('Function global:' + $Name + ' { [CmdletBinding()] Param ([Parameter(ValueFromRemainingArguments = $true)] $Rest) throw "STUB: unexpected ' + $Name + '" }') }
    $Stub.Add('ForEach ($StubModule in @(Get-Module -Name OZO, OZOFiles, OZOLogger)) { [Console]::WriteLine("STUB MODULE " + $StubModule.Name + " " + $StubModule.Version + " " + $StubModule.ModuleBase) }')
    $Stub.Add('# --- END TEST STUBS ---')
    $Copy = [System.Collections.Generic.List[String]]::new()
    For ($Index = 0; $Index -lt $script:Lines.Count; $Index++) {
        If ($Index -eq 2) { continue }
        If ($script:Lines[$Index] -ceq "# MAIN") { $Copy.AddRange($Stub) }
        $Copy.Add($script:Lines[$Index])
    }
    $Copy | Should -Contain "# --- END TEST STUBS ---"
    $script:Child = Join-Path -Path $script:Root -ChildPath "ozo-lab-customize-isos.ps1"
    [System.IO.File]::WriteAllText($script:Child, (($Copy -join "`r`n") + "`r`n"), [System.Text.Encoding]::ASCII)
    # The child's profile, with an empty Downloads folder, and a lab folder that doesn't exist; the desktop account is unknown (the CIM stub finds no File Explorer), so the child uses this profile
    $script:ChildProfile = Join-Path -Path $script:Root -ChildPath "Profile"
    $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:ChildProfile -ChildPath "Downloads") -Force
    $script:Lab = Join-Path -Path $script:Root -ChildPath "no-lab"

    # The hosts to run the child in: Windows PowerShell 5.1 always, and PowerShell 7 when it is installed
    $script:PowerShell51 = Join-Path -Path ([Environment]::SystemDirectory) -ChildPath "WindowsPowerShell\v1.0\powershell.exe"
    $script:PowerShell7 = @(Get-Command -Name pwsh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 | ForEach-Object { $_.Source })

    # Run a PowerShell child with the given module folders and arguments; return its output lines and exit code
    Function Invoke-Child {
        Param ([String]$Exe, [String[]]$ModuleFolders, [String[]]$Arguments = @(), [String[]]$Command = @())
        $Variables = @{ PSModulePath = (($ModuleFolders + @($script:SystemModules)) -join ";"); USERPROFILE = $script:ChildProfile }
        $Saved = @{}
        ForEach ($Key in $Variables.Keys) { $Saved[$Key] = [Environment]::GetEnvironmentVariable($Key, "Process") }
        $global:LASTEXITCODE = -999
        Try {
            ForEach ($Key in $Variables.Keys) { [Environment]::SetEnvironmentVariable($Key, $Variables[$Key], "Process") }
            # Standard error is merged so a failure shows in the output; a 5.1 child's stderr can become an ErrorRecord, so keep the preference at Continue
            $ErrorActionPreference = "Continue"
            If ($Command.Count -gt 0) {
                $Lines = @(& $Exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command $Command 2>&1 | ForEach-Object { [String]$_ })
            } Else {
                $Lines = @(& $Exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $script:Child @Arguments 2>&1 | ForEach-Object { [String]$_ })
            }
            $Code = $LASTEXITCODE
        } Finally {
            ForEach ($Key in $Saved.Keys) { [Environment]::SetEnvironmentVariable($Key, $Saved[$Key], "Process") }
        }
        return [PSCustomObject]@{ Out = ($Lines -join "`n"); Lines = $Lines; Code = $Code }
    }
    # Return the folders, among those the child really searches, that hold a copy of the module at or above the minimum, which would let the child pass RQ3 (powershell-pitfalls.md: ask the child for its PSModulePath)
    Function Get-QualifyingCopy {
        Param ([String]$Exe, [String[]]$ModuleFolders, [String]$Name, [String]$Minimum)
        # Ask the child; each copy's folder follows a marker, so a warning or other output can't pass for a copy, and a failure stops the probe with a nonzero exit code
        $Probe = Invoke-Child -Exe $Exe -ModuleFolders $ModuleFolders -Command @(("`$ErrorActionPreference = 'Stop'; Get-Module -ListAvailable -Name " + $Name + " | Where-Object { `$_.Version -ge [Version]'" + $Minimum + "' } | ForEach-Object { 'QUALIFYING-COPY ' + `$_.ModuleBase }"))
        # Determine if the probe failed; a failed probe must fail the test, never skip it
        If ($Probe.Code -ne 0) {
            # Probe failed; throw with its output
            throw ("The module probe in the child exited with " + $Probe.Code + ": " + $Probe.Out)
        }
        # Return the folders from the marked lines only
        return @($Probe.Lines | Where-Object { $_ -clike "QUALIFYING-COPY *" } | ForEach-Object { $_.Substring(16).Trim() })
    }
}

Describe "Module prerequisites and exit codes under #Requires, in a -File child (1.0.2)" -ForEach @(
    @{ HostName = "Windows PowerShell 5.1"; Key = "51" }
    @{ HostName = "PowerShell 7"; Key = "7" }
) {
    BeforeAll {
        $script:Exe = $(If ($Key -eq "51") { $script:PowerShell51 } Else { [String]($script:PowerShell7 | Select-Object -First 1) })
        $script:GoodFolders = @($script:LoggerFolder, (Split-Path -Path $script:DevOZOBase -Parent), (Split-Path -Path $script:DevOZOFilesBase -Parent))
    }
    BeforeEach {
        If ([String]::IsNullOrEmpty($script:Exe) -eq $true) { Set-ItResult -Skipped -Because "PowerShell 7 isn't installed" }
    }
    It "RQ1 <HostName>: loads the development OZO and OZOFiles through #Requires, never another copy, finds the desktop account through the stub, and exits 0 when -WhatIf builds nothing" {
        # The development copies meet the minimums the script's #Requires asks for
        ForEach ($ModuleName in @("OZO", "OZOFiles")) {
            $script:RequiredModuleMinimum[$ModuleName] | Should -Not -BeNullOrEmpty -Because ("the script's #Requires names " + $ModuleName + " with a minimum version")
            $script:DevModuleVersion[$ModuleName] | Should -BeGreaterOrEqual $script:RequiredModuleMinimum[$ModuleName]
        }
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $script:GoodFolders -Arguments @("-AD", "-WhatIf", "-LabPath", $script:Lab)
        $Run.Out | Should -Match ("(?m)^STUB MODULE OZO " + [Regex]::Escape([String]$script:DevModuleVersion["OZO"]) + " " + [Regex]::Escape($script:DevOZOBase) + "\s*$")
        $Run.Out | Should -Match ("(?m)^STUB MODULE OZOFiles " + [Regex]::Escape([String]$script:DevModuleVersion["OZOFiles"]) + " " + [Regex]::Escape($script:DevOZOFilesBase) + "\s*$")
        $Run.Out | Should -Match ("(?m)^STUB MODULE OZOLogger 1\.2\.1 " + [Regex]::Escape((Join-Path -Path $script:LoggerFolder -ChildPath "OZOLogger\1.2.1")) + "\s*$")
        $Run.Out | Should -Match "(?m)^STUB Get-CimInstance Win32_Process\s*$"
        $Run.Out | Should -Match "(?m)^LOG Information: OZO-AD-Lab-Windows-Server results: not built, because -WhatIf was used"
        $Run.Out | Should -Match "(?m)^LOG Information: Process complete\.\s*$"
        $Run.Out | Should -Not -Match "STUB: unexpected"
        $Run.Code | Should -Be 0
    }
    It "RQ2 <HostName>: still exits 1 when the lab folder is refused, with OZO and OZOFiles loaded by #Requires" {
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $script:GoodFolders -Arguments @("-AD", "-LabPath", "\\localhost\OZOTestNoSuchShare")
        $Run.Out | Should -Match ("(?m)^STUB MODULE OZO " + [Regex]::Escape([String]$script:DevModuleVersion["OZO"]) + " ")
        $Run.Out | Should -Match "(?m)^STUB Get-CimInstance Win32_Process\s*$"
        $Run.Out | Should -Match "(?m)^LOG Error: The lab folder '\\\\localhost\\OZOTestNoSuchShare', given with -LabPath, can't be used, because it must be on this computer"
        $Run.Out | Should -Not -Match "STUB: unexpected"
        $Run.Code | Should -Be 1
    }
    It "RQ3 <HostName>: refuses to run, exiting 1, with <Name> <Old> instead of <Minimum>, where 1.0.1 would have exited 0" -ForEach @(
        @{ Name = "OZO"; Old = "1.9.1"; Minimum = "1.10.0" }
        @{ Name = "OZOFiles"; Old = "1.2.0"; Minimum = "1.3.0" }
    ) {
        If ($Name -eq "OZO") {
            $Folders = @($script:LoggerFolder, $script:OldOZOFolder, (Split-Path -Path $script:DevOZOFilesBase -Parent))
        } Else {
            $Folders = @($script:LoggerFolder, (Split-Path -Path $script:DevOZOBase -Parent), $script:OldOZOFilesFolder)
        }
        $Qualifying = @(Get-QualifyingCopy -Exe $script:Exe -ModuleFolders $Folders -Name $Name -Minimum $Minimum)
        If ($Qualifying.Count -gt 0) { Set-ItResult -Skipped -Because ($Name + " " + $Minimum + " or later is installed where the child finds it: " + ($Qualifying -join "; ")); return }
        $Run = Invoke-Child -Exe $script:Exe -ModuleFolders $Folders -Arguments @("-AD", "-WhatIf", "-LabPath", $script:Lab)
        $Run.Out | Should -Not -Match "(?m)^(LOG|STUB)"
        # The refusal is #Requires' own, naming this module case-sensitively in each edition's words; compared without white space, because a child's error can wrap
        $Flat = $Run.Out -replace "\s", ""
        $Flat | Should -Match "ScriptRequiresMissingModules|cannotbefoundwithModuleVersion"
        $Flat | Should -CMatch ("(aremissing:" + $Name + "\.|Themodule'" + $Name + "'cannotbefoundwithModuleVersion'" + [Regex]::Escape($Minimum) + "')")
        $Run.Code | Should -Be 1
    }
}
