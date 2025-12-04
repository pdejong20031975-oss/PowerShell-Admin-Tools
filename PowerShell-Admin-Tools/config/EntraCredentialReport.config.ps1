# EntraCredentialReport.config.ps1
# Alle instelbare waarden voor beide rapporten

$Global:EntraReportConfig = @{
    # Service Principal / App Registration
    TenantId   = "0fba1f23-7c33-450f-b7fc-fc6017d889bc"
    ClientId   = "b2116244-549b-42e6-adbb-55bfb6bf6071"
    Thumbprint = "74C11EC7C8D5477D9C7AF2D9E8C0D0637EA9BEC9"

    # Credential rapport logica
    ExpirationThresholdDays = 30
    MailSubject             = "Entra ID Credential Report: Expiring within {0} Days"

    # Guest rapport logica
    InactiveDays       = 90
    GuestMailSubject   = "Entra ID Guest Report (inactive > {0} days)"

    # SMTP
    SmtpServer  = "syntess-nl.mail.protection.outlook.com"
    SmtpPort    = 25
    MailFrom    = "entra@syntess.nl"
    MailTo      = "ict@syntess.nl"
}