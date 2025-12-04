# CredentialReport.psm1

# Module-scope container for expiring credentials
if (-not $script:ExpiringCredentials) {
    $script:ExpiringCredentials = [System.Collections.ArrayList]@()
}

function Get-CredentialSummary {
    param(
        [Parameter(Mandatory)] $AppObject,          # Application or ServicePrincipal
        [Parameter(Mandatory)][string]$ObjectType,  # "App Registration" / "Enterprise App"
        [Parameter(Mandatory)][datetime]$ExpirationCutoffDate,
        [Parameter(Mandatory)][int]$ExpirationThresholdDays
    )

    $AllCredentials     = [System.Collections.ArrayList]@()
    $EarliestExpiryDays = $null

    # Certificates (KeyCredentials)
    if ($AppObject.KeyCredentials) {
        foreach ($KeyCred in $AppObject.KeyCredentials) {
            if ($KeyCred.EndDateTime) {
                $DaysLeft = ($KeyCred.EndDateTime - (Get-Date)).Days

                [void]$AllCredentials.Add([PSCustomObject]@{
                    Type      = 'Certificate'
                    StartDate = $KeyCred.StartDateTime
                    EndDate   = $KeyCred.EndDateTime
                    DaysLeft  = $DaysLeft
                })

                if ($null -eq $EarliestExpiryDays -or $DaysLeft -lt $EarliestExpiryDays) {
                    $EarliestExpiryDays = $DaysLeft
                }

                if ($KeyCred.EndDateTime -lt $ExpirationCutoffDate) {
                    [void]$script:ExpiringCredentials.Add([PSCustomObject]@{
                        ObjectType = $ObjectType
                        AppName    = $AppObject.displayName
                        Type       = "Certificate"
                        EndDate    = $KeyCred.EndDateTime.ToString("yyyy-MM-dd")
                        DaysLeft   = $DaysLeft
                    })
                }
            }
        }
    }

    # Secrets (PasswordCredentials)
    if ($AppObject.PasswordCredentials) {
        foreach ($PassCred in $AppObject.PasswordCredentials) {
            if ($PassCred.EndDateTime) {
                $DaysLeft = ($PassCred.EndDateTime - (Get-Date)).Days

                [void]$AllCredentials.Add([PSCustomObject]@{
                    Type      = 'Secret'
                    StartDate = $PassCred.StartDateTime
                    EndDate   = $PassCred.EndDateTime
                    DaysLeft  = $DaysLeft
                })

                if ($null -eq $EarliestExpiryDays -or $DaysLeft -lt $EarliestExpiryDays) {
                    $EarliestExpiryDays = $DaysLeft
                }

                if ($PassCred.EndDateTime -lt $ExpirationCutoffDate) {
                    [void]$script:ExpiringCredentials.Add([PSCustomObject]@{
                        ObjectType = $ObjectType
                        AppName    = $AppObject.displayName
                        Type       = "Secret"
                        EndDate    = $PassCred.EndDateTime.ToString("yyyy-MM-dd")
                        DaysLeft   = $DaysLeft
                    })
                }
            }
        }
    }

    if ($AllCredentials.Count -eq 0) {
        return $null
    }

    # Newest credential determines overall status
    $NewestCred     = $AllCredentials | Sort-Object StartDate -Descending | Select-Object -First 1
    $NewestDaysLeft = $NewestCred.DaysLeft

    $StatusClass = 'valid'
    if ($NewestDaysLeft -lt 0) {
        $StatusClass = 'expired'
    }
    elseif ($NewestDaysLeft -le $ExpirationThresholdDays) {
        $StatusClass = 'soon-to-expire'
    }

    return [PSCustomObject]@{
        'App Name'                      = $AppObject.displayName
        'App ID'                        = $AppObject.appId
        'Object ID'                     = $AppObject.id
        'Credential Count'              = $AllCredentials.Count
        'Newest Credential Type'        = $NewestCred.Type
        'Newest Credential Expiry Date' = $NewestCred.EndDate.ToString("yyyy-MM-dd")
        'Newest Credential Days Until'  = $NewestDaysLeft
        'StatusClass'                   = $StatusClass
    }
}

function Get-ExpiringCredentials {
    return $script:ExpiringCredentials
}

function New-CustomHtmlTable {
    param(
        [Parameter(Mandatory)][System.Collections.ArrayList]$Data,
        [Parameter(Mandatory)][string]$Title
    )

    $SortedData = $Data | Sort-Object 'Newest Credential Days Until'
    $HtmlRows   = ""

    $Header = "<tr>"
    $Properties = @(
        'App Name',
        'App ID',
        'Object ID',
        'Portal Link',
        'Credential Count',
        'Newest Credential Type',
        'Newest Credential Expiry Date',
        'Newest Credential Days Until'
    )

    foreach ($prop in $Properties) {
        switch ($prop) {
            'App Name' {
                $Header += "<th>📦 $prop</th>"
            }
            'Newest Credential Type' {
                $Header += "<th>🔐 $prop</th>"
            }
            'Newest Credential Expiry Date' {
                $Header += "<th>📅 $prop</th>"
            }
            'Newest Credential Days Until' {
                $Header += "<th>⏳ $prop</th>"
            }
            default {
                $Header += "<th>$prop</th>"
            }
        }
    }
    $Header += "</tr>"

    foreach ($Item in $SortedData) {
        $StatusClass = $Item.StatusClass
        $ObjectId    = $Item.'Object ID'
        $AppId       = $Item.'App ID'

        if ($Title.Contains("App Registrations")) {
            $Url        = "https://entra.microsoft.com/#view/Microsoft_AAD_RegisteredApps/ApplicationMenuBlade/~/Overview/appId/$AppId/isMSAApp~/false?Microsoft_AAD_IAM_legacyAADRedirect=true"
            $PortalLink = "<a href='$Url' target='_blank'>View App Reg</a>"
        }
        else {
            $Url        = "https://entra.microsoft.com/#view/Microsoft_AAD_IAM/ApplicationMenuBlade/~/Overview/appId/$AppId/objectId/$ObjectId"
            $PortalLink = "<a href='$Url' target='_blank'>View Ent App</a>"
        }

        # Determine type icon
        $type = $Item.'Newest Credential Type'
        $typeIcon = switch ($type) {
            'Certificate' { '📜' }
            'Secret'      { '🔑' }
            default       { '' }
        }

        # Determine status icon
        $statusIcon = switch ($StatusClass) {
            'expired'        { '❌' }
            'soon-to-expire' { '⚠️' }
            'valid'          { '✅' }
            default          { '' }
        }

        $HtmlRows += "<tr>"
        $HtmlRows += "<td>🧩 $($Item.'App Name')</td>"
        $HtmlRows += "<td>$AppId</td>"
        $HtmlRows += "<td>$ObjectId</td>"
        $HtmlRows += "<td>$PortalLink</td>"
        $HtmlRows += "<td style='text-align:right;'>$($Item.'Credential Count')</td>"
        $HtmlRows += "<td>$typeIcon $type</td>"
        $HtmlRows += "<td class='$StatusClass'>$statusIcon $($Item.'Newest Credential Expiry Date')</td>"
        $HtmlRows += "<td class='$StatusClass' style='text-align:right;'>$statusIcon $($Item.'Newest Credential Days Until')</td>"
        $HtmlRows += "</tr>"
    }

    $tableHtml = @"
<h3>$Title ($($Data.Count) apps)</h3>
<table class='data-table'>
<thead>
$Header
</thead>
<tbody>
$HtmlRows
</tbody>
</table>
"@

    return $tableHtml
}

function New-CredentialReportHtml {
    param(
        [Parameter(Mandatory)][int]$ExpirationThresholdDays,
        [Parameter(Mandatory)][System.Collections.ArrayList]$ExpiringCredentials,
        [Parameter(Mandatory)][System.Collections.ArrayList]$AppRegistrationsData,
        [Parameter(Mandatory)][System.Collections.ArrayList]$EnterpriseAppsData,
        [Parameter(Mandatory)][string]$TenantId,
        [Parameter(Mandatory)][string]$ScriptName,
        [Parameter(Mandatory)][string]$ScriptVersion,
        [Parameter(Mandatory)][string]$MachineName,
        [Parameter(Mandatory)][string]$LogoUrl
    )

    # Combine all app rows
    $allRows = @()
    if ($AppRegistrationsData) { $allRows += $AppRegistrationsData }
    if ($EnterpriseAppsData)   { $allRows += $EnterpriseAppsData }

    $totalApps   = $allRows.Count
    $expiredApps = ($allRows | Where-Object { $_.StatusClass -eq 'expired' }).Count
    $soonApps    = ($allRows | Where-Object { $_.StatusClass -eq 'soon-to-expire' }).Count
    $validApps   = ($allRows | Where-Object { $_.StatusClass -eq 'valid' }).Count

    $AlertStatus = "<p class='ok'>✅ No critical credentials found expiring within $ExpirationThresholdDays days.</p>"

    if ($ExpiringCredentials.Count -gt 0 -or $expiredApps -gt 0 -or $soonApps -gt 0) {
        $AlertStatus = "<p class='critical'>⚠️ CRITICAL ALERT: Found credentials that are expired or expiring within $ExpirationThresholdDays days!</p>"
    }

    # Critical focus: expired
    $criticalExpiredHtml = ""
    if ($expiredApps -gt 0) {
        $expiredTop = $allRows |
            Where-Object { $_.StatusClass -eq 'expired' } |
            Sort-Object 'Newest Credential Days Until' |
            Select-Object -First 10

        if ($expiredTop.Count -gt 0) {
            $rowsExpired = foreach ($item in $expiredTop) {
@"
<tr>
    <td>🧩 $($item.'App Name')</td>
    <td>$($item.'App ID')</td>
    <td>$($item.'Newest Credential Type')</td>
    <td>$($item.'Newest Credential Expiry Date')</td>
    <td style='text-align:right;'>$($item.'Newest Credential Days Until')</td>
</tr>
"@
            }

$criticalExpiredHtml = @"
<h3>Top expired applications (by newest credential)</h3>
<table class='data-table mini'>
<thead>
<tr>
    <th>📦 App Name</th>
    <th>App ID</th>
    <th>🔐 Type</th>
    <th>📅 Expiry Date</th>
    <th>⏳ Days Until</th>
</tr>
</thead>
<tbody>
$($rowsExpired -join "`n")
</tbody>
</table>
"@
        }
    }

    # Critical focus: soon-to-expire
    $criticalSoonHtml = ""
    if ($soonApps -gt 0) {
        $soonTop = $allRows |
            Where-Object { $_.StatusClass -eq 'soon-to-expire' } |
            Sort-Object 'Newest Credential Days Until' |
            Select-Object -First 10

        if ($soonTop.Count -gt 0) {
            $rowsSoon = foreach ($item in $soonTop) {
@"
<tr>
    <td>🧩 $($item.'App Name')</td>
    <td>$($item.'App ID')</td>
    <td>$($item.'Newest Credential Type')</td>
    <td>$($item.'Newest Credential Expiry Date')</td>
    <td style='text-align:right;'>$($item.'Newest Credential Days Until')</td>
</tr>
"@
            }

$criticalSoonHtml = @"
<h3>Top soon-to-expire applications (by newest credential)</h3>
<table class='data-table mini'>
<thead>
<tr>
    <th>📦 App Name</th>
    <th>App ID</th>
    <th>🔐 Type</th>
    <th>📅 Expiry Date</th>
    <th>⏳ Days Until</th>
</tr>
</thead>
<tbody>
$($rowsSoon -join "`n")
</tbody>
</table>
"@
        }
    }

    $AppRegTable  = ""
    $EntAppsTable = ""

    if ($AppRegistrationsData.Count -gt 0) {
        $AppRegTable = New-CustomHtmlTable -Data $AppRegistrationsData -Title "App Registrations"
    }

    if ($EnterpriseAppsData.Count -gt 0) {
        $EntAppsTable = New-CustomHtmlTable -Data $EnterpriseAppsData -Title "Enterprise Applications"
    }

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
    h2 {
        font-size: 16px;
        margin-bottom: 4px;
        color: #333333;
    }
    h3 {
        font-size: 14px;
        margin-top: 24px;
        margin-bottom: 6px;
        color: #444444;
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
    .data-table.mini th,
    .data-table.mini td {
        font-size: 11px;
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
    .expired {
        color: #cc0000;
        font-weight: bold;
    }
    .soon-to-expire {
        color: #cc6600;
        font-weight: bold;
    }
    .valid {
        color: #006600;
    }
    .critical {
        color: #cc0000;
        font-weight: bold;
    }
    .ok {
        color: #006600;
        font-weight: bold;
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
    .footer {
        font-size: 11px;
        color: #777777;
        margin-top: 16px;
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
            Microsoft Entra ID<br/>Credential Expiration Report
        </td>
    </tr>
</table>

<hr />

<div class='summary'>
    <strong>Summary</strong>
    <ul>
        <li>Total applications with credentials: <strong>$totalApps</strong></li>
        <li>❌ Applications with <strong>expired</strong> newest credential: <strong>$expiredApps</strong></li>
        <li>⚠️ Applications with newest credential expiring within <strong>$ExpirationThresholdDays</strong> days: <strong>$soonApps</strong></li>
        <li>✅ Applications with healthy newest credential: <strong>$validApps</strong></li>
    </ul>
</div>

$AlertStatus

<p class='legend'>
    Legend: 📜 Certificate &nbsp;&nbsp; 🔑 Secret &nbsp;&nbsp; ✅ Valid &nbsp;&nbsp; ⚠️ Expiring Soon &nbsp;&nbsp; ❌ Expired
</p>

<div class='actions'>
    <strong>Suggested actions:</strong>
    <ul>
        <li>For ❌ expired: renew the credential immediately and verify application functionality.</li>
        <li>For ⚠️ soon-to-expire: schedule renewal within the next $ExpirationThresholdDays days.</li>
        <li>Remove unused applications if they are no longer required.</li>
    </ul>
</div>

<p><strong>Note:</strong> Use the 'Portal Link' column to navigate directly to the application's configuration in the Entra Admin Center. The App ID and Object ID are provided for quick reference/searching.</p>

$criticalExpiredHtml
$criticalSoonHtml

$AppRegTable

$EntAppsTable

<p class='footer'>
    Report generated on $timestamp by <strong>$ScriptName</strong> (v$ScriptVersion) running on <strong>$MachineName</strong><br/>
    Tenant ID: <code>$TenantId</code>
</p>

</body>
</html>
"@

return $html

}

Export-ModuleMember -Function Get-CredentialSummary, Get-ExpiringCredentials, New-CustomHtmlTable, New-CredentialReportHtml