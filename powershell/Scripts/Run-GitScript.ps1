<#
.SYNOPSIS
    Clone git repo and run powershell script

.DESCRIPTION
    Clone repo, configure modules and run given powershell script

.PARAMETER Script
    Optionally provide a script to run.
    Specify relative path of script from Modules/Scripts directory

.PARAMETER ScriptArgs
    Optionally provide arguments to the script in hashtable format

.PARAMETER ScriptArgsList
    Optionally provide arguments to the script in list format

.PARAMETER GitBranch
    Git branch to checkout, e.g. main

.PARAMETER GitCloneDir
    Optionally specify location to clone repo, otherwise temp dir is used

.PARAMETER Username
    Optionally specify a username to run the script under. Only parameters passed in via ScriptArgList will work
    since flattening of hashtable arguments doesn't work well across remoting boundaries.
    Use tag.username to extract the username from a tag of your choosing, e.g. username

.EXAMPLE
    Run-GitScript.ps1 -Script "ModPlatformAD/Join-ModPlatformAD" -ScriptArgs @{"DomainNameFQDN" = "azure.noms.root"}
#>

param (
  [string]$Script,
  [hashtable]$ScriptArgs,
  [string[]]$ScriptArgsList,
  [string]$GitBranch = "main",
  [string]$GitCloneDir,
  [string]$Username
)

$ErrorActionPreference = "Stop"
$GitOrg = "ministryofjustice"
$GitRepo = "modernisation-platform-configuration-management"

if (-not (Get-Command "git" -ErrorAction SilentlyContinue)) {
  Write-Error "Please install git, e.g. choco install git.install -y"
  Exit 1
}

if (-not $GitCloneDir) {
  $GitCloneDir = [System.IO.Path]::GetTempPath()
}

$env:GIT_REDIRECT_STDERR="2>&1"
Set-Location -Path $GitCloneDir

if (Test-Path -Path $GitRepo) {
   Write-Output "Removing existing git clone directory"
   # Remove-Item fails with in powershell 5.1 with long paths
   cmd /c "rd /s /q `"$GitRepo`""
}

Write-Output "git config --global http.sslBackend openssl"
git config --global http.sslBackend "openssl" # without this, git clone intermittently fails

Write-Output "git clone https://github.com/${GitOrg}/${GitRepo}.git into $GitCloneDir"
git -c core.longpaths=true clone --ipv4 --quiet "https://github.com/${GitOrg}/${GitRepo}.git"
if ($LASTEXITCODE -ne 0) {
  Write-Error "Failed to clone repository"
  Exit 1
}

Set-Location -Path $GitRepo
if ($GitBranch -ne "main") {
  git checkout "${GitBranch}"
  if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to checkout branch ${GitBranch}"
    Exit 1
  }
}
$ModulePath = Join-Path (Join-Path $GitCloneDir $GitRepo) (Join-Path "powershell" "Modules")
if (-not $env:PSModulePath.Split(";").Contains($ModulePath)) {
  $env:PSModulePath = "${env:PSModulePath};${ModulePath}"
}
if ($Script) {
  if ($Username) {
    if ($ScriptArgs) {
      Write-Error "Cannot run script under a username using the -ScriptArgs parameter, use -ScriptArgsList instead"
      Exit 1
    }
    if ($Username.StartsWith("tag.")) {
      $TagValue = $Username.Split(".")[-1]
      $ErrorActionPreference = "Stop"
      $Token = Invoke-RestMethod -TimeoutSec 10 -Headers @{"X-aws-ec2-metadata-token-ttl-seconds"=3600} -Method PUT -Uri http://169.254.169.254/latest/api/token
      $InstanceId = Invoke-RestMethod -TimeoutSec 10 -Headers @{"X-aws-ec2-metadata-token" = $Token} -Method GET -Uri http://169.254.169.254/latest/meta-data/instance-id
      $TagsRaw = aws ec2 describe-tags --filters "Name=resource-id,Values=$InstanceId"
      $Tags = "$TagsRaw" | ConvertFrom-Json
      $Username = ($Tags.Tags | Where-Object  {$_.Key -eq $TagValue}).Value
      if (-Not $Username) {
        Write-Error("Cannot extract username from tag $TagValue")
        Exit 1
      }
      Write-Output("Using username $Username from tag $TagValue")
    }

    Import-Module ModPlatformAD -Force
    $ADConfig = Get-ModPlatformADConfig
    $ADSecret = Get-ModPlatformADSecret $ADConfig
    if (-not ($ADSecret.ContainsKey("$Username"))) {
      Write-Error ("Cannot find username '$Username' in secret " + $ADConfig.SecretName)
      Exit 1
    }
    $SecurePassword = ConvertTo-SecureString $ADSecret.$Username -AsPlainText -Force
    $Credentials = New-Object System.Management.Automation.PSCredential(($ADConfig.DomainNameNetbios+"\"+$Username), $SecurePassword)
    $ArgumentList = @($Script,$ScriptArgs,$ScriptArgsList,$GitBranch)
    Write-Output ("Invoke-Command -FilePath $PSCommandPath -Authentication Credssp -ComputerName $env:computername"+"."+$ADConfig.DomainNameFQDN)
    $ScriptOutput = Invoke-Command -ComputerName ($env:computername+"."+$ADConfig.DomainNameFQDN) -FilePath $PSCommandPath -Authentication Credssp -Credential $Credentials -ArgumentList $ArgumentList
    Write-Output "Script Output: "
    $ScriptOutput
    if (($ScriptOutput | Select-String -Pattern 'completed with ExitCode (\d+)') -match 'completed with ExitCode (\d+)') {
      $ScriptExitCode = [int]$Matches[1]
    } else {
      Write-Error "Could not extract ExitCode from script output"
      $ScriptExitCode = 1
    }
    Write-Output "Script $PSCommandPath completed with ExitCode $ScriptExitCode as user $Username"
    Exit $ScriptExitCode
  } else {
    $RelativeScriptDir = Split-Path -Parent $Script
    $ScriptFilename = Split-Path -Leaf $Script
    Set-Location -Path (Join-Path (Join-Path "powershell" "Scripts") $RelativeScriptDir)

    $global:LASTEXITCODE = 0
    $ScriptExitCode = $null
    try {
      if ($ScriptArgs) {
        if ($ScriptArgsList) {
          Write-Error "Both -ScriptArgs and -ScriptArgsList set, only use one of them"
          $ScriptExitCode = 1
          Exit 1
        }
        . ./$ScriptFilename @ScriptArgs
      } elseif ($ScriptArgsList) {
        $ParsedArgs = @{}
        for ($i = 0; $i -lt $ScriptArgsList.Count; $i++) {
          $token = $ScriptArgsList[$i]
          if ($token.StartsWith("-")) {
            $name = $token.TrimStart("-")
            if (($i + 1) -lt $ScriptArgsList.Count -and -not $ScriptArgsList[$i + 1].StartsWith("-")) {
              $ParsedArgs[$name] = $ScriptArgsList[$i + 1]
              $i++
            } else {
              $ParsedArgs[$name] = $true
            }
          }
        }
        . ./$ScriptFilename @ParsedArgs
      } else {
        . ./$ScriptFilename
      }
      $ScriptExitCode = $LASTEXITCODE
    }
    catch {
      $ScriptExitCode = if ($LASTEXITCODE -ne 0) { $LASTEXITCODE } else { 1 }
      throw
    }
    finally {
      if ($null -eq $ScriptExitCode) {
        $ScriptExitCode = $LASTEXITCODE
      }
      Write-Output "Script $ScriptFilename completed with ExitCode $ScriptExitCode"
    }
    Exit $ScriptExitCode
  }
} else {
  Set-Location -Path (Join-Path "powershell" "Scripts")
}
