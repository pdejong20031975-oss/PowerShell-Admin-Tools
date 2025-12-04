# GuestReport.psm1

Add-Type -AssemblyName System.Web

function Get-InactiveGuestReport {
    param(
        [Parameter(Mandatory)][int]$InactiveDays
    )

    $CutoffDate = (Get-Date).AddDays(-$InactiveDays)

    try {
        $Guests = Get-MgUser -Filter "userType eq 'Guest'" `
            -Property Id, DisplayName, UserPrincipalName, CreatedDateTime, SignInActivity `
            -All
    }
    catch {
        return $null
    }

    if (-not $Guests) {
        return $null
    }

    $InactiveGuests = $Guests | Where-Object {
        $LastSignIn = $_.SignInActivity.LastSignInDateTime
        if ($LastSignIn) {
            $LastSignIn -lt $CutoffDate
        }
        else {
            $_.CreatedDateTime -lt $CutoffDate
        }
    }

    if (-not $InactiveGuests -or $InactiveGuests.Count -eq 0) {
        return $null
    }

    $Report =
        $InactiveGuests |
        Select-Object `
            DisplayName,
            UserPrincipalName,
            @{Name = "LastSignInDate"; Expression = {
                if ($_.SignInActivity.LastSignInDateTime) {
                    $_.SignInActivity.LastSignInDateTime.ToLocalTime()
                }
                else { $null }
            }},
            @{Name = "InactiveDays"; Expression = {
                $LastActivity = if ($_.SignInActivity.LastSignInDateTime) {
                    $_.SignInActivity.LastSignInDateTime
                }
                else { $_.CreatedDateTime }

                [int]((Get-Date) - $LastActivity).TotalDays
            }},
            @{Name = "LastActivitySource"; Expression = {
                if ($_.SignInActivity.LastSignInDateTime) { "Last Sign-in" } else { "Creation Date" }
            }},
            CreatedDateTime |
        Sort-Object InactiveDays

    return $Report
}

function New-GuestReportHtml {
    param(
        [Parameter(Mandatory)][int]$InactiveDays,
        [Parameter(Mandatory)][System.Collections.IEnumerable]$Report
    )

    # Build table rows with HTML encoding
    $rows = foreach ($item in $Report) {
        $displayName       = [System.Web.HttpUtility]::HtmlEncode($item.DisplayName)
        $upn               = [System.Web.HttpUtility]::HtmlEncode($item.UserPrincipalName)
        $lastSignInEncoded = if ($item.LastSignInDate) {
            [System.Web.HttpUtility]::HtmlEncode($item.LastSignInDate.ToString("yyyy-MM-dd HH:mm"))
        } else { "Never" }
        $rowInactiveDays   = [System.Web.HttpUtility]::HtmlEncode($item.InactiveDays)
        $lastSourceRaw     = $item.LastActivitySource
        $lastSourceIcon    = switch ($lastSourceRaw) {
            "Last Sign-in" { "⏱️" }
            "Creation Date" { "📅" }
            default { "" }
        }
        $lastSource        = [System.Web.HttpUtility]::HtmlEncode($lastSourceRaw)
        $createdEncoded    = if ($item.CreatedDateTime) {
            [System.Web.HttpUtility]::HtmlEncode($item.CreatedDateTime.ToString("yyyy-MM-dd"))
        } else { "" }

@"
<tr>
    <td>👤 $displayName</td>
    <td>$upn</td>
    <td>$lastSignInEncoded</td>
    <td style='text-align:right;'>$rowInactiveDays</td>
    <td>$lastSourceIcon $lastSource</td>
    <td>$createdEncoded</td>
</tr>
"@
    }

    $rowsHtml = ($rows -join "`n")
    $count    = ($Report | Measure-Object).Count

    $html = @"
<html>
<head>
<meta charset='utf-8' />
<style>
    body {
        font-family: Segoe UI, Arial, sans-serif;
        font-size: 12px;
        color: #333333;
    }
    .header-table {
        width: 100%;
        border-collapse: collapse;
        margin-bottom: 10px;
    }
    .header-table td {
        border: none;
        vertical-align: middle;
        padding: 0;
    }
    .logo-cell img {
        height: 40px;
    }
    .title-cell {
        text-align: right;
        font-size: 18px;
        font-weight: 600;
        color: #222222;
    }
    h2 {
        font-size: 16px;
        margin-bottom: 4px;
        color: #333333;
    }
    .data-table {
        border-collapse: collapse;
        width: 100%;
        margin-top: 8px;
        margin-bottom: 20px;
    }
    .data-table th,
    .data-table td {
        border: 1px solid #cccccc;
        padding: 4px 6px;
        vertical-align: top;
        font-size: 12px;
    }
    .data-table th {
        background-color: #f2f2f2;
        text-align: left;
        font-weight: 600;
    }
    .data-table tr:nth-child(even) {
        background-color: #fafafa;
    }
    .data-table tr:hover {
        background-color: #f1f7ff;
    }
    .footer {
        font-size: 11px;
        color: #777777;
        margin-top: 16px;
    }
    .legend {
        font-size: 11px;
        color: #666666;
        margin-top: 8px;
        margin-bottom: 12px;
    }
</style>
</head>
<body>

<table class='header-table'>
    <tr>
        <td class='logo-cell'>
            <img src='https://www.syntess.nl/App_Skins/Syntess/imgs/sprite-dark.svg' alt='Syntess Software' />
        </td>
        <td class='title-cell'>
            Microsoft Entra ID<br/>Inactive Guest Accounts Report
        </td>
    </tr>
</table>

<hr />

<p>Entra ID guest accounts inactive for more than <strong>$InactiveDays days</strong>.</p>
<p><strong>Total:</strong> $count</p>

<p class='legend'>
    Legend: 👤 Guest user &nbsp;&nbsp; ⏱️ Last Sign-in &nbsp;&nbsp; 📅 Creation Date
</p>

<table class='data-table'>
    <thead>
        <tr>
            <th>👤 Display Name</th>
            <th>User Principal Name</th>
            <th>Last Sign-in Date</th>
            <th>Inactive Days</th>
            <th>Last Activity Source</th>
            <th>Created Date</th>
        </tr>
    </thead>
    <tbody>
        $rowsHtml
    </tbody>
</table>

<p class='footer'>
    Report generated on $(Get-Date -Format "yyyy-MM-dd HH:mm") using certificate-based app-only Graph authentication.
</p>

</body>
</html>
"@

    return $html
}

Export-ModuleMember -Function Get-InactiveGuestReport, New-GuestReportHtml