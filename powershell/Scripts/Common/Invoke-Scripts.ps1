<#
.SYNOPSIS
    Install or Patch a system by running a sequence of scripts

.DESCRIPTION
    A wrapper script for building/patching a Windows EC2 triggered by UserData
    If -Patch flag is used, the PatchScripts list is used, else InstallScripts is used.
    Each script in the list is called in turn. 
    If a script return 3010 in install mode, the script immediately exits allowing for a reboot.

    Example format for InstallScripts/PatchScripts:

    $InstallScripts = @(
        "../Common/Set-LocalFirewallOff.ps1",
        @{ Script = "../ModPlatformAD/Join-ModPlatformAD.ps1"; Args = @{ NewHostname = "keep-existing" } }
    )
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$InstallScripts,
    [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$PatchScripts,
    [switch]$Patch
)

$ErrorActionPreference = "Stop"
$Scripts = if ($Patch.IsPresent) { $PatchScripts } else { $InstallScripts }
$ScriptDir = Get-Location
$OverallExitCode = 0

foreach ($Script in $Scripts) {
    $global:LASTEXITCODE = 0
    $ScriptArg = $null

    if ($Script -is [hashtable]) {
        if (-not $Script.ContainsKey("Script") -or [string]::IsNullOrWhiteSpace($Script.Script)) {
            Write-Error "Missing Script entry in InstallScripts/PatchScripts hashtable entry for $Script"
        }
        $ScriptCmd = $Script.Script
        if ($Script.ContainsKey("Args") -and $null -ne $Script.Args) {
            if ($Script.Args -isnot [hashtable]) {
                Write-Error "Missing Args hashtable in InstallScripts/PatchScripts hashtable entry for $Script"
            }
            $ScriptArg = $Script.Args
        }
    } elseif ($Script -is [string] -and -not [string]::IsNullOrWhiteSpace($Script)) {
        $ScriptCmd = $Script
    } else {
        Write-Error "Unexpected Script type in InstallScripts/PatchScripts for $Script"
    }

    # using . syntax instead of & to ensure WhatIf/Verbose pass through
    if ($null -ne $ScriptArg -and $ScriptArg.Count -gt 0) {
        Write-Output ("START $ScriptCmd " + ($ScriptArg | ConvertTo-Json -Compress))
        . $ScriptCmd @ScriptArg
    } else {
        Write-Output "START $ScriptCmd"
        . $ScriptCmd
    }

    if ($LASTEXITCODE -eq 3010) {
        if ($Patch.IsPresent) {
            Write-Output "REBOOT REQUIRED after $ScriptCmd - continuing with remaining scripts in patch mode"
        } else {
            Write-Output "REBOOT REQUIRED after $ScriptCmd - exiting with code 3010"
            exit 3010
        }
    } elseif ($LASTEXITCODE -ne 0) {
        $OverallExitCode = $LASTEXITCODE
        Write-Output "ERROR $ScriptCmd ExitCode=$LASTEXITCODE"
    } else {
        Write-Output "END $ScriptCmd"
    }

    Set-Location $ScriptDir
}

exit $OverallExitCode
