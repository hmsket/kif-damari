# Wireless ADB helper for Flutter / VS Code debugging.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 connect
#   powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 connect -Address 192.168.1.23:37000
#   powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 pair -PairAddress 192.168.1.23:37123 -Code 123456
#   powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 tcpip
#   powershell -ExecutionPolicy Bypass -File scripts/adb_wireless.ps1 status
#
# All messages are intentionally ASCII so Windows PowerShell 5.1 and
# PowerShell 7 both display them correctly without a BOM.

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('connect', 'pair', 'tcpip', 'status')]
    [string]$Command = 'connect',

    [string]$Address,
    [string]$PairAddress,
    [string]$Code,
    [int]$Port = 5555
)

$ErrorActionPreference = 'Continue'

function Get-AdbPath {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @()
    if ($env:LOCALAPPDATA) {
        $candidates += (Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe')
    }
    if ($env:ANDROID_HOME) {
        $candidates += (Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe')
    }
    if ($env:ANDROID_SDK_ROOT) {
        $candidates += (Join-Path $env:ANDROID_SDK_ROOT 'platform-tools\adb.exe')
    }

    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) {
            return $candidate
        }
    }

    throw 'adb was not found. Install Android platform-tools or add adb to PATH.'
}

$script:Adb = Get-AdbPath

function Invoke-Adb {
    param([string[]]$AdbArgs)

    $output = & $script:Adb @AdbArgs 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{
        Output = @($output)
        Code   = $LASTEXITCODE
    }
}

function Get-Devices {
    $result = Invoke-Adb -AdbArgs @('devices')
    $devices = @()
    foreach ($line in $result.Output) {
        if ($line -match '^(\S+)\s+(device|offline|unauthorized|recovery|sideload|bootloader)\b') {
            $devices += [pscustomobject]@{
                Serial = $Matches[1]
                State  = $Matches[2]
            }
        }
    }
    $devices
}

function Test-WirelessSerial {
    param([string]$Serial)

    return ($Serial -match ':\d+$') -or ($Serial -match '_adb-tls-connect\._tcp$')
}

function Get-CacheFile {
    $base = $env:LOCALAPPDATA
    if (-not $base) { $base = [IO.Path]::GetTempPath() }
    return (Join-Path (Join-Path $base 'kif-damari') 'adb_wireless_last.txt')
}

function Read-CachedTarget {
    try {
        $file = Get-CacheFile
        if (Test-Path -LiteralPath $file) {
            $value = Get-Content -LiteralPath $file -TotalCount 1
            if ($value -and $value.Trim()) { return $value.Trim() }
        }
    }
    catch { }
    return $null
}

function Save-CachedTarget {
    param([string]$Target)

    if (-not $Target) { return }
    try {
        $file = Get-CacheFile
        $dir = Split-Path -Parent $file
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        Set-Content -LiteralPath $file -Value $Target -Encoding ASCII
    }
    catch { }
}

function Get-MdnsTargets {
    $result = Invoke-Adb -AdbArgs @('mdns', 'services')
    $targets = @()

    foreach ($line in $result.Output) {
        if ($line -match '^\s*(\S+)\s+(_adb-tls-connect\._tcp|_adb\._tcp)\s+(\S+)\s*$') {
            $name = $Matches[1]
            $type = $Matches[2]
            $addr = $Matches[3]

            if ($type -eq '_adb-tls-connect._tcp') {
                # adb accepts the mDNS service instance name as the target and
                # keeps it as the device id, so it stays stable even though the
                # TCP port changes every time Wireless debugging restarts.
                $targets += [pscustomobject]@{
                    Target  = "$name.$type"
                    Kind    = 'tls'
                    Address = $addr
                }
            }
            else {
                $targets += [pscustomobject]@{
                    Target  = $addr
                    Kind    = 'legacy'
                    Address = $addr
                }
            }
        }
    }

    # Prefer Android 11+ Wireless debugging (_adb-tls-connect._tcp).
    $targets | Sort-Object @{ Expression = { if ($_.Kind -eq 'tls') { 0 } else { 1 } } }
}

function Connect-Target {
    param([string]$Target)

    Write-Host "Connecting to $Target ..."
    $result = Invoke-Adb -AdbArgs @('connect', $Target)
    $text = ($result.Output -join "`n")
    if ($text) { Write-Host $text }

    if ($result.Code -ne 0 -or $text -notmatch 'connected to|already connected') {
        throw "adb connect $Target failed.`n$text"
    }

    Start-Sleep -Milliseconds 700
    $online = @(Get-Devices | Where-Object { $_.State -eq 'device' -and $_.Serial -eq $Target })
    if ($online.Count -eq 0) {
        $online = @(Get-Devices | Where-Object { $_.State -eq 'device' -and (Test-WirelessSerial $_.Serial) })
    }
    if ($online.Count -eq 0) {
        throw "adb connect $Target reported success, but the device is not online yet. Check the phone screen for an authorization prompt."
    }

    Write-Host "Connected: $($online[0].Serial)"
    Save-CachedTarget -Target $Target
}

function Connect-Wireless {
    param([string]$ExplicitAddress)

    if ($ExplicitAddress) {
        $target = $ExplicitAddress.Trim()
        if ($target -notmatch ':\d+$' -and $target -notmatch '_adb\._tcp$' -and $target -notmatch '_adb-tls-connect\._tcp$') {
            $target = "$target`:$Port"
        }
        Connect-Target -Target $target
        return
    }

    $connectedWireless = @(Get-Devices | Where-Object {
        $_.State -eq 'device' -and (Test-WirelessSerial $_.Serial)
    })
    if ($connectedWireless.Count -gt 0) {
        Write-Host 'Wireless ADB device is already connected:'
        foreach ($device in $connectedWireless) {
            Write-Host "  $($device.Serial)"
        }
        Save-CachedTarget -Target $connectedWireless[0].Serial
        return
    }

    $targets = @(Get-MdnsTargets)
    $cached = Read-CachedTarget

    # mDNS can be suppressed (screen off, router mDNS filtering, legacy tcpip
    # mode). Fall back to the last address that connected successfully.
    $candidates = @()
    foreach ($target in $targets) {
        $candidates += $target.Target
    }
    if ($cached -and ($candidates -notcontains $cached)) {
        if ($candidates.Count -eq 0) {
            Write-Host "No device found via mDNS. Trying last connected address: $cached"
        }
        $candidates += $cached
    }

    if ($candidates.Count -eq 0) {
        throw @"
No wireless ADB device found via mDNS, and no previous connection is saved.
  1. Put the phone and this PC on the same Wi-Fi network.
  2. Turn on Developer options > Wireless debugging on the phone.
  3. First time only: run the task "ADB: Wireless pair (first time)" or
     'scripts/adb_wireless.ps1 pair -PairAddress <ip:port> -Code <code>'.
  4. If mDNS is blocked on your network, connect manually with
     'scripts/adb_wireless.ps1 connect -Address <ip:port>' using the IP address
     and port shown on the phone's Wireless debugging screen (this address is
     then remembered as a fallback).
"@
    }

    $errors = @()
    foreach ($target in $candidates) {
        try {
            Connect-Target -Target $target
            return
        }
        catch {
            $errors += $_.Exception.Message
        }
    }

    throw "Could not connect to any wireless device.`n$($errors -join "`n")"
}

function Pair-Wireless {
    param([string]$PairAddr, [string]$PairCode)

    if (-not $PairAddr) {
        $PairAddr = Read-Host 'Enter the IP:port shown in the pairing dialog'
    }
    if (-not $PairCode) {
        $PairCode = Read-Host 'Enter the 6-digit pairing code'
    }
    $PairAddr = $PairAddr.Trim()
    $PairCode = $PairCode.Trim()

    $result = Invoke-Adb -AdbArgs @('pair', $PairAddr, $PairCode)
    $text = ($result.Output -join "`n")
    if ($text) { Write-Host $text }

    if ($result.Code -ne 0 -or $text -notmatch 'Successfully paired') {
        throw @"
Pairing failed. Check that:
  - The IP:port is from the "Pair device with pairing code" dialog
    (it is NOT the connect port on the main Wireless debugging screen).
  - The 6-digit code is still valid (the dialog closes after a while;
    reopen it to get a new port and code).
"@
    }

    Write-Host 'Pairing succeeded. Waiting for the connect service, then connecting...'
    $lastError = $null
    for ($attempt = 1; $attempt -le 8; $attempt++) {
        Start-Sleep -Seconds 1
        try {
            Connect-Wireless
            return
        }
        catch {
            $lastError = $_.Exception.Message
        }
    }

    throw "Paired successfully, but automatic connection failed.`n$lastError`nOpen the Wireless debugging screen and run the connect task again."
}

function Enable-Tcpip {
    param([int]$TcpPort)

    $usbDevices = @(Get-Devices | Where-Object {
        $_.State -eq 'device' -and -not (Test-WirelessSerial $_.Serial)
    })
    if ($usbDevices.Count -eq 0) {
        throw 'No USB-connected Android device found. Connect the phone with a USB cable (USB debugging ON) first, or use Android 11+ Wireless debugging + pair.'
    }

    $serial = $usbDevices[0].Serial
    $ip = $null

    $addrResult = Invoke-Adb -AdbArgs @('-s', $serial, 'shell', 'ip', '-4', 'addr', 'show', 'wlan0')
    foreach ($line in $addrResult.Output) {
        if ($line -match 'inet\s+(\d+\.\d+\.\d+\.\d+)/') {
            $ip = $Matches[1]
            break
        }
    }

    if (-not $ip) {
        $routeResult = Invoke-Adb -AdbArgs @('-s', $serial, 'shell', 'ip', 'route')
        foreach ($line in $routeResult.Output) {
            if ($line -match 'src\s+(\d+\.\d+\.\d+\.\d+)') {
                $ip = $Matches[1]
                break
            }
        }
    }

    if (-not $ip) {
        throw "Could not determine the phone's Wi-Fi IP address. Check that Wi-Fi is connected on the phone."
    }

    Write-Host "Switching $serial to TCP port $TcpPort (phone IP: $ip) ..."
    $result = Invoke-Adb -AdbArgs @('-s', $serial, 'tcpip', "$TcpPort")
    $text = ($result.Output -join "`n")
    if ($text) { Write-Host $text }
    if ($result.Code -ne 0 -or $text -notmatch 'restarting in TCP mode') {
        throw "adb tcpip $TcpPort failed.`n$text"
    }

    Start-Sleep -Seconds 2
    Connect-Target -Target "$ip`:$TcpPort"
    Write-Host 'You can unplug the USB cable now. Repeat this USB step after a phone reboot.'
}

function Show-Status {
    Write-Host "adb: $script:Adb"

    $devices = Invoke-Adb -AdbArgs @('devices', '-l')
    Write-Host '--- adb devices ---'
    Write-Host ($devices.Output -join "`n")

    $mdns = Invoke-Adb -AdbArgs @('mdns', 'services')
    Write-Host '--- adb mdns services ---'
    Write-Host ($mdns.Output -join "`n")
}

try {
    Invoke-Adb -AdbArgs @('start-server') | Out-Null

    switch ($Command) {
        'connect' { Connect-Wireless -ExplicitAddress $Address }
        'pair'    { Pair-Wireless -PairAddr $PairAddress -PairCode $Code }
        'tcpip'   { Enable-Tcpip -TcpPort $Port }
        'status'  { Show-Status }
    }
}
catch {
    Write-Host ''
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
