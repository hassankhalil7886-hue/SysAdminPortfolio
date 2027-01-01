$hostname = Read-Host "Enter a hostname"

if ([string]::IsNullOrWhiteSpace($hostname)) {
    Write-Host "No hostname entered."
    return
}

$Destination = Read-Host "Please enter a destination (IP or hostname)"

if ([string]::IsNullOrWhiteSpace($Destination)) {
    Write-Host "Nothing has been entered, defaulting to 8.8.8.8"
    $Destination = "8.8.8.8"
}


try {
    Test-WSMan $hostname -ErrorAction Stop | Out-Null
}
catch {
    Write-Host "Can't reach $hostname. $($_.Exception.Message)"
    return
}

#list to hold all records
$Records = @()

# DNS check
$NameToTest = "google.com"

$Records += try {
    $Result = Invoke-Command -ComputerName $hostname -ErrorAction Stop -ScriptBlock {
        Resolve-DnsName $using:NameToTest -Type A -ErrorAction Stop
    }

    $Addresses = ($Result | Where-Object IPAddress).IPAddress -join ", "

    if (-not $Addresses) {
        throw "Lookup returned no A records"
    }

    [PSCustomObject]@{
        Check  = "DNS"
        Status = "PASS"
        Detail = "$NameToTest resolved to $Addresses"
    }
}
catch {
    [PSCustomObject]@{
        Check  = "DNS"
        Status = "FAIL"
        Detail = "$NameToTest failed: $($_.Exception.Message)"
    }
}

# IP config check
$IP = $null

$Records += try {
    $IP = Invoke-Command -ComputerName $hostname -ErrorAction Stop -ScriptBlock {
        # Prefer the adapter that has a gateway
        $Config = Get-NetIPConfiguration -ErrorAction Stop |
            Where-Object IPv4Address |
            Sort-Object { -not $_.IPv4DefaultGateway } |
            Select-Object -First 1

        $Adapter = Get-NetAdapter -InterfaceIndex $Config.InterfaceIndex -ErrorAction Stop

        [PSCustomObject]@{
            Address = $Config.IPv4Address.IPAddress | Select-Object -First 1
            Gateway = $Config.IPv4DefaultGateway.NextHop -join ", "
            Dns     = ($Config.DNSServer | Where-Object AddressFamily -eq 2).ServerAddresses -join ", "
            Mac     = $Adapter.MacAddress
            State   = $Adapter.Status
        }
    }

    $Status = if ($IP.Address -and $IP.Address -notlike "169.254.*" -and $IP.Gateway) { "PASS" } else { "FAIL" }

    [PSCustomObject]@{
        Check  = "IP Config"
        Status = $Status
        Detail = "IP $($IP.Address), GW $($IP.Gateway), DNS $($IP.Dns), MAC $($IP.Mac), adapter $($IP.State)"
    }
}
catch {
    [PSCustomObject]@{
        Check  = "IP Config"
        Status = "FAIL"
        Detail = $_.Exception.Message
    }
}

# Gateway ping 
    $Gateway = $IP.Gateway -split ", " | Select-Object -First 1

    if (-not $Gateway) {
        [PSCustomObject]@{
            Check  = "Gateway Ping"
            Status = "SKIP"
            Detail = "Not run: no gateway collected, see IP Config"
        }
    }
    else {
        $Count = 4

        $Replies = @(Invoke-Command -ComputerName $hostname -ErrorAction Stop -ScriptBlock {
            Test-Connection -ComputerName $using:Gateway -Count $using:Count -ErrorAction SilentlyContinue |
                Where-Object StatusCode -eq 0 |
                Select-Object ResponseTime
        })

        $Loss = ($Count - $Replies.Count) / $Count * 100
        $Detail = "$Gateway replied $($Replies.Count) of $Count, $Loss% loss"

        if ($Replies.Count -gt 0) {
            $Average = ($Replies | Measure-Object ResponseTime -Average).Average
            $Detail += ", average $([math]::Round($Average, 1)) ms"
        }

        $Status = if ($Replies.Count -eq $Count) { "PASS" }
                  elseif ($Replies.Count -gt 0) { "WARN" }
                  else { "FAIL" }

        [PSCustomObject]@{
            Check  = "Gateway Ping"
            Status = $Status
            Detail = $Detail
        }
    }
}
catch {
    [PSCustomObject]@{
        Check  = "Gateway Ping"
        Status = "FAIL"
        Detail = $_.Exception.Message
    }
}

#Destination ping  
$Records += try {
    $Count = 4

    $Replies = @(Invoke-Command -ComputerName $hostname -ErrorAction Stop -ScriptBlock {
        Test-Connection -ComputerName $using:Destination -Count $using:Count -ErrorAction SilentlyContinue |
            Where-Object StatusCode -eq 0 |
            Select-Object ResponseTime
    })

    $Loss = ($Count - $Replies.Count) / $Count * 100
    $Detail = "$Destination replied $($Replies.Count) of $Count, $Loss% loss"

    if ($Replies.Count -gt 0) {
        $Average = ($Replies | Measure-Object ResponseTime -Average).Average
        $Detail += ", average $([math]::Round($Average, 1)) ms"
    }

    $Status = if ($Replies.Count -eq $Count) { "PASS" }
              elseif ($Replies.Count -gt 0) { "WARN" }
              else { "FAIL" }

    [PSCustomObject]@{
        Check  = "Destination Ping"
        Status = $Status
        Detail = $Detail
    }
}
catch {
    [PSCustomObject]@{
        Check  = "Destination Ping"
        Status = "FAIL"
        Detail = $_.Exception.Message
    }
}

#Route trace check
$Records += try {
    $Trace = Invoke-Command -ComputerName $hostname -ErrorAction Stop -ScriptBlock {
        $Test = Test-NetConnection -ComputerName $using:Destination -TraceRoute -WarningAction SilentlyContinue -ErrorAction Stop

        [PSCustomObject]@{
            Target = "$($Test.RemoteAddress)"
            Path   = $Test.TraceRoute -join " > "
            Last   = "$($Test.TraceRoute | Select-Object -Last 1)"
            Hops   = @($Test.TraceRoute).Count
        }
    }

    $Status = if ($Trace.Target -and $Trace.Last -eq $Trace.Target) { "PASS" } else { "FAIL" }
    $Reached = if ($Status -eq "PASS") { "reached" } else { "did not reach" }

    [PSCustomObject]@{
        Check  = "Route Trace"
        Status = $Status
        Detail = "Trace $Reached $Destination, $($Trace.Hops) hops: $($Trace.Path)"
    }
}
catch {
    [PSCustomObject]@{
        Check  = "Route Trace"
        Status = "FAIL"
        Detail = $_.Exception.Message
    }
}

#show all results once, at the end
$Records | Format-Table -Property Check, Status, Detail -Wrap | Out-Host

$Records | Export-Csv -Path "C:\NetworkDiagnostics.csv" -NoTypeInformation

# Overall
$FirstFail = $Records | Where-Object Status -eq "FAIL" | Select-Object -First 1

if ($FirstFail) {
    Write-Host "OVERALL: FAIL. First failure: $($FirstFail.Check)"
}
elseif ($Records.Status -contains "WARN") {
    Write-Host "OVERALL: WARN. Nothing failed, but check the warnings."
}
else {
    Write-Host "OVERALL: PASS"
}
