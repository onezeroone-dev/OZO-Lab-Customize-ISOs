<#
    .SYNOPSIS
    Provides the opt-in and requirement check shared by the live tests in Tests\Live.
    .DESCRIPTION
    Dot-source this script in a live test file's BeforeAll block. The live tests change the computer they run on, so they run only when asked for, with $Env:OZO_LIVE_TESTS set to 1 (the same variable as OZO-Lab-Implement-Prerequisites' live tests). Invoke-UnitTests.ps1 runs only Tests\Unit, so it never loads them.

    Call Assert-OZOLiveRequirement in a BeforeEach block with the requirements this machine is missing. When the live tests weren't asked for, the test is skipped with that reason. Once they were asked for, a missing requirement fails the test and names it, so a live run that tested nothing can't look fine.

    $script:OZOLiveAsked is true when the live tests were asked for; a test file uses it to decide whether to create anything on the computer.
#>

# Set whether the live tests were asked for
$script:OZOLiveAsked = ($Env:OZO_LIVE_TESTS -eq "1")

# Assert-OZOLiveRequirement function; skips the current test when the live tests weren't asked for, and fails it, naming each missing requirement, when they were
Function Assert-OZOLiveRequirement {
    [CmdletBinding()]
    # Parameters
    Param ([Parameter(Mandatory = $false)][AllowEmptyCollection()][String[]]$Missing = @())
    # Determine if the live tests weren't asked for
    If ($script:OZOLiveAsked -eq $false) {
        # Live tests weren't asked for; skip, saying how to ask for them
        Set-ItResult -Skipped -Because "the live tests run only when asked for; set `$Env:OZO_LIVE_TESTS to 1 to run them"
    # ElseIf determine if a requirement is missing
    } ElseIf (@($Missing | Where-Object { [String]::IsNullOrEmpty($_) -eq $false }).Count -gt 0) {
        # Asked for, and a requirement is missing; fail, naming each one
        throw ("This live test was asked for (`$Env:OZO_LIVE_TESTS is 1) but can't run without: " + (@($Missing | Where-Object { [String]::IsNullOrEmpty($_) -eq $false }) -join "; "))
    }
}
