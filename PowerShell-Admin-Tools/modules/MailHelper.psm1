# MailHelper.psm1
# Sends HTML mail using Microsoft Graph (app-only)

Import-Module Microsoft.Graph.Mail -ErrorAction SilentlyContinue

function Send-HtmlMail {
    param(
        [Parameter(Mandatory)][string]$From,
        [Parameter(Mandatory)][string]$To,
        [Parameter(Mandatory)][string]$Subject,
        [Parameter(Mandatory)][string]$BodyHtml
    )

    # Build the Graph message payload
    $mailObject = @{
        Message = @{
            Subject = $Subject
            Body    = @{
                ContentType = "HTML"
                Content     = $BodyHtml
            }
            ToRecipients = @(
                @{
                    EmailAddress = @{
                        Address = $To
                    }
                }
            )
        }
        SaveToSentItems = $false  # change to $true if you want a copy in Sent Items
    }

    try {
        # Uses app-only authentication; the app must have Mail.Send application permission
        Send-MgUserMail -UserId $From -BodyParameter $mailObject
    }
    catch {
        # Swallow or log as needed; currently silent for scheduled task use
    }
}

Export-ModuleMember -Function Send-HtmlMail