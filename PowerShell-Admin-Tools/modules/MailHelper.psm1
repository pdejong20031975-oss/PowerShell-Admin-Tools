# MailHelper.psm1

function Send-HtmlMail {
    param(
        [Parameter(Mandatory)][string]$SmtpServer,
        [Parameter(Mandatory)][int]$SmtpPort,
        [Parameter(Mandatory)][string]$From,
        [Parameter(Mandatory)][string]$To,
        [Parameter(Mandatory)][string]$Subject,
        [Parameter(Mandatory)][string]$BodyHtml
    )

    try {
        $mailMessage = New-Object System.Net.Mail.MailMessage
        $mailMessage.From = $From
        $mailMessage.To.Add($To)
        $mailMessage.Subject = $Subject
        $mailMessage.IsBodyHtml = $true
        $mailMessage.Body = $BodyHtml

        $smtpClient = New-Object System.Net.Mail.SmtpClient($SmtpServer, $SmtpPort)
        $smtpClient.EnableSsl = $false   # Port 25 relay

        $smtpClient.Send($mailMessage)
    }
    catch { }
}

Export-ModuleMember -Function Send-HtmlMail