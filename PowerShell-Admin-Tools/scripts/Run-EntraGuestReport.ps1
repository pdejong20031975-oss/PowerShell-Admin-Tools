# Run-EntraGuestReport.ps1

$basePath = Split-Path -Parent $PSScriptRoot

# Load Config
. (Join-Path $basePath "config\EntraCredentialReport.config.ps1")

# Load Modules
Import-Module (Join-Path $basePath "modules\GraphAuth.psm1")      -Force
Import-Module (Join-Path $basePath "modules\GuestReport.psm1")    -Force
Import-Module (Join-Path $basePath "modules\MailHelper.psm1")     -Force

$cfg = $Global:EntraReportConfig

$InactiveDays = [int]$cfg.InactiveDays

# Connect Graph
$connected = Connect-GraphWithCertificate -TenantId $cfg.TenantId -ClientId $cfg.ClientId -Thumbprint $cfg.Thumbprint
if (-not $connected) { return }

try {
    # Create report data
    $Report = Get-InactiveGuestReport -InactiveDays $InactiveDays

    if (-not $Report -or ($Report | Measure-Object).Count -eq 0) {
        return
    }

    # Build HTML body
    $bodyHtml = New-GuestReportHtml -InactiveDays $InactiveDays -Report $Report

    # Build Subject
    $subject = [string]::Format($cfg.GuestMailSubject, $InactiveDays)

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