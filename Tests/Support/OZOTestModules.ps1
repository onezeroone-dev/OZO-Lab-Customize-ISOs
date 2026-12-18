<#
    .SYNOPSIS
    Imports the development OZO and OZOFiles modules for the OZO-Lab-Customize-ISOs unit tests.
    .DESCRIPTION
    Dot-source this script in a BeforeAll block, before the script under test is run or dot-sourced. The script requires OZO 1.10.0 and OZOFiles 1.3.0, so this file imports the development copies of both, cloned beside this repo on their development branches (never a copy from the PowerShell Gallery), and throws if either is missing or older, or if another copy is already loaded. OZO is imported first, because OZOFiles requires OZO 1.6.0 and would otherwise load an installed, older OZO. OZOFiles also requires OZOLogger 1.1.0; if no such OZOLogger is loaded or installed, a stand-in with OZOLogger's GUID is loaded from the Pester TestDrive (every test mocks New-OZOLogger).

    $script:OZODevModule holds each module's manifest path and minimum version, for tests that start child processes.
#>

# Set the development modules the script requires, in import order
$script:OZODevModule = [Ordered]@{
    OZO      = [PSCustomObject]@{ Manifest = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath "..\..\..\OZO-PowerShell-Module\OZO\OZO.psd1")); Minimum = [Version]"1.10.0" }
    OZOFiles = [PSCustomObject]@{ Manifest = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath "..\..\..\OZOFiles-PowerShell-Module\OZOFiles\OZOFiles.psd1")); Minimum = [Version]"1.3.0" }
}
# Iterate over the development modules to check each one before anything is imported
ForEach ($ModuleName in $script:OZODevModule.Keys) {
    $DevModule = $script:OZODevModule[$ModuleName]
    # Determine if the manifest is missing
    If ((Test-Path -LiteralPath $DevModule.Manifest -PathType Leaf) -eq $false) {
        # Manifest is missing; throw, rather than let the tests load another copy
        throw ("The tests need the development " + $ModuleName + " module at " + $DevModule.Manifest + "; clone OZO-PowerShell-Module and OZOFiles-PowerShell-Module beside this repo, on their development branches.")
    }
    # Determine if the development copy is older than the script requires
    If ([Version](Import-PowerShellDataFile -LiteralPath $DevModule.Manifest).ModuleVersion -lt $DevModule.Minimum) {
        # Copy is too old; throw
        throw ("The development " + $ModuleName + " module at " + $DevModule.Manifest + " is older than " + $DevModule.Minimum + ", which the script requires; pull its development branch.")
    }
}
# Determine if no OZOLogger that OZOFiles accepts is loaded or installed
If ($null -eq (Get-Module -Name OZOLogger) -and @(Get-Module -ListAvailable -Name OZOLogger | Where-Object { $_.Version -ge [Version]"1.1.0" }).Count -eq 0) {
    # None; write and load a stand-in with OZOLogger's GUID, so OZOFiles' RequiredModules entry is met; every test mocks New-OZOLogger
    $StandInFolder = Join-Path -Path $TestDrive -ChildPath "Modules\OZOLogger"
    $null = New-Item -ItemType Directory -Path $StandInFolder -Force
    Set-Content -LiteralPath (Join-Path -Path $StandInFolder -ChildPath "OZOLogger.psm1") -Value 'Function New-OZOLogger { throw "OZOLogger stand-in; every test mocks New-OZOLogger." }' -Encoding Ascii
    Set-Content -LiteralPath (Join-Path -Path $StandInFolder -ChildPath "OZOLogger.psd1") -Value "@{ RootModule = 'OZOLogger.psm1'; ModuleVersion = '1.2.1'; GUID = 'bfac40de-f4c1-4607-b0e6-ebd1ce8ca9a3'; FunctionsToExport = @('New-OZOLogger') }" -Encoding Ascii
    Import-Module -Name (Join-Path -Path $StandInFolder -ChildPath "OZOLogger.psd1") -ErrorAction Stop
}
# Iterate over the development modules to import each one, once per session; importing a module with classes again can hide mocks from them on 5.1
ForEach ($ModuleName in $script:OZODevModule.Keys) {
    $DevModule = $script:OZODevModule[$ModuleName]
    $DevModuleBase = Split-Path -Path $DevModule.Manifest -Parent
    $LoadedModule = @(Get-Module -Name $ModuleName)
    # Determine if the module isn't loaded yet
    If ($LoadedModule.Count -eq 0) {
        # Module isn't loaded; import the development copy
        Import-Module -Name $DevModule.Manifest -ErrorAction Stop
    # ElseIf determine if another copy is loaded
    } ElseIf ($LoadedModule.Count -gt 1 -or [String]::Equals($LoadedModule[0].ModuleBase.TrimEnd("\"), $DevModuleBase.TrimEnd("\"), [System.StringComparison]::OrdinalIgnoreCase) -eq $false) {
        # Another copy is loaded; throw, because the tests must run against the development copy
        throw ("Another copy of " + $ModuleName + " is loaded (" + (@($LoadedModule | ForEach-Object { $_.ModuleBase }) -join "; ") + "). Run the tests in a new session.")
    }
}
