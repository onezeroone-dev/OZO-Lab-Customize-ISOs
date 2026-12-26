<#
    .SYNOPSIS
    Returns the exact module versions the OZO-Lab-Customize-ISOs tests expect the script to require.
    .DESCRIPTION
    Call this script with the call operator, in a BeforeDiscovery block for test names and -ForEach data, and in a BeforeAll block for the tests themselves. It returns an ordered table, in the order of the script's #Requires line (OZO, OZOLogger, OZOFiles), with three versions for each module: Exact, the version the script must require; Older, the release before it; and Newer, a version just after it, which doesn't have to exist. The refusal tests offer the script the Older or the Newer version in place of the Exact one.

    These versions are written out here and never read from the script, so a test that compares the script with them fails when the script's #Requires line or .NOTES changes without this file. To move a pin, change that module's line here, and nothing else in the tests; the module's repository, cloned beside this repo, must have the tag of the new Exact version (v1.2.3 for 1.2.3).
    .EXAMPLE
    $Pin = & (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\OZOTestPins.ps1")
    Sets $Pin to the table; $Pin.OZOLogger.Exact is then the OZOLogger version the script must require.
#>

# Parameters
[OutputType([System.Collections.Specialized.OrderedDictionary])]
Param ()
# Return the expected versions, one line for each module
return [Ordered]@{
    OZO       = @{ Exact = "1.11.0"; Older = "1.10.0"; Newer = "1.11.1" }
    OZOLogger = @{ Exact = "1.2.2"; Older = "1.2.1"; Newer = "1.2.3" }
    OZOFiles  = @{ Exact = "1.4.0"; Older = "1.3.0"; Newer = "1.4.1" }
}
