[CmdletBinding()]
param (
  [switch]$Patch
)

$InstallScripts = @()
$OriginalInstallScripts = @(
    "../Common/Set-LocalFirewallOff.ps1",
    "../Common/Set-IPv4Preferred.ps1",
    "../Common/Set-TimezoneGMT.ps1",
    "../Common/Install-Putty.ps1",
    "../Common/Install-WinSCP.ps1",
    "../Common/Install-WinRAR.ps1",
    "../Common/Install-NotepadPlusPlus.ps1",
    "../Common/Get-PGPInstaller.ps1",
    "../ModPlatformAD/Join-ModPlatformAD.ps1",
    "../ModPlatformAD/Move-ModPlatformADComputer.ps1",
    "../Oracle/Install-Java6.ps1",
    "../Oracle/Install-Java8.ps1",
    "../Oracle/Install-JavaDeployment.ps1",
    "../Oracle/Install-SQLDeveloper.ps1",
    "../Oracle/Remove-JavaUpdateCheck.ps1",
    "../Microsoft/Add-DnsSuffixSearchList.ps1",
    "../Microsoft/Add-EdgeInternetExplorerIntegration.ps1",
    "../Microsoft/Add-EdgePopupsAllowedForUrls.ps1",
    "../Microsoft/Add-StartMenuShortcuts.ps1",
    "../Microsoft/Install-ADRemoteTools.ps1",
    "../Microsoft/Remove-EdgeFirstRunExperience.ps1",
    "../Microsoft/Remove-StartMenuShutdownOption.ps1",
    "../Mozilla/Install-Firefox.ps1",
    "../LibreOffice/Install-LibreOffice.ps1",
    "../AmazonCloudWatchAgent/Install-AmazonCloudWatchAgent.ps1",
    "../Oracle/Install-Oracle19cClient.ps1",
    "../Oracle/Set-TnsOraFile.ps1",
    "../ModPlatformSAP/Install-SAPClient.ps1",
    "../ModPlatformSAP/Install-SAPClientAsAdministrator.ps1",
    "../ModPlatformSAP/Install-SAPFlexiLogReaderAsAdministrator.ps1",
    "../CorporateStaffRostering/Install-CsrClient.ps1"
)

$PatchScripts = @(
    "../Common/Upgrade-All-Choco-Packages.ps1",
    "../AmazonCloudWatchAgent/Install-AmazonCloudWatchAgent.ps1"
)

Write-Output "Patch Option set to $Patch"

# . ../Common/Invoke-Scripts.ps1 -InstallScripts $InstallScripts -PatchScripts $PatchScripts -Patch:$Patch
exit $LASTEXITCODE
