# check-disk.ps1

Checks free disk space on one or more remote Windows computers over PowerShell remoting and outputs one result object per computer.

## What it does
- Connects to each computer with `Invoke-Command`
- Reads the volume size and free space for a drive (default `C:`)
- Calculates free space as a percentage
- Gives each computer a status: `OK`, `Low`, `Unreachable`, `DriveNotFound` or `Error`
- Outputs objects, so results can be sorted or exported to CSV

## How to run
```powershell
.\check-disk.ps1 -ComputerName WS01, FS01, DC01
.\check-disk.ps1 -ComputerName WS01, FS01, FAKEPC -MinFreePercent 20 | Export-Csv .\disk-report.csv -NoTypeInformation
```
If `-ComputerName` is left out, it prompts for hostnames separated by commas.

Requirements: Windows PowerShell 5.1, WinRM enabled on the targets (`Enable-PSRemoting`), network access, and an account with admin rights on them.

| Parameter | Default | Meaning |
|---|---|---|
| `-ComputerName` | prompts | One or more hostnames |
| `-DriveLetter` | `C` | Drive to check |
| `-MinFreePercent` | `15` | Below this the status is `Low` |

## Problems and how I fixed them

| Problem | Example | Fix |
|---|---|---|
| Misleading message for an unreachable PC | Running it against a hostname that does not exist showed PowerShell's own error and then also printed "Drive not found". The script never reached the machine, so the second message was wrong | v1.1: wrapped the remote call in `try/catch` with `-ErrorAction Stop`. Now `Unreachable` and `DriveNotFound` are separate statuses |
| Fixed 10 GB threshold | 100 GB free on a 2 TB disk is only 4.9% free, but a fixed 10 GB rule says "OK". The same 10 GB rule on a 60 GB disk is a very different situation | Threshold is now a percentage, set with `-MinFreePercent` |
| Compared rounded values | A drive with 10.004 GB free was rounded to 10.0 and counted as "10 GB or less" | The comparison uses raw bytes. Rounding is for display only |
| One computer at a time | To check three machines I had to run the script three times | `-ComputerName` accepts a list, with one `try/catch` per computer so one dead PC does not stop the rest |
| Text output only | The result was a sentence, so it could not be sorted or exported | It outputs objects (`Computer`, `Drive`, `SizeGB`, `FreeGB`, `FreePercent`, `Status`, `Detail`). `Write-Host` is used only for the summary line |
| C: drive hard-coded | Could not check a data drive | `-DriveLetter` parameter |
| Possible divide by zero | A volume reporting a size of 0 would crash the percentage calculation | Guarded: reported as `Error` |

## Testing

| Test | Result |
|---|---|
| Three real machines return `OK` | Passed |
| `FAKEPC` returns `Unreachable` with the real error in `Detail` | Passed |
| `-MinFreePercent 90` flips everything to `Low` | Passed |
| `-DriveLetter Z` returns `DriveNotFound` | Passed |
| `Export-Csv` produces a readable report | Passed |


## Limitations
- Needs WinRM and admin rights on every target
- Checks one drive per run
- Not tested outside my lab
