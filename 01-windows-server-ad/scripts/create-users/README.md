# createusers.ps1

Creates Active Directory users in bulk from a CSV file, places each one in the correct department OU, adds them to the matching `GG_` global group and logs every action.

## What it does
1. Checks every department OU and `GG_` group exists before touching anything (pre-flight).
2. Reads `build-users.csv` and checks it has the required columns.
3. Asks for the initial password (hidden input, never stored in the script).
4. For each row: validates the data, creates the account, adds it to the department group and logs the result.
5. Prints a summary: created, repaired, skipped, failed.

## CSV format
```
FirstName,LastName,SamAccountName,Department
Alex,Example,a.example,IT
Sam,Sample,s.sample,HR
```
Departments supported: IT, HR, Finance, Management.

## How to run
```powershell
.\build-users.ps1 -WhatIf     # shows what would happen, changes nothing
.\build-users.ps1             # creates the users
```
Requirements: run on a domain controller (or a machine with the AD module) as an account that can create users in the target OUs. `C:\Scripts\build-users.csv` must exist.

## Problems and how I fixed them

| Problem | Example | Fix |
|---|---|---|
| Wrong group name for one department | Management users were added to a group name that did not match the real group `GG_Management`, so the group step failed for that department | Corrected the name and moved all group names into one `$Departments` table, so each department's OU and group are defined in one place |
| Missing OU or group was only discovered mid-run | If an OU was mistyped, every row for that department failed one by one after other users had already been created, leaving a half-finished run | Added a pre-flight check: if any OU or group is missing or is not a Global Security group, the script logs a FATAL error and changes nothing |
| Re-running the script on existing users | Running it twice tried to create the same users again and threw errors | The script now checks `Get-ADUser` first. Existing users are skipped, and an existing user who is missing their group is added to it and logged as `REPAIRED` |
| Bad rows were not handled cleanly | A row with an unknown department such as `Marketing`, a duplicate username or an empty field | Each row is validated and wrapped in `try/catch`, so a bad row is logged as `FAILED: <reason>` and the run continues |
| Log history could be lost | A re-run could overwrite the evidence of what happened | The log is append-only (`Add-Content`), with a timestamp on every line and a run header and summary |
| No safe way to test | The only way to find out what it would do was to run it | Added `SupportsShouldProcess`, so `-WhatIf` shows the plan without changing AD |

## Testing

| Test | Result |
|---|---|
| Run with `-WhatIf` | Passed |
| First run creates users in the correct OUs and groups | Passed |
| Second run skips existing users | Passed |
| Remove a user from their group, then re-run: it is repaired | Passed |
| CSV with an unknown department: logged as FAILED, the rest continue | Passed |


## Limitations
- The department-to-OU mapping is hard-coded in the script.
- All new users get the same initial password and must change it at first logon.
- It creates users only. It does not disable, move or delete them.
