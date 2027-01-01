# Permissions structure

| Department | Global group (accounts) | Domain Local group (permission) | Folder | NTFS permission |
|---|---|---|---|---|
| IT | GG_IT | DL_IT_Modify | \\FS01\Company\IT | Modify |
| HR | GG_HR | DL_HR_Modify | \\FS01\Company\HR | Modify |
| Finance | GG_Finance | DL_Finance_Modify | \\FS01\Company\Finance | Modify |
| Management | GG_Management | DL_Management_Modify | \\FS01\Company\Management | Modify |

## How access is granted
Users go into their department's Global group. The Global group is a member of the Domain Local group. The Domain Local group holds the permission on the folder. New users only need adding to the Global group.

## Share and top-level permissions
- Share permission: Authenticated Users, Full Control (NTFS does the real control)
- Top-level NTFS: Authenticated Users, Read & execute, this folder only
- Access-Based Enumeration: on, so users only see folders they can open
