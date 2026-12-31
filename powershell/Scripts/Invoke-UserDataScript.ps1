<#
.SYNOPSIS
    Get server-type tag and run associated UserDataScript
#>

param (
  [string]$ScriptNameExtension = "",
  [switch]$Patch
)

$ErrorActionPreference = "Stop"
$Token = Invoke-RestMethod -TimeoutSec 10 -Headers @{"X-aws-ec2-metadata-token-ttl-seconds"=3600} -Method PUT -Uri http://169.254.169.254/latest/api/token
$InstanceId = Invoke-RestMethod -TimeoutSec 10 -Headers @{"X-aws-ec2-metadata-token" = $Token} -Method GET -Uri http://169.254.169.254/latest/meta-data/instance-id
$TagsRaw = aws ec2 describe-tags --filters "Name=resource-id,Values=$InstanceId"
$Tags = "$TagsRaw" | ConvertFrom-Json
$ServerTypeTag = ($Tags.Tags | Where-Object  {$_.Key -eq "server-type"}).Value
$UserDataScript = "${ServerTypeTag}${ScriptNameExtension}.ps1"

Set-Location -Path "UserDataScripts"
if (-not $ServerTypeTag) {
  Write-Error "Missing or blank server-type tag"
} elseif (-not (Get-ChildItem $UserDataScript -ErrorAction SilentlyContinue)) {
  Write-Error "Could not find $UserDataScript"
} elseif ($Patch.IsPresent) {
  . ./$UserDataScript -Patch
} else {
  . ./$UserDataScript
}
