# Section 01: Windows Server and Active Directory

## Scenario
A small company ("Company A") needs a working Windows domain: user accounts for four departments, a file server where each department can only reach its own folder, a second domain controller at another site, a safe way to manage local administrator passwords, and baseline Group Policy. I built it in my home lab, tested it, broke it by accident several times and fixed it. This README records what I built and what I learnt at each step.

## Lab environment
- Host: MacBook Pro (M4 Pro, 16 GB RAM), virtualised in UTM
- Domain: `corp.test`

| Machine | Role |
|---|---|
| DC01 | Domain controller (Schema Master, Domain Naming Master, Infrastructure Master) |
| DC02 | Second domain controller in its own site (Site-B) (PDC Emulator, RID Master) |
| FS01 | File server |
| WS01 | Windows 11 client |

Everything is built on a fake domain with no real company data.

## Contents of this folder
- [`permissions-structure.md`](permissions-structure.md): who can reach which folder, and through which groups
- [`test-table.md`](test-table.md): what I tested and the result
- [`problem-log.md`](problem-log.md): the faults I hit, how I investigated them and how I fixed them
- [`scripts/`](scripts): the PowerShell scripts, each with its own README

---

## 1. Domain structure and users
I built the OU structure first, because every later decision (GPO links, group placement, delegation) depends on it: Company A, then Users (IT, HR, Finance, Management), Groups, and Computers (Servers, Workstations). I created 50 users from a CSV file with a PowerShell script, so the same accounts could be rebuilt exactly. The groups hold 54 members in total, because I had already made 4 accounts by hand before running the script.

![OU structure](screenshots/OU%20Structure.png)
*The OU tree. User settings follow the user's OU and computer settings follow the computer's OU, so users and computers need separate OUs to link GPOs to the right place.*

What I learnt:
- Plan the OU tree around how you will apply policy and delegate control, not around the org chart alone.
- A script that creates users should check everything before it changes anything, log every action and be safe to run twice. See [`scripts/build-users.md`](scripts/create-users/README.md).

## 2. File server and permissions (AGDLP)
I set up a company share on FS01 with one folder per department. Access is built on AGDLP: accounts go into global groups by department (`GG_IT`), global groups go into domain local groups (`DL_IT_Modify`), and the domain local group holds the NTFS permission on the folder.

![AGDLP report](screenshots/AGDLP%20Chain.png)
*A PowerShell report I wrote to check the AGDLP chain. For each department it shows how many users are in the global group and whether that group is nested inside its domain local group (`Nested` = True for all four). The chain is: user in `GG_IT`, `GG_IT` in `DL_IT_Modify`, and `DL_IT_Modify` has Modify on the folder. When someone changes department it is one membership change, not a permissions edit on every folder.*

![GG_IT members](screenshots/GG_IT%20Member.png)
![DL_IT_Modify members](screenshots/DL_IT_Modify%20Members.png)
*The global group holds the people. The domain local group is for the resource and the level of access, and `GG_IT` is its member. Keeping people and permissions in separate groups is the point of AGDLP.*

![Share settings](screenshots/SMBSHARE.png)
*`Get-SmbShare` on FS01 for the company share (path `C:\company`), with `FolderEnumerationMode` set to `AccessBased`, which is Access-Based Enumeration: users only see the folders they can open. The share permission is Authenticated Users with Full Control and NTFS does the restricting, because over the network the more restrictive of share and NTFS permissions applies.*

![NTFS permissions on the HR folder](screenshots/NTFS.png)
*The Security tab on `C:\Company\HR`: `DL_HR_Modify` has Modify, alongside SYSTEM, CREATOR OWNER and the local Administrators group. The permission sits on the domain local group, never on a user.*

![IT folder permissions](screenshots/IT%20Permission.png)
![HR folder permissions](screenshots/HR%20Permission.png)
![Finance folder permissions](screenshots/finance%20permission.png)
*The Security tab on each department folder. Each one lists its own domain local group (`DL_IT_Modify`, `DL_HR_Modify`, `DL_Finance_Modify`) and no other department's. I tested by logging in as a user from each department: they could open their own folder and not the others.*

![IT effective access](screenshots/IT%20effective%20access.png)
![HR effective access](screenshots/HR%20effective%20access.png)
*The Effective Access tab. The first shows access on the IT folder: Modify-level access, with Full control, Change permissions and Take ownership denied. The second shows William Collins (IT) on the HR folder, where every permission is denied. It only calculates NTFS permissions, not share permissions, so it is a check and not a real test. The real test was logging in as the user.*

What I learnt:
- Share permissions and NTFS permissions both apply, and the stricter one wins. I left the share open and controlled access with NTFS.
- Access-Based Enumeration hides folders a user cannot open. It makes the share tidier but it is not a security control.
- I turned on file access auditing and checked event 4663 to see who touched a file.
- I enabled Shadow Copies on the share, so users can restore earlier versions of a file from Previous Versions.
- Give permissions to groups, never to individual users.

## 3. Second domain controller, sites and replication
I added DC02 in its own site (Site-B) and put each subnet in its site.

![Sites and subnets](screenshots/Sites%20Subnets.png)
*AD Sites and Services with the second DC in Site-B. Replication between sites runs on a schedule and retries slowly, so a change on one DC does not appear on the other straight away.*

![FSMO roles](screenshots/fsmo%20roles.png)
*The five FSMO roles (Schema Master, Domain Naming Master, PDC Emulator, RID Master, Infrastructure Master) and the DC that holds each one. DC01 holds the Schema Master.*

![Replication check](screenshots/RepAdmin.png)
*repadmin output for replication between the DCs. I also used `dcdiag` to check the health of each DC.*

What I learnt:
- A FSMO holder refuses role operations (Event 2092) if it has not replicated with a partner since it restarted. This is why the LAPS schema update failed, and I fixed it by booting DC02 and forcing a sync.
- Replication errors have codes: 8524 means a DNS lookup failure. Read the error first, then decide where to look.
- With two DCs, restoring one from a snapshot while its partner is running can cause USN rollback. Restore both together with both shut down.
- Boot both DCs together after a shutdown, then wait for them to settle before starting the other machines.

## 4. Recovery: AD Recycle Bin
I enabled the AD Recycle Bin, deleted a test user and restored it.

![Restore deleted user](screenshots/Restore%20user.png)
*The user came back in the same OU with its group memberships. The Recycle Bin has to be enabled before something is deleted, not after.*

## 5. Group Policy
I built baseline GPOs and linked each one to the OU it should affect.

![Group Policy tree](screenshots/Group%20Policy%20Tree.png)
*The GPOs and where they are linked: at the domain level (Default Domain Policy, a logon banner, the Recycle Bin policy and drive maps), on the Workstations OU (LAPS, Local Admins and a logon banner) and on the Users OU (Block Control Panel and BgInfo). Computer settings go on the Workstations OU and user settings on the Users OU, so each GPO only reaches what it is meant for.*

- **Legal notice** (logon banner) on workstations.
- **Local Admins**: a Group Policy Preferences local group item that adds an admin group to the local Administrators group on workstations.
- **BgInfo**: a user logon script from NETLOGON that shows the hostname, IP address and OS on the desktop.
- Existing GPOs: Block Control Panel (users), drive maps and the Recycle Bin policy.

![gpresult computer](screenshots/gpresult.png)
![gpresult user](screenshots/gpresult%20user.png)
*gpresult for the computer and user scopes, showing which GPOs applied. I used it to find a leftover Loopback Test GPO that was overriding my user policies. Loopback in Replace mode ignores the GPOs linked to the user's own OU.*

![Local administrators](screenshots/local%20admins.png)
![Local administrators, second capture](screenshots/LAPS%20Windows.png)
*The local Administrators group on WS01 after the Local Admins GPO applied: `GG_Helpdesk` is now a member. The GPO ran but changed nothing at first, because I had typed `Administrator` as the group name. It has to be `Administrators (built-in)`.*

![BgInfo GPO](screenshots/BGINFO%20GPO.png)
![BgInfo on the desktop](screenshots/bginfo.png)
*BgInfo deployed by a logon script. My first attempt failed because I used the wrong filename: the file is `Bginfo64.exe`. Windows 11 also delays logon scripts by about 30 seconds, so I waited before deciding it had failed.*

What I learnt:
- Where a GPO is linked decides who gets it. Link each GPO as close as possible to the objects it is for, because a GPO at the domain root also reaches the domain controllers.
- A GPO can apply without error and still do nothing. The tools that tell you the truth are `gpresult`, `Get-GPInheritance` and looking at the setting on the client.
- Delete or unlink old test GPOs. A forgotten one can override the real ones.

## 6. Windows LAPS
Windows LAPS gives every PC its own local administrator password, stored in AD and rotated automatically, so a password taken from one PC does not work on another.

![LAPS permissions](screenshots/laps%20permission.png)
*Only SYSTEM, Domain Admins and `GG_Helpdesk` can read LAPS passwords. The first attempt failed because the group needed the domain in front (`corp\GG_Helpdesk`).*

![LAPS GPO](screenshots/LAPS%20GPO.png)
*The policy: back up to Active Directory, 14-character password, 30-day age. The LAPS node did not appear in Group Policy Management until I copied `LAPS.admx` and `LAPS.adml` into the Central Store.*

I then retrieved WS01's password from AD with `Get-LapsADPassword`. It is the way in if domain logon breaks. The cmdlet was not recognised at first because DC01 was missing the April 2023 update, so I ran Windows Update. I have not kept a screenshot of the retrieval because it shows a live password.

What I learnt:
- Windows LAPS needs the April 2023 or later update, a schema extension, permissions on the OU, the ADMX files and a GPO, in that order.
- Each PC's password only works on that PC. It is a fallback account, not a replacement for domain logon.

## 7. PowerShell
I wrote three scripts and documented the problems I hit while building them:
- [`build-users.ps1`](scripts/create-users/README.md): creates users from a CSV, with checks, logging and a safe re-run
- [`check-disk.ps1`](scripts/check-disk/README.md): checks free disk space on several computers and reports a status for each
- [`cleanup-old-files.ps1`](scripts/cleanup-old-files/README.md): deletes old files remotely, with a dry run, safety checks and an audit log

What I learnt:
- A script that changes things needs a way to test it first (`-WhatIf` or a dry run) and a log.
- Return objects, not sentences, so the output can be sorted and exported.
- Handle failure per item, so one bad row or one dead PC does not stop the rest.

## Troubleshooting summary
| Fault | Cause | Fix |
|---|---|---|
| `Update-LapsADSchema` failed (Event 2092) | Schema Master had not replicated since it restarted | Booted DC02, forced a sync with `repadmin /syncall` |
| Local Admins GPO applied but did nothing | Wrong group name (`Administrator`) | Used `Administrators (built-in)` |
| User GPOs not applying | Leftover Loopback Test GPO in Replace mode | Deleted it (unlinking first is safer) |
| BgInfo did not run | Wrong filename in the script | Used `Bginfo64.exe` |

The full investigations are in [`problem-log.md`](problem-log.md).

Other Section 1 topics I practised in the lab without screenshots are listed in [`other/implemented-not-documented.md`](other/implemented-not-documented.md).
