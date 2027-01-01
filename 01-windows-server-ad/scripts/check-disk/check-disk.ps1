[CmdletBinding()]
param(
    [string[]]$ComputerName,

    [ValidatePattern('^[A-Za-z]$')]
    [string]$DriveLetter = "C",

    [ValidateRange(1, 99)]
    [int]$MinFreePercent = 15
)

if (-not $ComputerName -or $ComputerName.Count -eq 0) {
    $Entered = Read-Host "Enter hostname(s), separated by commas"
    $ComputerName = @($Entered -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

if (-not $ComputerName -or $ComputerName.Count -eq 0) {
    Write-Error "No computer name was entered."
    exit 1
}

$Results = [System.Collections.Generic.List[object]]::new()

foreach ($Computer in $ComputerName) {

    $Row = [PSCustomObject]@{
        Computer    = $Computer
        Drive       = "$($DriveLetter.ToUpper()):"
        SizeGB      = $null
        FreeGB      = $null
        FreePercent = $null
        Status      = $null
        Detail      = $null
    }

    try {
        $Volume = Invoke-Command -ComputerName $Computer -ErrorAction Stop `
            -ArgumentList $DriveLetter -ScriptBlock {
                param($Letter)
                Get-Volume -DriveLetter $Letter -ErrorAction SilentlyContinue
            }

        if ($null -eq $Volume) {
            $Row.Status = "DriveNotFound"
            $Row.Detail = "Computer reachable, but drive $($Row.Drive) does not exist."
        }
        elseif ($Volume.Size -le 0) {
            $Row.Status = "Error"
            $Row.Detail = "Volume reports a size of zero."
        }
        else {
            $RawPercent = ($Volume.SizeRemaining / $Volume.Size) * 100

            $Row.SizeGB      = [math]::Round($Volume.Size / 1GB, 2)
            $Row.FreeGB      = [math]::Round($Volume.SizeRemaining / 1GB, 2)
            $Row.FreePercent = [math]::Round($RawPercent, 1)

            if ($RawPercent -lt $MinFreePercent) {
                $Row.Status = "Low"
                $Row.Detail = "Under $MinFreePercent% free. Clean up disk space."
            }
            else {
                $Row.Status = "OK"
            }
        }
    }
    catch {
        $Row.Status = "Unreachable"
        $Row.Detail = $_.Exception.Message
    }

    $Results.Add($Row)
}

$Results

$Low         = @($Results | Where-Object { $_.Status -eq "Low" }).Count
$Unreachable = @($Results | Where-Object { $_.Status -eq "Unreachable" }).Count
$Other       = @($Results | Where-Object { $_.Status -in "DriveNotFound", "Error" }).Count
$Ok          = @($Results | Where-Object { $_.Status -eq "OK" }).Count

Write-Host "Checked $($Results.Count): OK $Ok, Low $Low, Unreachable $Unreachable, Other $Other"
