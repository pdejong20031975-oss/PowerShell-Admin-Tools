# GraphAuth.psm1

function Connect-GraphWithCertificate {
    param(
        [Parameter(Mandatory)][string]$TenantId,
        [Parameter(Mandatory)][string]$ClientId,
        [Parameter(Mandatory)][string]$Thumbprint
    )

    Import-Module Microsoft.Graph.Authentication -ErrorAction SilentlyContinue
    Import-Module Microsoft.Graph.Applications   -ErrorAction SilentlyContinue
    Import-Module Microsoft.Graph.Users          -ErrorAction SilentlyContinue

    try {
        $certPath = "Cert:\LocalMachine\My\$Thumbprint"
        $cert     = Get-Item $certPath
        if (-not $cert) { return $false }

        Connect-MgGraph -TenantId $TenantId -ClientId $ClientId -Certificate $cert | Out-Null
        return $true
    }
    catch {
        return $false
    }
}

function Disconnect-GraphSafely {
    try {
        Disconnect-MgGraph | Out-Null
    }
    catch { }
}

Export-ModuleMember -Function Connect-GraphWithCertificate, Disconnect-GraphSafely