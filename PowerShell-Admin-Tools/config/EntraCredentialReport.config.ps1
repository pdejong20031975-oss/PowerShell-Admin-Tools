# EntraCredentialReport.config.ps1
# All configurable values for both reports

$Global:EntraReportConfig = @{
    # Service Principal / App Registration
    TenantId   = ""
    ClientId   = ""
    Thumbprint = ""

    # Branding
    LogoUrl    = ""

    # Credential report logic
    ExpirationThresholdDays = 30
    MailSubject             = "Entra ID Credential Report: Expiring within {0} Days"

    # Guest report logic
    InactiveDays     = 90
    GuestMailSubject = "Entra ID Guest Report (inactive > {0} days)"

    # Exclusions
    # UPNs of guest accounts that should always be ignored by the guest report
    ExcludeGuestUpns = @(
        # "service-account@partner.com"
    )

    # App IDs (client IDs) that should always be ignored by the credential report
    ExcludeAppIds = @(
        # "00000000-0000-0000-0000-000000000000"
    )

    # Script versions (for footer / traceability)
    CredentialScriptVersion = "1.0.0"
    GuestScriptVersion      = "1.0.0"

    # Mail (Graph-based)
    MailFrom = ""
    MailTo   = ""
}