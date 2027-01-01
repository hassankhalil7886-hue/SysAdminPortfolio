

[CmdletBinding()]
param(
    [string]$ComputerName,
    [string]$Path = "C:\CleanupTest",

    [ValidateRange(1, 3650)]
    [int]$OlderThanDays = 30,

    [string]$LogFolder = "C:\CleanupLogs",

    [switch]$DryRun
)

if ($Path -notmatch '^[A-Za-z]:\\') {
    Write-Error "Refused: the path must be a full local path such as C:\CleanupTest, not '$Path'."
    exit 1
}

try {
    $FullPath = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
}
catch {
    Write-Error "Refused: '$Path' is not a valid path. $($_.Exception.Message)"
    exit 1
}

$UnsafePatterns = @(
    '^[A-Za-z]:$',
    '^[A-Za-z]:\\Users$',
    '^[A-Za-z]:\\Windows(\\|$)',
    '^[A-Za-z]:\\Program Files( \(x86\))?(\\|$)',
    '^[A-Za-z]:\\ProgramData(\\|$)'
)

foreach ($Pattern in $UnsafePatterns) {
    if ($FullPath -match $Pattern) {
        Write-Error "Refused: '$FullPath' is a protected location."
        exit 1
    }
}

$Path = $FullPath

if ([string]::IsNullOrWhiteSpace($ComputerName)) {
    $ComputerName = Read-Host "Please enter the hostname of the computer"
}

if ([string]::IsNullOrWhiteSpace($ComputerName)) {
    Write-Error "No computer name was entered."
    exit 1
}

try {
    if (-not (Test-Path -LiteralPath $LogFolder -PathType Container)) {
        New-Item -Path $LogFolder -ItemType Directory -ErrorAction Stop | Out-Null
    }

    $TestFile = Join-Path $LogFolder ".write-test"
    Set-Content -Path $TestFile -Value "test" -ErrorAction Stop
    Remove-Item -Path $TestFile -ErrorAction Stop
}
catch {
    Write-Error "Refused: cannot write to the log folder '$LogFolder'. Nothing was changed. $($_.Exception.Message)"
    exit 1
}

if ($DryRun) {
    Write-Output "DRY RUN: nothing will be deleted."
}

try {
    $Result = Invoke-Command -ComputerName $ComputerName -ErrorAction Stop `
        -ArgumentList $Path, $OlderThanDays, $DryRun.IsPresent -ScriptBlock {

        param($TargetPath, $Days, $Simulate)

        if (-not (Test-Path -LiteralPath $TargetPath -PathType Container)) {
            throw "Folder not found on the remote computer: $TargetPath"
        }

        $Cutoff = (Get-Date).AddDays(-$Days)

        $OldFiles = Get-ChildItem -LiteralPath $TargetPath -Recurse -File `
            -ErrorAction SilentlyContinue -ErrorVariable ScanErrs |
            Where-Object { $_.LastWriteTime -lt $Cutoff }

        $ScanErrors = @($ScanErrs | ForEach-Object { $_.Exception.Message })

        $Records = @(
            foreach ($File in $OldFiles) {

                if ($Simulate) {
                    $Status = "WouldDelete"
                }
                else {
                    try {
                        Remove-Item -LiteralPath $File.FullName -ErrorAction Stop
                        $Status = "Deleted"
                    }
                    catch {
                        $Status = "Failed: $($_.Exception.Message)"
                    }
                }

                [PSCustomObject]@{
                    Path          = $File.FullName
                    SizeBytes     = $File.Length
                    LastWriteTime = $File.LastWriteTime
                    Status        = $Status
                }
            }
        )

        [PSCustomObject]@{
            Records    = $Records
            ScanErrors = $ScanErrors
        }
    }
}
catch {
    Write-Error "Failed on ${ComputerName}: $($_.Exception.Message)"
    exit 1
}

$Records    = @($Result.Records    | Where-Object { $_ })
$ScanErrors = @($Result.ScanErrors | Where-Object { $_ })

if ($ScanErrors.Count -gt 0) {
    Write-Warning "$($ScanErrors.Count) item(s) could not be scanned (access denied or similar). They are listed in the scan-errors file."
}

if ($Records.Count -eq 0) {
    Write-Output "No files older than $OlderThanDays days found in $Path on $ComputerName"
}

$Stamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$Mode  = if ($DryRun) { "DryRun" } else { "Cleanup" }

if ($ScanErrors.Count -gt 0) {
    $ErrorFile = Join-Path $LogFolder "${Mode}_${ComputerName}_${Stamp}_scan-errors.txt"
    $ScanErrors | Set-Content -Path $ErrorFile
    Write-Output "Scan errors saved to $ErrorFile"
}

if ($Records.Count -eq 0) {
    return
}

$Matched = @($Records | Where-Object { $_.Status -in "Deleted", "WouldDelete" })
$Failed  = @($Records | Where-Object { $_.Status -like "Failed*" })
$TotalGB = [math]::Round((($Matched | Measure-Object -Property SizeBytes -Sum).Sum / 1GB), 4)

$LogFile = Join-Path $LogFolder "${Mode}_${ComputerName}_${Stamp}.csv"
$Records | Export-Csv -Path $LogFile -NoTypeInformation -ErrorAction Stop

$Records | Select-Object Path, SizeBytes, LastWriteTime, Status

if ($DryRun) {
    Write-Output "DRY RUN: $($Matched.Count) file(s) would be deleted ($TotalGB GB). Nothing was changed."
}
else {
    Write-Output "Deleted $($Matched.Count) file(s), $($Failed.Count) failed. Total removed: $TotalGB GB"
}

Write-Output "Log saved to $LogFile"
