# Test table

Tested from WS01 (Windows 11 client) against FS01 and the domain controllers.

## 1. File access tests

Signed in as each user on WS01, opening the company share (`\\FS01\Company`).

| User | Department | Tried to open | Expected | Actual |
|---|---|---|---|---|
| w.collins (William Collins) | IT | IT folder | Access (Modify) | Access |
| w.collins | IT | HR folder | Denied or hidden (ABE) | Denied/hidden |
| e.wright (Ella Wright) | HR | HR folder | Access (Modify) | Access |
| e.wright | HR | Finance folder | Denied or hidden (ABE) | Denied/hidden |
| d.watson (Dylan Watson) | Finance | Finance folder | Access (Modify) | Access |
| d.watson | Finance | Management folder | Denied or hidden (ABE) | Denied/hidden |
| m.gates (Max Gates) | Management | Management folder | Access (Modify) | Access |
| m.gates | Management | IT folder | Denied or hidden (ABE) | Denied/hidden |

## 2. System tests

| Area | Test | Expected | Actual | Evidence |
|---|---|---|---|---|
| AD | 50 users created by script from CSV | 50 users in the correct department OUs and groups | As expected | [OU Structure](screenshots/OU%20Structure.png) |
| AD | AGDLP chain (GG inside DL) | `Nested` = True for all four departments | True on all four | [AGDLP Chain](screenshots/AGDLP%20Chain.png) |
| AD | Second DC replicates in its own site | `repadmin /replsummary` shows 0 failures | 0 failures | [RepAdmin](screenshots/RepAdmin.png) |
| AD | FSMO roles present | All five roles listed | As listed | [fsmo roles](screenshots/fsmo%20roles.png) |
| AD | Domain health | `dcdiag` passes | Passed | No screenshot kept |
| AD | Recycle Bin restore | Deleted user returns to the same OU and group | Restored, same OU and `GG_IT` | [Restore user](screenshots/Restore%20user.png) |
| DNS | DC02's replication record resolves | `nslookup <GUID>._msdcs.corp.test` returns DC02 | Returned dc02.corp.test | See problem log |
| File server | Share vs NTFS permissions | Share open, NTFS restricts | As configured | [NTFS](screenshots/NTFS.png), [SMBSHARE](screenshots/SMBSHARE.png) |
| File server | Access-Based Enumeration | Users only see folders they can open | Enabled | [SMBSHARE](screenshots/SMBSHARE.png) |
| File server | Effective Access, IT user on HR folder | No access | None | [HR effective access](screenshots/HR%20effective%20access.png) |
| File server | File audit event | Event 4663 logged on file access | Logged | No screenshot kept |
| GPO | Local Administrators via GPO | `GG_Helpdesk` in local Administrators on WS01 | Present | [local admins](screenshots/local%20admins.png) |
| GPO | GPOs apply to the right scope | Computer GPOs on WS01, user GPOs for users | Applied | [gpresult](screenshots/gpresult.png), [gpresult user](screenshots/gpresult%20user.png) |
| GPO | BgInfo at logon | Host, user and IP on the desktop | Shown | [bginfo](screenshots/bginfo.png) |
| GPO | Legal notice | Notice shown before sign-in | Shown | No screenshot kept |
| LAPS | Password retrieval | Helpdesk group can read WS01's password | Retrieved | No screenshot kept |
| LAPS | Who can read passwords | Only SYSTEM, Domain Admins and `GG_Helpdesk` | As listed | [laps permission](screenshots/laps%20permission.png) |

## Notes
- The four department groups hold 54 members: 50 created by the script and 4 accounts I had made by hand before it.
- ABE is enabled, so users only see the folders they can open.
- Permissions are granted through AGDLP: user, then GG group, then DL group, then NTFS Modify on the folder.
- Group changes reach a user's token at their next logon.