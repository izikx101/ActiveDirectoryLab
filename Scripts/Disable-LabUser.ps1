# Disable-LabUser.ps1 - offboards one person: disables the account,
# removes its groups, and moves it to the Disabled Users OU
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = "High")]
param(
    [Parameter(Mandatory)][string]$Identity,
    [string]$LogPath = "C:\Scripts\offboarding.log"
)

$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

function Write-Log([string]$Message) {
    $tag  = if ($WhatIfPreference) { "PREVIEW " } else { "" }
    $line = "{0}  {1}{2}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $tag, $Message
    Write-Host $line
    Add-Content -Path $LogPath -Value $line -WhatIf:$false -Confirm:$false
}

$domain   = Get-ADDomain
$targetOU = "OU=Disabled Users,$($domain.DistinguishedName)"
$admin    = $env:USERNAME

try {
    $user   = Get-ADUser -Identity $Identity -Properties MemberOf, adminCount
    $sam    = $user.SamAccountName
    $groups = @($user.MemberOf)
    $names  = @($groups | ForEach-Object { ($_ -split ",")[0] -replace "^CN=", "" })

    # Safety checks: never offboard yourself or an admin account
    if ($sam -eq $admin) { throw "that is the account you are signed in with" }
    $protected = "Domain Admins", "Enterprise Admins", "Schema Admins", "Administrators"
    if ($user.adminCount -eq 1 -or ($names | Where-Object { $_ -in $protected })) {
        throw "this is an admin account, so offboard it by hand"
    }

    # Already done? Stop here, so the record of their old groups isn't overwritten
    if (-not $user.Enabled -and $user.DistinguishedName -like "*,$targetOU" -and -not $names.Count) {
        Write-Log "SKIPPED $sam - already offboarded"
        return
    }

    $list = if ($names.Count) { $names -join ", " } else { "none" }
    Write-Host "Account:  $($user.Name) ($sam)"
    Write-Host "Location: $($user.DistinguishedName)"
    Write-Host "Groups:   $list"

    if ($PSCmdlet.ShouldProcess($sam, "Disable, remove groups ($list), move to Disabled Users")) {
        # Disable first, so access stops even if a later step fails
        Disable-ADAccount -Identity $user.ObjectGUID -Confirm:$false
        Write-Log "DISABLED $sam (by $admin)"

        foreach ($g in $groups) {
            Remove-ADGroupMember -Identity $g -Members $user.ObjectGUID -Confirm:$false
            Write-Log "REMOVED $sam from $(($g -split ',')[0] -replace '^CN=', '')"
        }

        $note = "Offboarded $(Get-Date -Format 'yyyy-MM-dd') by $admin. Groups were: $list"
        Set-ADUser -Identity $user.ObjectGUID -Description $note -Confirm:$false

        if ($user.DistinguishedName -notlike "*,$targetOU") {
            Move-ADObject -Identity $user.ObjectGUID -TargetPath $targetOU -Confirm:$false
            Write-Log "MOVED $sam to Disabled Users"
        }
        Write-Log "DONE offboarding $($user.Name)"
    }
}
catch {
    Write-Log "FAILED $Identity - $($_.Exception.Message)"
}