# GuestReport.psm1

Add-Type -AssemblyName System.Web

function Get-InactiveGuestReport {
    param(
        [Parameter(Mandatory)][int]$InactiveDays,
        [string[]]$ExcludeUpns = @()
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

    # Apply UPN exclusions
    if ($ExcludeUpns -and $ExcludeUpns.Count -gt 0) {
        $Guests = $Guests | Where-Object { $ExcludeUpns -notcontains $_.UserPrincipalName }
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
        [Parameter(Mandatory)][System.Collections.IEnumerable]$Report,
        [Parameter(Mandatory)][string]$TenantId,
        [Parameter(Mandatory)][string]$ScriptName,
        [Parameter(Mandatory)][string]$ScriptVersion,
        [Parameter(Mandatory)][string]$MachineName,
        [Parameter(Mandatory)][string]$LogoUrl
    )

    # Compute summary values
    $count           = ($Report | Measure-Object).Count
    $inactiveValues  = $Report | Select-Object -ExpandProperty InactiveDays
    $oldestInactivity   = ($inactiveValues | Measure-Object -Maximum).Maximum
    $mostRecentInactivity = ($inactiveValues | Measure-Object -Minimum).Minimum

    # Build table rows with HTML encoding
    $rows = foreach ($item in $Report) {
        $displayName       = [System.Web.HttpUtility]::HtmlEncode($item.DisplayName)
        $upn               = [System.Web.HttpUtility]::HtmlEncode($item.UserPrincipalName)
        $lastSignInEncoded = if ($item.LastSignInDate) {
            [System.Web.HttpUtility]::HtmlEncode($item.LastSignInDate.ToString("yyyy-MM-dd HH:mm"))
        } else { "🚫 Never signed in" }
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

    $rowsHtml  = ($rows -join "`n")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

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
    .summary {
        background-color: #f5f8ff;
        border: 1px solid #d0ddff;
        padding: 8px 10px;
        margin-bottom: 10px;
        font-size: 12px;
    }
    .summary ul {
        margin: 4px 0 0 18px;
        padding: 0;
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
    .actions {
        font-size: 11px;
        color: #444444;
        margin-top: 4px;
        margin-bottom: 12px;
    }
    .actions ul {
        margin: 4px 0 0 18px;
        padding: 0;
    }
</style>
</head>
<body>

<table class='header-table'>
    <tr>
        <td class='logo-cell'>
            <img src='$LogoUrl' alt='Logo' />
        </td>
        <td class='title-cell'>
            Microsoft Entra ID<br/>Inactive Guest Accounts Report
        </td>
    </tr>
</table>

<hr />

<div class='summary'>
    <strong>Summary</strong>
    <ul>
        <li>Total guest accounts inactive more than <strong>$InactiveDays</strong> days: <strong>$count</strong></li>
        <li>Oldest inactivity: <strong>$oldestInactivity</strong> days</li>
        <li>Most recent inactivity: <strong>$mostRecentInactivity</strong> days</li>
    </ul>
</div>

<p>Entra ID guest accounts inactive for more than <strong>$InactiveDays days</strong>.</p>
<p><strong>Total:</strong> $count</p>

<p class='legend'>
    Legend: 👤 Guest user &nbsp;&nbsp; ⏱️ Last Sign-in &nbsp;&nbsp; 📅 Creation Date &nbsp;&nbsp; 🚫 Never signed in
</p>

<div class='actions'>
    <strong>Suggested actions:</strong>
    <ul>
        <li>Review long inactive guest accounts with the relevant data/application owners.</li>
        <li>Remove guest accounts that are no longer required for business purposes.</li>
        <li>Pay special attention to accounts that 🚫 never signed in.</li>
    </ul>
</div>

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
    Report generated on $timestamp by <strong>$ScriptName</strong> (v$ScriptVersion) running on <strong>$MachineName</strong><br/>
    Tenant ID: <code>$TenantId</code>
</p>

</body>
</html>
"@

    return $html
}

Export-ModuleMember -Function Get-InactiveGuestReport, New-GuestReportHtml