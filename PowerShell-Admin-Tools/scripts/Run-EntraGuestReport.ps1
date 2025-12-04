# Run-EntraGuestReport.ps1

$basePath = Split-Path -Parent $PSScriptRoot

# Load config
. (Join-Path $basePath "config\EntraCredentialReport.config.ps1")

# Load modules
Import-Module (Join-Path $basePath "modules\GraphAuth.psm1")   -Force
Import-Module (Join-Path $basePath "modules\GuestReport.psm1") -Force
Import-Module (Join-Path $basePath "modules\MailHelper.psm1")  -Force

$cfg = $Global:EntraReportConfig

# Script metadata for footer
$ScriptName    = Split-Path -Leaf $MyInvocation.MyCommand.Path
$ScriptVersion = $cfg.GuestScriptVersion
$MachineName   = $env:COMPUTERNAME

$InactiveDays = [int]$cfg.InactiveDays
$ExcludeUpns  = $cfg.ExcludeGuestUpns

# Connect Graph (app-only with certificate)
$connected = Connect-GraphWithCertificate -TenantId $cfg.TenantId -ClientId $cfg.ClientId -Thumbprint $cfg.Thumbprint
if (-not $connected) { return }

try {
    # Build report data
    $Report = Get-InactiveGuestReport -InactiveDays $InactiveDays -ExcludeUpns $ExcludeUpns

    if (-not $Report -or ($Report | Measure-Object).Count -eq 0) {
        return
    }

    # Build HTML body
    $bodyHtml = New-GuestReportHtml `
        -InactiveDays   $InactiveDays `
        -Report         $Report `
        -TenantId       $cfg.TenantId `
        -ScriptName     $ScriptName `
        -ScriptVersion  $ScriptVersion `
        -MachineName    $MachineName `
        -LogoUrl        $cfg.LogoUrl

    # Subject
    $subject = [string]::Format($cfg.GuestMailSubject, $InactiveDays)

    # Send mail via Graph
    Send-HtmlMail `
        -From     $cfg.MailFrom `
        -To       $cfg.MailTo `
        -Subject  $subject `
        -BodyHtml $bodyHtml
}
finally {
    Disconnect-GraphSafely
}