# Run-EntraCredentialReport.ps1

$basePath = Split-Path -Parent $PSScriptRoot

# Load Config
. (Join-Path $basePath "config\EntraCredentialReport.config.ps1")

# Load Modules
Import-Module (Join-Path $basePath "modules\GraphAuth.psm1")        -Force
Import-Module (Join-Path $basePath "modules\CredentialReport.psm1") -Force
Import-Module (Join-Path $basePath "modules\MailHelper.psm1")       -Force

$cfg = $Global:EntraReportConfig

# Expiration cutoff
$ExpirationThresholdDays = [int]$cfg.ExpirationThresholdDays
$ExpirationCutoffDate    = (Get-Date).AddDays($ExpirationThresholdDays)

# Data containers
$AppRegistrationsData  = [System.Collections.ArrayList]@()
$EnterpriseAppsData    = [System.Collections.ArrayList]@()

# Connect Graph
$connected = Connect-GraphWithCertificate -TenantId $cfg.TenantId -ClientId $cfg.ClientId -Thumbprint $cfg.Thumbprint
if (-not $connected) { return }

try {
    # 1. App registrations
    $AppProps = @("displayName", "appId", "id", "keyCredentials", "passwordCredentials")
    $AllApps  = Get-MgApplication -All -Property $AppProps

    foreach ($App in $AllApps) {
        $Summary = Get-CredentialSummary -AppObject $App -ObjectType "App Registration" `
            -ExpirationCutoffDate $ExpirationCutoffDate `
            -ExpirationThresholdDays $ExpirationThresholdDays

        if ($Summary) {
            [void]$AppRegistrationsData.Add($Summary)
        }
    }

    # 2. Enterprise Apps
    $SPProps = @("displayName", "appId", "id", "keyCredentials", "passwordCredentials")
    $AllServicePrincipals = Get-MgServicePrincipal -All -Property $SPProps

    foreach ($SP in $AllServicePrincipals) {
        $Summary = Get-CredentialSummary -AppObject $SP -ObjectType "Enterprise App" `
            -ExpirationCutoffDate $ExpirationCutoffDate `
            -ExpirationThresholdDays $ExpirationThresholdDays

        if ($Summary) {
            [void]$EnterpriseAppsData.Add($Summary)
        }
    }

    # Get expiring credentials
    $ExpiringCredentials = Get-ExpiringCredentials

    # Build HTML body
    $bodyHtml = New-CredentialReportHtml `
        -ExpirationThresholdDays $ExpirationThresholdDays `
        -ExpiringCredentials $ExpiringCredentials `
        -AppRegistrationsData $AppRegistrationsData `
        -EnterpriseAppsData $EnterpriseAppsData

    # Build Subject
    $subject = [string]::Format($cfg.MailSubject, $ExpirationThresholdDays)

    # Send Mail
    Send-HtmlMail `
        -SmtpServer $cfg.SmtpServer `
        -SmtpPort   $cfg.SmtpPort `
        -From       $cfg.MailFrom `
        -To         $cfg.MailTo `
        -Subject    $subject `
        -BodyHtml   $bodyHtml

}
finally {
    Disconnect-GraphSafely
}