# Run-EntraCredentialReport.ps1

$basePath = Split-Path -Parent $PSScriptRoot

# Load config
. (Join-Path $basePath "config\EntraCredentialReport.config.ps1")

# Load modules
Import-Module (Join-Path $basePath "modules\GraphAuth.psm1")        -Force
Import-Module (Join-Path $basePath "modules\CredentialReport.psm1") -Force
Import-Module (Join-Path $basePath "modules\MailHelper.psm1")       -Force

$cfg = $Global:EntraReportConfig

# Script metadata for footer
$ScriptName    = Split-Path -Leaf $MyInvocation.MyCommand.Path
$ScriptVersion = $cfg.CredentialScriptVersion
$MachineName   = $env:COMPUTERNAME

# Expiration cutoff
$ExpirationThresholdDays = [int]$cfg.ExpirationThresholdDays
$ExpirationCutoffDate    = (Get-Date).AddDays($ExpirationThresholdDays)

# Data containers
$AppRegistrationsData  = [System.Collections.ArrayList]@()
$EnterpriseAppsData    = [System.Collections.ArrayList]@()

# Exclusions
$ExcludeAppIds = $cfg.ExcludeAppIds

# Connect Graph (app-only with certificate)
$connected = Connect-GraphWithCertificate -TenantId $cfg.TenantId -ClientId $cfg.ClientId -Thumbprint $cfg.Thumbprint
if (-not $connected) { return }

try {
    # 1. App registrations
    $AppProps = @("displayName", "appId", "id", "keyCredentials", "passwordCredentials")
    $AllApps  = Get-MgApplication -All -Property $AppProps

    if ($ExcludeAppIds -and $ExcludeAppIds.Count -gt 0) {
        $AllApps = $AllApps | Where-Object { $ExcludeAppIds -notcontains $_.AppId }
    }

    foreach ($App in $AllApps) {
        $Summary = Get-CredentialSummary -AppObject $App -ObjectType "App Registration" `
            -ExpirationCutoffDate $ExpirationCutoffDate `
            -ExpirationThresholdDays $ExpirationThresholdDays

        if ($Summary) {
            [void]$AppRegistrationsData.Add($Summary)
        }
    }

    # 2. Enterprise Apps (Service Principals)
    $SPProps = @("displayName", "appId", "id", "keyCredentials", "passwordCredentials")
    $AllServicePrincipals = Get-MgServicePrincipal -All -Property $SPProps

    if ($ExcludeAppIds -and $ExcludeAppIds.Count -gt 0) {
        $AllServicePrincipals = $AllServicePrincipals | Where-Object { $ExcludeAppIds -notcontains $_.AppId }
    }

    foreach ($SP in $AllServicePrincipals) {
        $Summary = Get-CredentialSummary -AppObject $SP -ObjectType "Enterprise App" `
            -ExpirationCutoffDate $ExpirationCutoffDate `
            -ExpirationThresholdDays $ExpirationThresholdDays

        if ($Summary) {
            [void]$EnterpriseAppsData.Add($Summary)
        }
    }

    # Get expiring credentials from module
    $ExpiringCredentials = Get-ExpiringCredentials

    # Build HTML body
    $bodyHtml = New-CredentialReportHtml `
        -ExpirationThresholdDays $ExpirationThresholdDays `
        -ExpiringCredentials     $ExpiringCredentials `
        -AppRegistrationsData    $AppRegistrationsData `
        -EnterpriseAppsData      $EnterpriseAppsData `
        -TenantId                $cfg.TenantId `
        -ScriptName              $ScriptName `
        -ScriptVersion           $ScriptVersion `
        -MachineName             $MachineName `
        -LogoUrl                 $cfg.LogoUrl

    # Subject with threshold
    $subject = [string]::Format($cfg.MailSubject, $ExpirationThresholdDays)

    # Send mail only if there is something to report
    if ($AppRegistrationsData.Count -gt 0 -or $EnterpriseAppsData.Count -gt 0) {
        Send-HtmlMail `
            -From     $cfg.MailFrom `
            -To       $cfg.MailTo `
            -Subject  $subject `
            -BodyHtml $bodyHtml
    }
}
finally {
    Disconnect-GraphSafely
}