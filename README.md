# Systems Administration Portfolio

## About
I work in first-line IT support and I'm working towards a junior systems administrator role. This repo is where I build those skills and document the journey as I go.

I learn by building things and breaking them. Each section is a hands-on lab in my own home lab: I build it, test it, record what went wrong and write down what I learnt. The aim is to show what I can actually do and actually become good at what I do because skills matter alot but also have something where I can look back at to look at my progress but also have like a learning "goldmine".

**How this repo works**
- Each section follows the same pattern: a walkthrough explaining what I built and why, evidence (screenshots and test results), the scripts I wrote, and a problem log of faults I hit and how I fixed them.
- It starts with Windows Server and Active Directory, then moves through DNS, networking, PowerShell automation, backup and patching, Microsoft 365 and Entra ID, Azure, and security hardening.
- It grows as I learn. Sections marked "Planned" haven't been built yet, and I only mark one "Done" once the lab is built, tested and documented.
- Everything here is built in my own lab on a fake domain (`corp.test`), with no real company data.

My long-term goal is to move from support into systems administration, and eventually into security.

## Lab environment
- Host: MacBook Pro (M4 Pro, 16 GB RAM) running UTM
- Domain: `corp.test`
- Machines: Windows Server 2022 domain controllers (DC01, DC02), a Windows Server 2022 file server (FS01) and a Windows 11 client (WS01)

## Sections

| # | Section | Status |
|---|---------|--------|
| 01 | [Windows Server and Active Directory](01-windows-server-ad/Walkthrough.md) | Done |
| 02 | DNS | Planned |
| 03 | DHCP and networking | Planned |
| 04 | PowerShell automation | Planned |
| 05 | Troubleshooting and monitoring | Planned |
| 06 | Backup, recovery and patching | Planned |
| 07 | Microsoft 365, Entra ID and Intune | Planned |
| 08 | MFA, Conditional Access and SSO | Planned |
| 09 | Azure | Planned |
| 10 | Virtualisation and Hyper-V | Planned |
| 12 | Security hardening | Planned |
| 13 | Documentation and ITSM | Planned |

## Section 01 highlights
- Active Directory with two domain controllers, an OU structure and department security groups
- File server permissions using AGDLP, tested with real user accounts
- Group Policy (local administrators, legal notice, BgInfo) and Windows LAPS
- AD Recycle Bin restore, FSMO roles and replication troubleshooting
- PowerShell: bulk user creation from CSV, disk-space checker and old-file cleanup

Each section has its own walkthrough with the build, the evidence, the problems I hit and what I learnt.
