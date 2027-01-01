# Remote Network Diagnostics

A PowerShell script that checks the network connectivity to websites remotely, making it easier to retrieve network commands from a host machine without having to remote onto the device. Reason I made this script was because network outputs took alot of time to get from the user's device, and everytime a ticket was sent to the NOC team, they required network ouputs, which was just a headache, so a script like this that could be run remotely without having to contact the user saves alot of time.

## What it does

Given a target computer and a destination, it runs a series of checks on the target and reports PASS, WARN, FAIL or SKIP for each. The verdict names the first failing check. It is read-only and changes nothing on the target.

| Check | What it tests | Result |
|---|---|---|
| Gate | Can the target be reached over WinRM? | Stops with a message if not |
| DNS | Does the target resolve `google.com`? | PASS if an A record comes back |
| IP Config | Address, gateway, DNS servers, MAC, adapter state | FAIL if no address, a 169.254.x.x address, or no gateway |
| Gateway Ping | 4 pings from the target to its gateway | PASS 4/4, WARN partial, FAIL none, SKIP if no gateway |
| Destination Ping | 4 pings to the chosen destination | Same rules as above |
| Route Trace | Trace from the target to the destination | PASS if the last hop is the destination |

Output: a table on screen, a CSV file and an OVERALL line.

## Requirements

- Windows PowerShell 5.1 (the ping checks use `Test-Connection` properties that PowerShell 7 renames)
- WinRM enabled on the target
- An account with admin rights on the target (domain admin in my lab)

Tested from Windows Server 2022 against a domain-joined Windows 11 VM in a UTM lab (`corp.test`).

## Usage

Run the script and answer the prompts:

- Hostname of the target
- Destination (IP or name). Leave it blank to default to `8.8.8.8`

The results are saved to `C:\NetworkDiagnostics.csv`. 

## Sample output

Target `WS01`, default destination:

```
Check            Status Detail
-----            ------ ------
DNS              PASS   google.com resolved to 142.250.140.101, 142.250.140.102, 142.250.140.138, 142.250.140.139, 142.250.140.113, 142.250.140.100
IP Config        PASS   IP 192.168.64.4, GW 192.168.64.1, DNS 192.168.64.200, MAC XX-XX-XX-XX-XX-XX, adapter Up
Gateway Ping     PASS   192.168.64.1 replied 4 of 4, 0% loss, average 0 ms
Destination Ping PASS   8.8.8.8 replied 4 of 4, 0% loss, average 15 ms
Route Trace      PASS   Trace reached 8.8.8.8, 10 hops: 192.168.64.1 > 192.168.1.254 > 172.16.12.189 > 0.0.0.0 > 109.159.x.x > 109.159.x.x > 109.159.x.x > 216.239.41.149 > 192.178.46.81 > 8.8.8.8

OVERALL: PASS
```

Target `WS01`, destination given as a hostname (`bbc.com`):

```
Check            Status Detail
-----            ------ ------
DNS              PASS   google.com resolved to 142.250.140.102, 142.250.140.138, 142.250.140.139, 142.250.140.113, 142.250.140.100, 142.250.140.101
IP Config        PASS   IP 192.168.64.4, GW 192.168.64.1, DNS 192.168.64.200, MAC XX-XX-XX-XX-XX-XX, adapter Up
Gateway Ping     PASS   192.168.64.1 replied 4 of 4, 0% loss, average 0 ms
Destination Ping PASS   bbc.com replied 4 of 4, 0% loss, average 14.5 ms
Route Trace      PASS   Trace reached bbc.com, 8 hops: 192.168.64.1 > 192.168.1.254 > 172.16.12.189 > 0.0.0.0 > 109.159.x.x > 109.159.x.x > 0.0.0.0 > 151.101.128.81

OVERALL: PASS
```

## Testing

| Test | Expected | Result |
|---|---|---|
| Good run, default destination | All checks PASS | OVERALL: PASS |
| Destination given as a hostname (`bbc.com`) | All checks PASS | OVERALL: PASS |
| Unreachable computer (`fakepc`) | Gate stops the script, no checks, no CSV | Stopped with "server name cannot be resolved" |
| Unresolvable destination (`notarealname.invalid`) | Destination checks FAIL, earlier checks PASS | OVERALL: FAIL. First failure: Destination Ping |

Output of the last test:

```
Check            Status Detail
-----            ------ ------
DNS              PASS   google.com resolved to 142.250.140.101, 142.250.140.100, 142.250.140.139, 142.250.140.138, 142.250.140.113, 142.250.140.102
IP Config        PASS   IP 192.168.64.4, GW 192.168.64.1, DNS 192.168.64.200, MAC XX-XX-XX-XX-XX-XX, adapter Up
Gateway Ping     PASS   192.168.64.1 replied 4 of 4, 0% loss, average 0 ms
Destination Ping FAIL   notarealname.invalid replied 0 of 4, 100% loss
Route Trace      FAIL   Trace did not reach notarealname.invalid, 1 hops:

OVERALL: FAIL. First failure: Destination Ping
```

## Known limitations

- The verdict names the first failure in run order, and DNS runs before IP Config, so a DNS failure can be reported ahead of a lower-level fault.
- Hops that do not answer appear as `0.0.0.0` in the trace.
- Needs Windows PowerShell 5.1.
- The CSV has a fixed name and is overwritten on each run.
- A gateway average of 0 ms means under 1 ms.

## Planned improvements

Add TCP port checks, firewall profile checks and wireless information.
