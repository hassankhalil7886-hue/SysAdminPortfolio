# Section 1: implemented, not documented

Everything below was built and tested in the `corp.test` lab (DC01, DC02, FS01, WS01) but I did not keep screenshots. The evidence-backed work is in [`Walkthrough.md`](../Walkthrough.md). This list covers the rest of the Section 1 scope so the gap is clear. Most of this is notes I wrote and formatted just for my understanding if i need to refer to them.

## Active Directory and domain controllers

- **Global Catalog:** a DC holding a partial, read-only copy of every object in the forest. It is used for forest-wide searches and to work out universal group membership at logon. Without a reachable GC, logons can fail.
- **NTDS.dit and SYSVOL:** NTDS.dit is the AD database in `C:\Windows\NTDS`. SYSVOL is the shared folder that replicates GPOs and logon scripts between DCs. The BgInfo script lives in NETLOGON, inside SYSVOL.
- **FSMO transfer vs seizure:** transfer when both DCs are healthy. Seize only when the old holder is gone for good, and never bring it back online afterwards.
- **DC demotion and metadata cleanup:** demote cleanly with Server Manager or `Uninstall-ADDSDomainController` after moving FSMO roles and checking replication. If the DC is dead and cannot be demoted, remove its leftover objects by hand with metadata cleanup (ntdsutil or ADUC).
- **RODCs and functional levels:** read-only domain controllers for branch sites, and what each functional level enables.

## Users, groups and security

- **Saved Queries:** reusable ADUC searches such as disabled or locked accounts, so OUs do not have to be browsed by hand.
- **Protected Users:** a security group with hardened Kerberos-only rules: no NTLM, no delegation, no cached credentials. It suits admin accounts, but it can break service accounts that still need NTLM.
- **Search-ADAccount:** finds accounts by state, such as `-AccountInactive -TimeSpan 90.00:00:00`, `-LockedOut` and `-PasswordExpired`. It is the base of an inactive-account report.
- **Fine-grained password policy:** a PSO gives one group a different password and lockout policy from the domain default. The lowest precedence number wins, and `Get-ADUserResultantPasswordPolicy` shows which one a user actually gets.
- **Lockout policy:** threshold, duration and reset counter in the Default Domain Policy. For repeat lockouts, check event 4740 on the PDC Emulator to find the source machine.
- **Redirecting the Computers container:** `redircmp` makes new computers land in an OU of my choice. The default `Computers` container cannot have GPOs linked to it, so new machines would miss policy.
- **Least privilege:** each role gets only what it needs. The helpdesk group can reset passwords in the user OUs but cannot touch Domain Admins, and admins use separate admin accounts.
- **Machine account quota:** the default is 10, so any authenticated user can add 10 computers to the domain. Set it to 0 and delegate join rights to the helpdesk group.
- **gMSAs:** managed service accounts whose passwords AD rotates automatically.
- **Advanced audit policy and NTLM audit stage:** granular auditing categories, and auditing NTLM use before blocking it so nothing breaks.

## Group Policy

- **LSDOU:** policies apply in the order Local, Site, Domain, OU. The last applied wins on a conflict, so a child OU GPO overrides the same setting at domain level.
- **Enforced and Block Inheritance:** Block Inheritance stops parent GPOs flowing down to an OU. Enforced on a GPO overrides the block and beats conflicting settings lower down.
- **Security and WMI filtering:** security filtering limits a GPO to chosen users, computers or groups (the group needs Read and Apply). WMI filtering limits it by machine attributes such as OS version.
- **GPO backup and restore:** `Backup-GPO` before big changes, then `Restore-GPO` or GPMC to recover.
- **User rights assignment:** who can log on locally, log on through RDP, shut down the server and so on. The common mistake is locking yourself out by removing the wrong group.
- **Loopback:** applies user settings based on the computer the user logs on to. Replace mode discards the user's own GPOs, which is what caused a fault in the problem log.

## File services and storage

- **FSRM quotas and screening:** quotas cap folder size (hard blocks, soft warns). File screens block file types such as `.mp3`.
- **DFS:** Namespaces give one path (`\\corp.test\files`) that points to several servers, and Replication keeps the folder copies in sync.
- **iSCSI:** storage presented over the network. The target offers a disk (a LUN) and the initiator connects to it, for example for a shared disk.

## Recovery and management

- **DC system state backup:** includes NTDS.dit, SYSVOL, the registry and boot files, taken with `wbadmin`. A backup older than the tombstone lifetime cannot be safely restored.
- **DSRM:** a boot mode with AD stopped, protected by a separate local password set at promotion, used for restores and repairs.
- **Authoritative vs non-authoritative restore:** non-authoritative restores the DC and lets replication catch it up. Authoritative (ntdsutil) marks restored objects as newer so they overwrite the other DCs' copies. It is needed when something was deleted by mistake, such as an OU, and must come back everywhere. The Recycle Bin is usually easier.
- **Server Core:** Windows Server with no desktop, so a smaller attack surface and fewer patches. Managed with `sconfig`, PowerShell or Windows Admin Center.
- **Windows Admin Center:** a browser-based tool for managing many servers without RDP into each one.
