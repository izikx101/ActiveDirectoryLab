# New-LabUsers.ps1 - creates Active Directory accounts from a CSV of new hires
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$CsvPath = "C:\Scripts\newhires.csv",
    [string]$LogPath = "C:\Scripts\onboarding.log",
    [int]$First = 0   # 0 = everyone; 1 = only the first person, for testing
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

function Write-Log([string]$Message) {
    $tag  = if ($WhatIfPreference) { "PREVIEW " } else { "" }
    $line = "{0}  {1}{2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $tag, $Message
    Write-Host $line
    Add-Content -Path $LogPath -Value $line -WhatIf:$false
}

$domain = Get-ADDomain
$people = @(Import-Csv -Path $CsvPath)
if ($First -gt 0) { $people = @($people | Select-Object -First $First) }

# Ask for a temporary password, and check it before creating anyone
$password = $null
if (-not $WhatIfPreference) {
    $password = Read-Host "Temporary password for new accounts" -AsSecureString
    $plain = [System.Net.NetworkCredential]::new("", $password).Password
    $min   = (Get-ADDefaultDomainPasswordPolicy).MinPasswordLength
    $types = @("[a-z]", "[A-Z]", "[0-9]", "[^a-zA-Z0-9]" | Where-Object { $plain -cmatch $_ }).Count
    $plain = $null
    if ($password.Length -lt $min -or $types -lt 3) {
        throw "Use at least $min characters, with 3 of: lowercase, uppercase, numbers, symbols."
    }
}

$created = 0; $skipped = 0; $failed = 0

foreach ($p in $people) {
    $name = "$($p.FirstName) $($p.LastName)".Trim()
    $sam  = "$($p.FirstName).$($p.LastName)".ToLower() -replace "[^a-z0-9.\-]", ""
    $ou   = "OU=$($p.Department),$($domain.DistinguishedName)"

    try {
        if (-not $p.FirstName -or -not $p.LastName) { throw "first or last name is missing" }
        if ($p.Department -notin "IT", "HR", "Finance") { throw "unknown department '$($p.Department)'" }
        if ($sam.Length -gt 20) { throw "sign-in name '$sam' is over 20 characters" }

        if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
            Write-Log "SKIPPED $name - $sam already exists"
            $skipped++
            continue
        }

        if ($PSCmdlet.ShouldProcess($sam, "Create in $ou and add to GG-$($p.Department)")) {
            $user = @{
                Name                  = $name
                GivenName             = $p.FirstName
                Surname               = $p.LastName
                DisplayName           = $name
                SamAccountName        = $sam
                UserPrincipalName     = "$sam@$($domain.DNSRoot)"
                Department            = $p.Department
                Title                 = $p.JobTitle
                Path                  = $ou
                AccountPassword       = $password
                ChangePasswordAtLogon = $true
                Enabled               = $true
            }
            New-ADUser @user
            Add-ADGroupMember -Identity "GG-$($p.Department)" -Members $sam
            Write-Log "CREATED $name ($sam) in $($p.Department), added to GG-$($p.Department)"
            $created++
        }
    }
    catch {
        Write-Log "FAILED $name - $($_.Exception.Message)"
        $failed++
    }
}

Write-Log "Done. Created: $created  Skipped: $skipped  Failed: $failed"