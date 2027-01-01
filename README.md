# Active Directory Home Lab

This home lab walks through setting up an Active Directory domain from start to finish, the way a small company might. It includes tickets for the real problems I ran into, and step-by-step SOPs for common help desk tasks.

## Goal

Build a small company's Active Directory environment from scratch, secure it with Group Policy, and make onboarding and offboarding quick and consistent.

## Diagram

<img width="814" height="462" alt="Lab Diagram" src="https://github.com/user-attachments/assets/703ac393-79dc-4bf1-8c28-72d9790329e5" />

## What I built

- **Domain:** a Windows Server 2025 domain controller (`DC01`) running AD DS, DNS and DHCP for `lab.internal`
- **Workstation:** a Windows 11 Enterprise PC (`CLIENT01`) joined to the domain
- **Users:** 25 employee accounts across IT, HR and Finance, plus a separate admin account
- **Access control:** department shared folders with access given through security groups, never directly to a user
- **Group Policy:** password and lockout rules, blocked USB storage, automatic screen lock and security auditing
- **Automation:** PowerShell scripts that onboard users from a CSV and offboard them safely, with a preview mode and a log

**Departments and users.** Each department has its own OU and security group.

![Active Directory showing the department OUs and the IT users](https://github.com/user-attachments/assets/49371496-caa4-4945-9d8e-567f49e20087)

**Security policies.** Password and auditing rules apply to the whole domain. The workstation rules apply only to PCs.

![Group Policy Management showing the three linked policies](https://github.com/user-attachments/assets/429eb99c-2348-4c7c-842d-c8d24dba5597)

## Problems I solved

| Problem | Cause | Fix |
| --- | --- | --- |
| `CLIENT01` couldn't reach the domain controller | `DC01` had the wrong subnet mask (255.255.255.255) | Corrected it to 255.255.255.0 |
| An HR user was denied access to the HR folder | Her account was never added to the `GG-HR` group | Added her to the group, then had her sign in again |
| An account lockout wasn't recorded in the security log | User Account Management auditing was turned off | Turned it on in Group Policy, then confirmed event 4740 |

Full write-ups are in the [troubleshooting tickets](Tickets/Lab%20troubleshooting%20tickets.pdf).

### Example: the lockout that wasn't logged

**1. The clue.** Failed sign-ins were logged as event 4771, and code `0x12` pointed to a locked account. But there was no lockout event, 4740.

![Event 4771 with failure code 0x12 for the locked account](https://github.com/user-attachments/assets/bfb1b19d-c6d9-439a-a286-c2e90efcf7ca)

**2. The cause and fix.** Auditing for account changes was off. After I updated the policy, it changed from No Auditing to Success and Failure.

![auditpol output before and after the policy update](https://github.com/user-attachments/assets/8c5536e8-8372-4029-a817-aa36037b5b90)

**3. The proof.** I repeated the test, and event 4740 now records the lockout and the computer it came from, `CLIENT01`.

![Event 4740 showing the lockout came from CLIENT01](https://github.com/user-attachments/assets/16ce4aa3-d874-45a9-a748-c229eef86d1d)

## What I learned

- **Check the basics first.** DHCP was working, so the network looked fine, but one wrong subnet mask was blocking everything else.
- **An OU and a group do different jobs.** An OU decides where an account is kept and which policies apply. A group decides what the user can open.
- **Test security settings instead of assuming they work.** My audit policy was in place, but it missed a real lockout until I checked.
- **Preview before making changes.** Running my onboarding script in preview mode caught a formatting mistake in the CSV before it touched the domain.

## What's in this repo

- [Onboarding script](Scripts/New-LabUsers.ps1), [sample CSV](Scripts/newhires.csv) and [log](Scripts/onboarding.log)
- [Offboarding script](Scripts/Disable-LabUser.ps1) and [log](Scripts/offboarding.log)
- [SOP: Onboard a new user](SOPs/SOP%20Onboard%20a%20new%20user.pdf)
- [SOP: Unlock a user account](SOPs/SOP%20Unlock%20a%20user%20account.pdf)
- [Troubleshooting tickets](Tickets/Lab%20troubleshooting%20tickets.pdf)
