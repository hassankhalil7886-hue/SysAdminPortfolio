# Problem log

## 1. LAPS schema update failed
- **Symptom:** `Update-LapsADSchema` returned "An operation error occurred".
- **Evidence:** Directory Service event 2092 (the Schema Master did not consider its role valid), KCC errors for Site-B, and `repadmin /replsummary` showing error 8524 (DNS lookup failure).
- **Cause:** DC01 held the Schema Master but had not replicated with its only partner (DC02, which was powered off), so it refused schema changes. DNS records for DC02 resolved correctly (`nslookup`).
- **Fix:** powered on DC02, flushed DNS, pulled replication with `repadmin /syncall DC01 /Ade`, confirmed 0 failures and `isSynchronized` = True, then re-ran the update.
- **Prevention:** boot both DCs together, and check `repadmin /replsummary` before schema changes.

## 2. Local Administrators GPO applied but did nothing
- **Symptom:** `GG_Helpdesk` missing from `net localgroup administrators` on WS01.
- **Evidence:** `gpresult /r /scope computer` listed the GPO as applied.
- **Cause:** the Group Policy Preferences item used the group name `Administrator` instead of `Administrators (built-in)`.
- **Fix:** selected `Administrators (built-in)` from the dropdown; verified with `gpupdate /force` and `net localgroup administrators`.
- **Prevention:** pick built-in groups from the list, and verify on a client.

## 3. User GPOs not applying (loopback)
- **Symptom:** `USER-BgInfo` and a Block Control Panel GPO, both linked to the Users OU, did not apply to a user on WS01.
- **Evidence:** `gpresult /r /scope user` did not list them, and a leftover `Loopback Test` GPO was in the applied list.
- **Cause:** loopback processing replaced the user's normal OU policies.
- **Fix:** removed the leftover loopback GPO; both GPOs then applied.
- **Prevention:** delete test GPOs, and check `gpresult` for loopback when user settings go missing.

## 4. BgInfo did not run at logon
- **Symptom:** no BgInfo text on the desktop, although the GPO was applied.
- **Evidence:** `Test-Path` on `\\corp.test\NETLOGON\Bginfo.exe` returned False, and `Get-ChildItem` showed the file was named `Bginfo64.exe`. Running the command by hand worked.
- **Cause:** the logon script pointed to the wrong filename.
- **Fix:** corrected the script name in the GPO.
- **Prevention:** test the command by hand and check the file listing first.