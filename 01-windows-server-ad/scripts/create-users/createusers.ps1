[CmdletBinding(SupportsShouldProcess)]
param()

Import-Module ActiveDirectory -ErrorAction Stop

$CSVPath = "C:\Scripts\build-users.csv"
$LogPath = "C:\Scripts\build-users.log"
$Domain  = "corp.test"

$Departments = @{
    IT = @{
        OU    = "OU=IT,OU=Users,OU=Company A,DC=corp,DC=test"
        Group = "GG_IT"
    }
    HR = @{
        OU    = "OU=HR,OU=Users,OU=Company A,DC=corp,DC=test"
        Group = "GG_HR"
    }
    Finance = @{
        OU    = "OU=Finance,OU=Users,OU=Company A,DC=corp,DC=test"
        Group = "GG_Finance"
    }
    Management = @{
        OU    = "OU=Management,OU=Users,OU=Company A,DC=corp,DC=test"
        Group = "GG_Management"
    }
}

$Created     = 0
$Repaired    = 0
$Skipped     = 0
$Failed      = 0
$WhatIfCount = 0

function Write-Log {
    param([string]$Message)

    $Entry = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $Message"

    Add-Content -Path $LogPath -Value $Entry -WhatIf:$false

    Write-Host $Entry
}

Write-Log "========== Run started (WhatIf: $WhatIfPreference) =========="

$GroupMembers    = @{}
$PreflightFailed = $false

foreach ($DeptName in $Departments.Keys) {

    $Config = $Departments[$DeptName]

    try {
        $null = Get-ADOrganizationalUnit -Identity $Config.OU -ErrorAction Stop

        $Group = Get-ADGroup -Identity $Config.Group -ErrorAction Stop

        if ($Group.GroupScope -ne "Global" -or $Group.GroupCategory -ne "Security") {
            throw "Group $($Config.Group) is not a Global Security group."
        }

        $GroupMembers[$DeptName] = @(
            Get-ADGroupMember -Identity $Group -ErrorAction Stop |
            Select-Object -ExpandProperty DistinguishedName
        )
    }
    catch {
        Write-Log "FATAL (pre-flight, $DeptName): $($_.Exception.Message)"
        $PreflightFailed = $true
    }
}

if ($PreflightFailed) {
    Write-Log "Pre-flight failed. Nothing was changed."
    return
}

try {
    $Users = @(Import-Csv -Path $CSVPath -ErrorAction Stop)

    if ($Users.Count -eq 0) {
        throw "CSV contains no users."
    }

    $RequiredColumns = @("FirstName", "LastName", "SamAccountName", "Department")

    foreach ($Column in $RequiredColumns) {
        if ($Column -notin $Users[0].PSObject.Properties.Name) {
            throw "Missing CSV column: $Column"
        }
    }
}
catch {
    Write-Log "FATAL: $($_.Exception.Message)"
    return
}

$Password = Read-Host "Enter initial password for new users" -AsSecureString

$SeenUsers = @{}

foreach ($User in $Users) {

    try {
        $Username   = "$($User.SamAccountName)".Trim()
        $Department = "$($User.Department)".Trim()

        if (
            [string]::IsNullOrWhiteSpace($User.FirstName) -or
            [string]::IsNullOrWhiteSpace($User.LastName) -or
            [string]::IsNullOrWhiteSpace($Username) -or
            [string]::IsNullOrWhiteSpace($Department)
        ) {
            throw "One or more required fields are empty."
        }

        if ($Username -notmatch '^[a-zA-Z0-9._-]{1,20}$') {
            throw "Invalid SamAccountName: $Username"
        }

        if ($SeenUsers.ContainsKey($Username)) {
            throw "Duplicate username in CSV: $Username"
        }

        $SeenUsers[$Username] = $true

        if (-not $Departments.ContainsKey($Department)) {
            throw "Unknown department: $Department"
        }

        $Config = $Departments[$Department]

        $ExistingUser = Get-ADUser -Filter "SamAccountName -eq '$Username'" -ErrorAction Stop

        if ($ExistingUser) {

            $IsMember = $GroupMembers[$Department] -contains $ExistingUser.DistinguishedName

            if (-not $IsMember) {

                if ($PSCmdlet.ShouldProcess($Username, "Add to $($Config.Group)")) {

                    Add-ADGroupMember `
                        -Identity $Config.Group `
                        -Members $ExistingUser `
                        -ErrorAction Stop

                    $Repaired++
                    Write-Log "REPAIRED: $Username added to $($Config.Group)"
                }
                else {
                    $WhatIfCount++
                    Write-Log "WHATIF: Would add $Username to $($Config.Group)"
                }
            }
            else {
                $Skipped++
                Write-Log "SKIPPED: $Username already exists and has correct group membership"
            }

            continue
        }

        $UPN = "$Username@$Domain"

        if ($PSCmdlet.ShouldProcess($Username, "Create account and add to $($Config.Group)")) {

            New-ADUser `
                -Name "$($User.FirstName) $($User.LastName)" `
                -GivenName $User.FirstName `
                -Surname $User.LastName `
                -SamAccountName $Username `
                -UserPrincipalName $UPN `
                -Department $Department `
                -Path $Config.OU `
                -AccountPassword $Password `
                -Enabled $true `
                -ChangePasswordAtLogon $true `
                -ErrorAction Stop

            $NewUser = Get-ADUser -Identity $Username -ErrorAction Stop

            Add-ADGroupMember `
                -Identity $Config.Group `
                -Members $NewUser `
                -ErrorAction Stop

            $Created++
            Write-Log "CREATED: $Username ($Department), added to $($Config.Group)"
        }
        else {
            $WhatIfCount++
            Write-Log "WHATIF: Would create $Username in $Department and add to $($Config.Group)"
        }
    }
    catch {
        $Failed++
        Write-Log "FAILED: $($User.SamAccountName) - $($_.Exception.Message)"
    }
}

Write-Log "========== PROVISIONING SUMMARY =========="
Write-Log "Created:  $Created"
Write-Log "Repaired: $Repaired"
Write-Log "Skipped:  $Skipped"
Write-Log "Failed:   $Failed"
Write-Log "WhatIf:   $WhatIfCount"
Write-Log "Provisioning finished."
