# cleanup-old-files.ps1

Deletes files older than a set number of days from a folder on a remote computer. It has a dry-run mode and writes a CSV audit log of everything it touches.

## What it does
1. Refuses unsafe paths: anything that is not a full local path, drive roots, `C:\Users`, `C:\Windows`, `Program Files` and `ProgramData`.
2. Checks the log folder is writable before touching any files.
3. Connects to the remote computer, finds files older than the cutoff and deletes them (or only lists them with `-DryRun`).
4. Writes a CSV log of every file, its size and whether it was deleted or failed.
5. Prints a summary with the total size removed.

## How to run
```powershell
.\cleanup-old-files.ps1 -ComputerName WS01 -DryRun
.\cleanup-old-files.ps1 -ComputerName WS01 -Path C:\CleanupTest -OlderThanDays 30
```
Always run `-DryRun` first and check the CSV.

| Parameter | Default | Meaning |
|---|---|---|
| `-ComputerName` | prompts | Target computer |
| `-Path` | `C:\CleanupTest` | Folder to clean (full local path) |
| `-OlderThanDays` | `30` | Allowed range 1 to 3650 |
| `-LogFolder` | `C:\CleanupLogs` | Where the CSV log is saved, on the machine running the script |
| `-DryRun` | off | List what would be deleted, delete nothing |

Requirements: PowerShell 5.1, WinRM on the target, admin rights.

## Problems and how I fixed them

| Problem | Example | Fix |
|---|---|---|
| No dry run | The first run was the real run. If the path or age was wrong, the files were already gone | Added `-DryRun`. It is passed into the remote script block through `-ArgumentList`, because `-WhatIf` does not carry across `Invoke-Command` by itself. The log status becomes `WouldDelete` |
| A negative or zero day count deletes everything | `-OlderThanDays -5` means every file counts as "older than -5 days", so every file qualified | `[ValidateRange(1, 3650)]` rejects the value before anything runs |
| The age test was off by a day | A file 30.9 days old has `.Days = 30`, so `-gt 30` did not match it | The cutoff is worked out once, `(Get-Date).AddDays(-$Days)`, and files are compared with `LastWriteTime -lt $Cutoff` |
| The log was written after deleting | If the log folder could not be created, the files were already deleted with no record | The log folder is created and tested for write access before the remote call. If it fails, nothing is changed |
| One locked folder stopped the whole scan | `Get-ChildItem -ErrorAction Stop` aborted on the first access-denied subfolder, so nothing was cleaned | Uses `-ErrorAction SilentlyContinue -ErrorVariable`. Scan errors are saved to a separate `_scan-errors.txt` file and shown as a warning |
| Errors looked like normal output | Refusals used `Write-Output`, so a scheduled task could not tell success from failure | Uses `Write-Error` and `exit 1` |

## Safety features kept from the first version
- Path validation (full local path only, protected locations refused)
- `-LiteralPath` so wildcard characters in names are not interpreted
- A `try/catch` on each deletion, so one failure does not stop the rest

## Testing

| Test | Result |
|---|---|
| Test files created and back-dated 45 days and 5 days | Passed |
| `-DryRun` lists only the 45-day files and deletes nothing | Passed |
| Real run deletes only the 45-day files | Passed |
| `-OlderThanDays -5` is rejected | Passed |
| `-Path C:\Windows` is refused | Passed |
| A locked subfolder is reported, and the rest still run | Passed |


## Limitations
- The log is saved on the machine running the script, not on the target
- It deletes files only. Empty folders are left behind
- Not tested outside my lab. Do not run it on a production path without a dry run first
