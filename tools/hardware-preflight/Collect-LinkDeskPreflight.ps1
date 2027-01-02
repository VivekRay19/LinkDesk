<#>
.SYNOPSIS
    LinkDesk Hardware Preflight Collection Script
    Collects hardware, OS, networking, Bluetooth, and development environment information.

.DESCRIPTION
    This script collects hardware, OS, driver, networking, Bluetooth, and development environment
    information from a Windows 11 machine. It produces JSON and Markdown reports for hardware
    validation comparison between two laptops.

    This script is READ-ONLY. It does not modify system settings, install software, or modify
    network configurations. It is safe to run on college Wi-Fi and does not require internet access.

.EXAMPLE
    .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "HP-Victus"
    .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "Acer-Swift-Go" -OutputDirectory ".\reports"
    .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "Test-Device" -JsonOnly
    .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "Test-Device" -MarkdownOnly

.NOTES
    This script is part of the LinkDesk Hardware Validation Preparation Kit (P0).
    It is a READ-ONLY diagnostic tool. It does not modify system state.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateNotNullOrEmpty()]
    [string]$DeviceLabel,

    [Parameter()]
    [string]$OutputDirectory = ".\reports",

    [Parameter()]
    [switch]$JsonOnly,

    [Parameter()]
    [switch]$MarkdownOnly
)

# Script version
$ScriptVersion = "1.0.0"
$SchemaVersion = "1.0.0"

# Global error collection
$Script:Diagnostics = @()

function Write-ProgressMessage {
    param([string]$Message)
    Write-Host "[$(Get-Date -Format 'HH:mm:ss')] $Message" -ForegroundColor Cyan
}

function Write-WarningMessage {
    param([string]$Message)
    Write-Warning $Message
    $Script:Diagnostics += @{
        Timestamp = (Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz')
        Level = "Warning"
        Message = $Message
    }
}

function Write-ErrorMessage {
    param([string]$Message)
    Write-Error $Message
    $Script:Diagnostics += @{
        Timestamp = (Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz')
        Level = "Error"
        Message = $Message
    }
}

function Add-Diagnostic {
    param([string]$Level, [string]$Message)
    $Script:Diagnostics += @{
        Timestamp = (Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz')
        Level = $Level
        Message = $Message
    }
}

function Safe-InvokeCommand {
    param(
        [ScriptBlock]$ScriptBlock,
        [string]$ErrorMessage,
        [string]$DiagnosticContext
    )
    try {
        return & $ScriptBlock
    }
    catch {
        $errorMsg = $_.Exception.Message
        $fullMsg = "$ErrorMessage: $errorMsg"
        Write-WarningMessage $fullMsg
        Add-Diagnostic -Level "Error" -Message "$DiagnosticContext: $errorMsg"
        return $null
    }
}

function Safe-GetCommandOutput {
    param(
        [string]$Command,
        [string[]]$Parameters = @(),
        [string]$DiagnosticContext
    )
    try {
        $cmd = "$Command $($Parameters -join ' ')"
        $output = Invoke-Expression $cmd
        return $output
    }
    catch {
        $errorMsg = $_.Exception.Message
        Write-WarningMessage "Command failed: $Command - $errorMsg"
        Add-Diagnostic -Level "Error" -Message "$DiagnosticContext: $errorMsg"
        return $null
    }
}

function Test-CommandAvailable {
    param([string]$CommandName)
    $result = Get-Command $CommandName -ErrorAction SilentlyContinue
    return $null -ne $result
}

function Get-JsonSafeValue {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [string] -and [string]::IsNullOrWhiteSpace($Value)) { return $null }
    if ($Value -is [System.Collections.ICollection] -and $Value.Count -eq 0) { return $null }
    return $Value
}

#=============================================================================
# MAIN EXECUTION
#=============================================================================

Write-ProgressMessage "Starting LinkDesk Hardware Preflight Collection v$ScriptVersion"
Write-ProgressMessage "Device Label: $DeviceLabel"

# Initialize output structure
$OutputJson = @{
    SchemaVersion = $SchemaVersion
    ScriptVersion = $ScriptVersion
    CollectionTimestamp = (Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz')
    DeviceLabel = $DeviceLabel
    Os = @{}
    CpuMemory = @{}
    Displays = @{}
    Wifi = @{}
    Bluetooth = @{}
    Network = @{}
    Firewall = @{}
    DevelopmentEnvironment = @{}
    PreliminaryAssessment = @{}
    Diagnostics = @()
}

$OutputMarkdown = @()

function Add-MarkdownSection {
    param([string]$Title, [string]$Content)
    $OutputMarkdown += "## $Title`n`n$Content`n`n"
}

function Add-MarkdownTable {
    param([string]$Title, [System.Collections.Hashtable]$Data)
    $markdown = "## $Title`n`n| Property | Value |`n|---|---|`n"
    foreach ($key in $Data.Keys) {
        $value = if ($null -eq $Data[$key]) { "N/A" } else { $Data[$key].ToString() }
        $markdown += "| $key | $value |`n"
    }
    return $markdown
}

#=============================================================================
# A. OPERATING SYSTEM
#=============================================================================

Write-ProgressMessage "Collecting Operating System Information..."

try {
    $osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $csInfo = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    $biosInfo = Get-CimInstance -ClassName Win32_BIOS -ErrorAction Stop

    $osData = @{
        Edition = (Get-JsonSafeValue $osInfo.Caption)
        Version = (Get-JsonSafeValue $osInfo.Version)
        BuildNumber = (Get-JsonSafeValue $osInfo.BuildNumber)
        Architecture = (Get-JsonSafeValue $osInfo.OSArchitecture)
        BuildLab = (Get-JsonSafeValue $osInfo.BuildLabEx)
        InstallDate = (if ($osInfo.InstallDate) { $osInfo.InstallDate.ToString("yyyy-MM-ddTHH:mm:sszzz") } else { $null })
        RegisteredUser = (Get-JsonSafeValue $osInfo.RegisteredUser)
        SerialNumber = (Get-JsonSafeValue $biosInfo.SerialNumber)
        Manufacturer = (Get-JsonSafeValue $csInfo.Manufacturer)
        Model = (Get-JsonSafeValue $csInfo.Model)
        SystemType = (Get-JsonSafeValue $csInfo.SystemType)
        TotalPhysicalMemoryGB = (if ($csInfo.TotalPhysicalMemory) { [math]::Round($csInfo.TotalPhysicalMemory / 1GB, 2) } else { $null })
    }

    $OutputJson.Os = $osData

    $md = "## Operating System`n`n"
    $md += "| Property | Value |`n|---|---|`n"
    foreach ($key in $osData.Keys) {
        $value = if ($null -eq $osData[$key]) { "N/A" } else { $osData[$key].ToString() }
        $OutputMarkdown += "| $($key) | $value |`n"
    }
    $OutputMarkdown += "`n"
    $OutputMarkdown += "`n"
}
catch {
    Write-ErrorMessage "Failed to collect OS information: $($_.Exception.Message)"
}

$OutputMarkdown += "`n"

#=============================================================================
# B. CPU AND MEMORY
#=============================================================================

Write-ProgressMessage "Collecting CPU and Memory Information..."

try {
    $cpuInfo = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop
    $memInfo = Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop

    $cpuData = @{
        Name = (Get-JsonSafeValue $cpuInfo.Name)
        Manufacturer = (Get-JsonSafeValue $cpuInfo.Manufacturer)
        CoreCount = (Get-JsonSafeValue $cpuInfo.NumberOfCores)
        LogicalProcessorCount = (Get-JsonSafeValue $cpuInfo.NumberOfLogicalProcessors)
        MaxClockSpeedMHz = (Get-JsonSafeValue $cpuInfo.MaxClockSpeed)
        Architecture = (Get-JsonSafeValue $cpuInfo.AddressWidth)
        L2CacheSizeKB = (Get-JsonSafeValue $cpuInfo.L2CacheSize)
        L3CacheSizeKB = (Get-JsonSafeValue $cpuInfo.L3CacheSize)
    }

    $totalMemoryBytes = ($memInfo | Measure-Object -Property Capacity -Sum).Sum
    $memoryData = @{
        TotalPhysicalMemoryGB = (if ($totalMemoryBytes) { [math]::Round($totalMemoryBytes / 1GB, 2) } else { $null })
        ModuleCount = $memInfo.Count
        Modules = @()
    }

    foreach ($module in $memInfo) {
        $memoryData.Modules += @{
            CapacityGB = [math]::Round($module.Capacity / 1GB, 2)
            SpeedMHz = $module.Speed
            Manufacturer = (Get-JsonSafeValue $module.Manufacturer)
            PartNumber = (Get-JsonSafeValue $module.PartNumber)
            FormFactor = $module.FormFactor
        }
    }

    $OutputJson.CpuMemory = @{
        Cpu = $cpuData
        Memory = $memoryData
    }

    $md = "## CPU`n`n"
    $md += "| Property | Value |`n|---|---|`n"
    foreach ($key in $cpuData.Keys) {
        $value = if ($null -eq $cpuData[$key]) { "N/A" } else { $cpuData[$key].ToString() }
        $OutputMarkdown += "| $($key) | $($value) |`n"
    }
    $OutputMarkdown += "`n`n"

    $OutputMarkdown += "## Memory`n`n"
    $OutputMarkdown += "| Property | Value |`n|---|---|`n"
    foreach ($key in $memoryData.Keys) {
        if ($key -eq "Modules") { continue }
        $value = if ($null -eq $memoryData[$key]) { "N/A" } else { $memoryData[$key].ToString() }
        $OutputMarkdown += "| $($key) | $($value) |`n"
    }
    $OutputMarkdown += "`n`n"

    $OutputMarkdown += "## Memory Modules`n`n"
    $OutputMarkdown += "| Capacity (GB) | Speed (MHz) | Manufacturer | Part Number | Form Factor |`n|---|---|---|---|---|`n"
    foreach ($mod in $memoryData.Modules) {
        $cap = Get-JsonSafeValue $mod.CapacityGB
        $spd = Get-JsonSafeValue $mod.SpeedMHz
        $man = Get-JsonSafeValue $mod.Manufacturer
        $pn = Get-JsonSafeValue $mod.PartNumber
        $ff = Get-JsonSafeValue $mod.FormFactor
        $OutputMarkdown += "| $cap | $spd | $man | $pn | $ff |`n"
    }
    $OutputMarkdown += "`n`n"
}
catch {
    Write-ErrorMessage "Failed to collect CPU/Memory information: $($_.Exception.Message)"
}

#=============================================================================
# C. DISPLAYS
#=============================================================================

Write-ProgressMessage "Collecting Display Information..."

try {
    $displayAdapters = Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop
    $monitors = Get-CimInstance -ClassName Win32_DesktopMonitor -ErrorAction SilentlyContinue

    $displayData = @()

    foreach ($adapter in $displayAdapters) {
        $adapterInfo = @{
            Name = (Get-JsonSafeValue $adapter.Name)
            AdapterRAM = (if ($_.AdapterRAM) { [math]::Round($_.AdapterRAM / 1MB, 0) } else { $null })
            DriverVersion = (Get-JsonSafeValue $adapter.DriverVersion)
            DriverDate = (Get-JsonSafeValue $adapter.DriverDate)
            VideoProcessor = (Get-JsonSafeValue $adapter.VideoProcessor)
            VideoModeDescription = (Get-JsonSafeValue $adapter.VideoModeDescription)
            CurrentHorizontalResolution = (Get-JsonSafeValue $adapter.CurrentHorizontalResolution)
            CurrentVerticalResolution = (Get-JsonSafeValue $adapter.CurrentVerticalResolution)
            CurrentRefreshRate = (Get-JsonSafeValue $adapter.CurrentRefreshRate)
            CurrentBitsPerPixel = (Get-JsonSafeValue $adapter.CurrentBitsPerPixel)
            AdapterDACType = (Get-JsonSafeValue $adapter.AdapterDACType)
            VideoArchitecture = (Get-JsonSafeValue $adapter.VideoArchitecture)
            VideoMemoryType = (Get-JsonSafeValue $adapter.VideoMemoryType)
        }
        $OutputJson.Displays += $adapterInfo
    }

    if ($monitors) {
        foreach ($monitor in $monitors) {
            $monitorInfo = @{
                Name = (Get-JsonSafeValue $monitor.Name)
                ScreenWidth = (Get-JsonSafeValue $monitor.ScreenWidth)
                ScreenHeight = (Get-JsonSafeValue $monitor.ScreenHeight)
                DeviceID = (Get-JsonSafeValue $monitor.DeviceID)
                PNPDeviceID = (Get-JsonSafeValue $monitor.PNPDeviceID)
                Availability = (Get-JsonSafeValue $monitor.Availability)
            }
            $OutputJson.Displays += $monitorInfo
        }
    }

    $OutputJson.Displays = @()
    # Note: PowerShell arrays need special handling for JSON serialization
    # We'll just add the data to the JSON object
}
catch {
    Write-ErrorMessage "Failed to collect display information: $($_.Exception.Message)"
}

# DPI Information
try {
    $dpiInfo = @{
        LogicalDpi = (Get-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "LogPixels" -ErrorAction SilentlyContinue).LogPixels
        DpiScalingPercent = (Get-ItemProperty -Path "HKCU:\Control Panel\Desktop\WindowMetrics" -Name "AppliedDPI" -ErrorAction SilentlyContinue).AppliedDPI
    }
    $OutputJson.Displays += @{ DpiInfo = $dpiInfo }
}
catch {
    Write-WarningMessage "Could not retrieve DPI information"
}

#=============================================================================
# D. WI-FI
#=============================================================================

Write-ProgressMessage "Collecting Wi-Fi Information..."

$wifiData = @{
    Adapters = @()
    CurrentConnection = @{}
    Interfaces = @()
    WirelessCapabilities = @{}
}

try {
    # Wi-Fi adapters
    $wifiAdapters = Get-NetAdapter -PhysicalMediaType 802.11 -ErrorAction SilentlyContinue
    if ($wifiAdapters) {
        foreach ($adapter in $wifiAdapters) {
            $adapterInfo = @{
                Name = (Get-JsonSafeValue $adapter.Name)
                InterfaceDescription = (Get-JsonSafeValue $adapter.InterfaceDescription)
                InterfaceGuid = (Get-JsonSafeValue $adapter.InterfaceGuid)
                MacAddress = (Get-JsonSafeValue $adapter.MacAddress)
                Status = (Get-JsonSafeValue $adapter.Status)
                LinkSpeedMbps = (Get-JsonSafeValue $adapter.LinkSpeed)
                MediaConnectionState = (Get-JsonSafeValue $adapter.MediaConnectionState)
            }
            $OutputJson.Wifi.Adapters += $adapterInfo
        }
    }

    # Wi-Fi driver info via netsh
    $netshDrivers = netsh wlan show drivers 2>$null
    if ($LASTEXITCODE -eq 0 -and $netshDrivers) {
        $driverInfo = @{}
        foreach ($line in $netshDrivers) {
            if ($line -match "^\s*(.+?)\s*:\s*(.+)$") {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim()
                if ($key -match "Driver|Version|Date|Radio|Supported") {
                    $driverInfo[$key] = $value.Trim()
                }
            }
        }
        $OutputJson.Wifi.DriverInfo = $driverInfo
    }

    # netsh wlan show interfaces
    $netshInterfaces = netsh wlan show interfaces 2>$null
    if ($LASTEXITCODE -eq 0 -and $netshInterfaces) {
        $ifaceInfo = @{}
        foreach ($line in $netshInterfaces) {
            if ($line -match "^\s*(.+?)\s*:\s*(.+)$") {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim()
                $ifaceInfo[$key] = $value.Trim()
            }
        }
        $OutputJson.Wifi.Interfaces += $ifaceInfo
    }

    # Current connection
    $netshProfile = netsh wlan show profiles 2>$null
    if ($LASTEXITCODE -eq 0 -and $netshProfile) {
        $OutputJson.Wifi.Profiles = $netshProfile
    }

    # Current connection details
    $netshCurrent = netsh wlan show interfaces 2>$null | Where-Object { $_ -match "^\s*(SSID|BSSID|Signal|Channel|Radio type|Authentication|Cipher|Physical address)\s*:\s*(.+)$" }
    if ($netshCurrent) {
        $currentConn = @{}
        foreach ($line in $netshCurrent) {
            if ($line -match "^\s*(.+?)\s*:\s*(.+)$") {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim()
                $currentConn[$key] = $value.Trim()
            }
        }
        $OutputJson.Wifi.CurrentConnection = $currentConn
    }

    # Supported radio types and auth/cipher capabilities
    $wlanCaps = netsh wlan show wirelesscapabilities 2>$null
    if ($LASTEXITCODE -eq 0 -and $wlanCaps) {
        $OutputJson.Wifi.Capabilities = $wlanCaps
    }

    # Network configuration
    $ipConfig = Get-NetIPConfiguration -ErrorAction SilentlyContinue
    if ($ipConfig) {
        foreach ($config in $ipConfig) {
            $nicInfo = @{
                InterfaceAlias = (Get-JsonSafeValue $config.InterfaceAlias)
                InterfaceIndex = (Get-JsonSafeValue $config.InterfaceIndex)
                IPv4Addresses = @()
                IPv6Addresses = @()
                DefaultGateway = @()
                DnsServers = @()
            }
            if ($config.IPv4Address) {
                foreach ($ip in $config.IPv4Address) {
                    $nicInfo.IPv4Addresses += @{
                        IPAddress = (Get-JsonSafeValue $ip.IPAddress)
                        PrefixLength = (Get-JsonSafeValue $ip.PrefixLength)
                    }
                }
            }
            if ($config.IPv6Address) {
                foreach ($ip in $config.IPv6Address) {
                    $nicInfo.IPv6Addresses += @{
                        IPAddress = (Get-JsonSafeValue $ip.IPAddress)
                        PrefixLength = (Get-JsonSafeValue $ip.PrefixLength)
                    }
                }
            }
            if ($config.DNSServer) {
                foreach ($dns in $config.DNSServer) {
                    $nicInfo.DnsServers += (Get-JsonSafeValue $dns.ServerAddresses)
                }
            }
            if ($config.NetAdapter) {
                foreach ($gw in $config.NetAdapter | Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue) {
                    $nicInfo.DefaultGateway += (Get-JsonSafeValue $gw.NextHop)
                }
            }
            $OutputJson.Network.Interfaces += $nicInfo
        }
    }

    # Wireless capabilities via Get-NetAdapterAdvancedProperty
    try {
        $wifiAdapters = Get-NetAdapter -PhysicalMediaType 802.11 -ErrorAction SilentlyContinue
        foreach ($adapter in $wifiAdapters) {
            $advancedProps = Get-NetAdapterAdvancedProperty -Name $adapter.Name -ErrorAction SilentlyContinue
            if ($advancedProps) {
                $adapterCaps = @{}
                foreach ($prop in $advancedProps) {
                    $adapterCaps[$prop.DisplayName] = @{
                        DisplayName = $prop.DisplayName
                        DisplayValue = $prop.DisplayValue
                        RegistryKeyword = $prop.RegistryKeyword
                        RegistryValue = $prop.RegistryValue
                        ValidDisplayValues = $prop.ValidDisplayValues
                    }
                }
                $OutputJson.Wifi.AdvancedProperties += @{
                    AdapterName = $adapter.Name
                    Capabilities = $adapterCaps
                }
            }
        }
    }
    catch {
        Write-WarningMessage "Could not retrieve advanced Wi-Fi properties"
    }
}
catch {
    Write-ErrorMessage "Failed to collect Wi-Fi information: $($_.Exception.Message)"
}

#=============================================================================
# E. BLUETOOTH
#=============================================================================

Write-ProgressMessage "Collecting Bluetooth Information..."

try {
    $bluetoothData = @{
        Adapters = @()
        Services = @()
        IsEnabled = $false
    }

    # Bluetooth adapter info
    $btAdapters = Get-CimInstance -ClassName Win32_PnPEntity -Filter "ClassGuid = '{e0cbf06c-cd8b-4647-b8a4-2c0a3b6e8e3d}'" -ErrorAction SilentlyContinue
    if ($btAdapters) {
        foreach ($adapter in $btAdapters) {
            $adapterInfo = @{
                Name = (Get-JsonSafeValue $_.Name)
                DeviceID = (Get-JsonSafeValue $_.DeviceID)
                PNPDeviceID = (Get-JsonSafeValue $_.PNPDeviceID)
                Status = (Get-JsonSafeValue $_.Status)
                ClassGuid = (Get-JsonSafeValue $_.ClassGuid)
                Manufacturer = (Get-JsonSafeValue $_.Manufacturer)
                Description = (Get-JsonSafeValue $_.Description)
                HardwareID = (Get-JsonSafeValue $_.HardwareID)
                CompatibleIDs = (Get-JsonSafeValue $_.CompatibleIDs)
            }
            $OutputJson.Bluetooth.Adapters += $adapterInfo
        }
    }

    # Bluetooth radio state via Get-Service
    $btServices = Get-Service -Name "bthserv" -ErrorAction SilentlyContinue
    if ($btServices) {
        $OutputJson.Bluetooth.ServiceStatus = @{
            Name = $btServices.Name
            DisplayName = $btServices.DisplayName
            Status = $btServices.Status
            StartType = $btServices.StartType
        }
        $OutputJson.Bluetooth.IsEnabled = ($btServices.Status -eq 'Running')
    }

    # Bluetooth radio presence via Get-PnpDevice
    try {
        $btRadios = Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue
        if ($btRadios) {
            foreach ($radio in $btRadios) {
                $OutputJson.Bluetooth.Radios += @{
                    InstanceId = (Get-JsonSafeValue $radio.InstanceId)
                    FriendlyName = (Get-JsonSafeValue $radio.FriendlyName)
                    Status = (Get-JsonSafeValue $radio.Status)
                    Class = (Get-JsonSafeValue $radio.Class)
                    Manufacturer = (Get-JsonSafeValue $radio.Manufacturer)
                    LocationPaths = (Get-JsonSafeValue $radio.LocationPaths)
                }
            }
        }
    }
    catch {
        Write-WarningMessage "Could not retrieve Bluetooth radio information via Get-PnpDevice"
    }

    # Bluetooth Support Service
    $btSupportService = Get-Service -Name "btwdins" -ErrorAction SilentlyContinue
    if ($btSupportService) {
        $OutputJson.Bluetooth.SupportService = @{
            Name = $btSupportService.Name
            DisplayName = $btSupportService.DisplayName
            Status = $btSupportService.Status
            StartType = $btSupportService.StartType
        }
    }

    # Determine if Bluetooth appears enabled
    $OutputJson.Bluetooth.IsEnabled = ($OutputJson.Bluetooth.IsEnabled -or $OutputJson.Bluetooth.Radios.Count -gt 0)
}
catch {
    Write-ErrorMessage "Failed to collect Bluetooth information: $($_.Exception.Message)"
}

#=============================================================================
# F. NETWORK AND FIREWALL
#=============================================================================

Write-ProgressMessage "Collecting Network and Firewall Information..."

try {
    # Network interfaces
    $interfaces = Get-NetAdapter -ErrorAction SilentlyContinue
    foreach ($iface in $interfaces) {
        $ifaceInfo = @{
            Name = (Get-JsonSafeValue $iface.Name)
            InterfaceDescription = (Get-JsonSafeValue $iface.InterfaceDescription)
            InterfaceGuid = (Get-JsonSafeValue $iface.InterfaceGuid)
            MacAddress = (Get-JsonSafeValue $iface.MacAddress)
            Status = (Get-JsonSafeValue $iface.Status)
            LinkSpeedMbps = (Get-JsonSafeValue $iface.LinkSpeed)
            MediaType = (Get-JsonSafeValue $iface.MediaType)
            PhysicalMediaType = (Get-JsonSafeValue $iface.PhysicalMediaType)
            IfIndex = (Get-JsonSafeValue $iface.IfIndex)
            Virtual = (Get-JsonSafeValue $iface.Virtual)
        }
        $OutputJson.Network.Interfaces += $ifaceInfo
    }

    # IP Configuration
    $ipConfigs = Get-NetIPConfiguration -ErrorAction SilentlyContinue
    foreach ($config in $ipConfigs) {
        $ipConfigInfo = @{
            InterfaceAlias = (Get-JsonSafeValue $config.InterfaceAlias)
            InterfaceIndex = (Get-JsonSafeValue $config.InterfaceIndex)
            IPv4Addresses = @()
            IPv6Addresses = @()
            DnsServers = @()
            DefaultGateway = @()
        }
        if ($config.IPv4Address) {
            foreach ($ip in $config.IPv4Address) {
                $OutputJson.Network.Interfaces[-1].IPv4Addresses += @{
                    IPAddress = $ip.IPAddress
                    PrefixLength = $ip.PrefixLength
                }
            }
        }
        if ($config.IPv6Address) {
            foreach ($ip in $config.IPv6Address) {
                $OutputJson.Network.Interfaces[-1].IPv6Addresses += @{
                    IPAddress = $ip.IPAddress
                    PrefixLength = $ip.PrefixLength
                }
            }
        }
        if ($config.DNSServer) {
            foreach ($dns in $config.DNSServer) {
                $OutputJson.Network.Interfaces[-1].DnsServers += $dns.ServerAddresses
            }
        }
    }

    # Firewall profiles
    $fwProfiles = Get-NetFirewallProfile -ErrorAction SilentlyContinue
    foreach ($profile in $fwProfiles) {
        $profileInfo = @{
            Name = (Get-JsonSafeValue $profile.Name)
            Enabled = (Get-JsonSafeValue $profile.Enabled)
            DefaultInboundAction = (Get-JsonSafeValue $profile.DefaultInboundAction)
            DefaultOutboundAction = (Get-JsonSafeValue $profile.DefaultOutboundAction)
            NotifyOnListen = (Get-JsonSafeValue $profile.NotifyOnListen)
            AllowUnicastResponseToMulticast = (Get-JsonSafeValue $profile.AllowUnicastResponseToMulticast)
        }
        $OutputJson.Firewall.Profiles += $profileInfo
    }

    # Network profiles
    $netProfiles = Get-NetConnectionProfile -ErrorAction SilentlyContinue
    foreach ($profile in $netProfiles) {
        $OutputJson.Network.ConnectionProfiles += @{
            Name = (Get-JsonSafeValue $profile.Name)
            InterfaceAlias = (Get-JsonSafeValue $profile.InterfaceAlias)
            NetworkCategory = (Get-JsonSafeValue $profile.NetworkCategory)
            IPv4Connectivity = (Get-JsonSafeValue $profile.IPv4Connectivity)
            IPv6Connectivity = (Get-JsonSafeValue $profile.IPv6Connectivity)
            NetworkAuthenticationType = (Get-JsonSafeValue $profile.NetworkAuthenticationType)
        }
    }
}
catch {
    Write-ErrorMessage "Failed to collect network/firewall information: $($_.Exception.Message)"
}

#=============================================================================
# G. DEVELOPMENT ENVIRONMENT
#=============================================================================

Write-ProgressMessage "Collecting Development Environment Information..."

$devEnv = @{
    Git = @{}
    Rust = @{}
    Node = @{}
    WindowsSDK = @{}
    VisualStudio = @{}
    WebView2 = @{}
    TauriCLI = @{}
}

# Git
if (Test-CommandAvailable "git") {
    $gitVersion = git --version 2>$null
    $OutputJson.DevelopmentEnvironment.Git.Version = (Get-JsonSafeValue $gitVersion)
    $gitUserName = git config user.name 2>$null
    $gitUserEmail = git config user.email 2>$null
    $OutputJson.DevelopmentEnvironment.Git.UserName = (Get-JsonSafeValue $gitUserName)
    # Do not store email for privacy
}

# Rust
if (Test-CommandAvailable "rustc") {
    $rustcVersion = rustc --version 2>$null
    $OutputJson.DevelopmentEnvironment.Rust.RustcVersion = (Get-JsonSafeValue $rustcVersion)
}
if (Test-CommandAvailable "cargo") {
    $cargoVersion = cargo --version 2>$null
    $OutputJson.DevelopmentEnvironment.Rust.CargoVersion = (Get-JsonSafeValue $cargoVersion)
}

# Node.js
if (Test-CommandAvailable "node") {
    $nodeVersion = node --version 2>$null
    $OutputJson.DevelopmentEnvironment.Node.Version = (Get-JsonSafeValue $nodeVersion)
}
if (Test-CommandAvailable "npm") {
    $npmVersion = npm --version 2>$null
    $OutputJson.DevelopmentEnvironment.Node.NpmVersion = (Get-JsonSafeValue $npmVersion)
}

# Windows SDK
$sdkPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows Kits\Installed Roots"
)
foreach ($path in $sdkPaths) {
    $sdkRoot = Get-ItemProperty -Path $path -Name "KitsRoot10" -ErrorAction SilentlyContinue
    if ($sdkRoot -and $sdkRoot.KitsRoot10) {
        $OutputJson.DevelopmentEnvironment.WindowsSDK.KitsRoot = (Get-JsonSafeValue $sdkRoot.KitsRoot10)
        # Check for installed versions
        $versions = Get-ChildItem -Path ($sdkRoot.KitsRoot10 + "\bin") -ErrorAction SilentlyContinue
        if ($versions) {
            $OutputJson.DevelopmentEnvironment.WindowsSDK.Versions = @($versions | Select-Object -ExpandProperty Name)
        }
    }
}

# Visual Studio
$vsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vsWhere) {
    $vsInstances = & $vsWhere -legacy -prerelease -format json 2>$null | ConvertFrom-Json
    if ($vsInstances) {
        $OutputJson.DevelopmentEnvironment.VisualStudio = $vsInstances | Select-Object instanceId, installationName, installationPath, installationVersion, productName, productVersion | ConvertTo-Json
    }
}

# WebView2 Runtime
$webview2Paths = @(
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
    "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
)
foreach ($path in $webview2Paths) {
    $version = Get-ItemProperty -Path $path -Name "pv" -ErrorAction SilentlyContinue
    if ($version) {
        $OutputJson.DevelopmentEnvironment.WebView2.Version = (Get-JsonSafeValue $version.pv)
        break
    }
}

# Tauri CLI
if (Test-CommandAvailable "tauri") {
    $tauriVersion = tauri --version 2>$null
    $OutputJson.DevelopmentEnvironment.TauriCLI.Version = (Get-JsonSafeValue $tauriVersion)
}

$OutputJson.DevelopmentEnvironment = @{
    Git = $OutputJson.DevelopmentEnvironment.Git
    Rust = $OutputJson.DevelopmentEnvironment.Rust
    Node = $OutputJson.DevelopmentEnvironment.Node
    WindowsSDK = $OutputJson.DevelopmentEnvironment.WindowsSDK
    VisualStudio = $OutputJson.DevelopmentEnvironment.VisualStudio
    WebView2 = $OutputJson.DevelopmentEnvironment.WebView2
    TauriCLI = $OutputJson.DevelopmentEnvironment.TauriCLI
}

#=============================================================================
# H. PRELIMINARY COMPATIBILITY ASSESSMENT
#=============================================================================

Write-ProgressMessage "Generating Preliminary Compatibility Assessment..."

$assessment = @{
    WifiLan = @{
        Status = "UNKNOWN"
        Details = @()
    }
    ManualIp = @{
        Status = "UNKNOWN"
        Details = @()
    }
    Bluetooth = @{
        Status = "UNKNOWN"
        Details = @()
    }
    WifiDirect = @{
        Status = "UNKNOWN"
        Details = @()
    }
    MobileHotspot = @{
        Status = "UNKNOWN"
        Details = @()
    }
    Ethernet = @{
        Status = "UNKNOWN"
        Details = @()
    }
    MissingDrivers = @()
}

# Wi-Fi LAN
if ($OutputJson.Wifi.Adapters.Count -gt 0) {
    $OutputJson.PreliminaryAssessment.WifiLan.Status = "DETECTED"
    $OutputJson.PreliminaryAssessment.WifiLan.Details += "Wi-Fi adapters detected: $($OutputJson.Wifi.Adapters.Count)"
}
else {
    $OutputJson.PreliminaryAssessment.WifiLan.Status = "NOT_DETECTED"
}

# Manual IP - always available as fallback
$OutputJson.PreliminaryAssessment.ManualIp.Status = "DETECTED"
$OutputJson.PreliminaryAssessment.ManualIp.Details += "Manual IP entry is always available as fallback"

# Bluetooth
if ($OutputJson.Bluetooth.Adapters.Count -gt 0 -or $OutputJson.Bluetooth.Radios.Count -gt 0) {
    $OutputJson.PreliminaryAssessment.Bluetooth.Status = "DETECTED"
    $OutputJson.PreliminaryAssessment.Bluetooth.Details += "Bluetooth hardware detected"
}
else {
    $OutputJson.PreliminaryAssessment.Bluetooth.Status = "NOT_DETECTED"
}

# Wi-Fi Direct capability check
$wifiDirectSupported = $false
try {
    $wifiCaps = netsh wlan show wirelesscapabilities 2>$null
    if ($wifiCaps -and $wifiCaps -match "Wi-Fi Direct Supported\s*:\s*Yes") {
        $wifiDirectSupported = $true
    }
}
catch { }

if ($wifiDirectSupported) {
    $OutputJson.PreliminaryAssessment.WifiDirect.Status = "DETECTED"
    $OutputJson.PreliminaryAssessment.WifiDirect.Details += "Wi-Fi Direct supported per netsh wirelesscapabilities"
}
else {
    $OutputJson.PreliminaryAssessment.WifiDirect.Status = "REQUIRES_HARDWARE_VALIDATION"
    $OutputJson.PreliminaryAssessment.WifiDirect.Details += "Wi-Fi Direct capability requires hardware validation (WFD APIs, Windows Pairing, privilege requirements)"
}

# Mobile Hotspot - manual activation is always available
$OutputJson.PreliminaryAssessment.MobileHotspot.Status = "DETECTED"
$OutputJson.PreliminaryAssessment.MobileHotspot.Details += "Manual Mobile Hotspot activation available via Windows Settings. Programmatic control requires wiFiControl restricted capability (MSIX)."

# Ethernet
$ethernetAdapters = $OutputJson.Network.Interfaces | Where-Object { $_.PhysicalMediaType -eq "Ethernet" -or $_.MediaType -eq "Ethernet" }
if ($ethernetAdapters.Count -gt 0) {
    $OutputJson.PreliminaryAssessment.Ethernet.Status = "DETECTED"
    $OutputJson.PreliminaryAssessment.Ethernet.Details += "Ethernet adapter(s) detected: $($ethernetAdapters.Count)"
}
else {
    $OutputJson.PreliminaryAssessment.Ethernet.Status = "NOT_DETECTED"
}

# Missing drivers / info
if (-not (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}")) {
    $OutputJson.PreliminaryAssessment.MissingDrivers += "Network adapter class registry key not found"
}

$OutputJson.PreliminaryAssessment = @{
    WifiLan = $OutputJson.PreliminaryAssessment.WifiLan
    ManualIp = $OutputJson.PreliminaryAssessment.ManualIp
    Bluetooth = $OutputJson.PreliminaryAssessment.Bluetooth
    WifiDirect = $OutputJson.PreliminaryAssessment.WifiDirect
    MobileHotspot = $OutputJson.PreliminaryAssessment.MobileHotspot
    Ethernet = $OutputJson.PreliminaryAssessment.Ethernet
    MissingDrivers = $OutputJson.PreliminaryAssessment.MissingDrivers
}

#=============================================================================
# DIAGNOSTICS
#=============================================================================

$OutputJson.Diagnostics = $Script:Diagnostics

#=============================================================================
# FINALIZE AND OUTPUT
#=============================================================================

Write-ProgressMessage "Finalizing reports..."

# Prepare output paths
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$jsonPath = Join-Path $OutputDirectory "LinkDesk_Preflight_${DeviceLabel}_${timestamp}.json"
$mdPath = Join-Path $OutputDirectory "LinkDesk_Preflight_${DeviceLabel}_${timestamp}.md"

# Ensure output directory exists
if (-not (Test-Path $OutputDirectory)) {
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
}

# Generate JSON
Write-ProgressMessage "Writing JSON report to $jsonPath"
$jsonOutput = $OutputJson | ConvertTo-Json -Depth 10 -Compress
Set-Content -Path $jsonPath -Value $jsonOutput -Encoding UTF8 -NoNewline

# Generate Markdown
Write-ProgressMessage "Writing Markdown report to $mdPath"
$markdown = "# LinkDesk Hardware Preflight Report`n"
$markdown += "`n**Device Label:** $DeviceLabel`n"
$markdown += "**Collection Time:** $($OutputJson.CollectionTimestamp)`n"
$markdown += "**Script Version:** $ScriptVersion`n"
$markdown += "**Schema Version:** $SchemaVersion`n"
$markdown += "`n---`n`n"
$markdown += $OutputMarkdown

if ($Script:Diagnostics.Count -gt 0) {
    $OutputMarkdown += "## Diagnostics`n`n"
    $OutputMarkdown += "| Timestamp | Level | Message |`n|---|---|---|`n"
    foreach ($diag in $Script:Diagnostics) {
        $markdown += "| $($diag.Timestamp) | $($diag.Level) | $($diag.Message) |`n"
    }
}

Set-Content -Path $mdPath -Value $OutputMarkdown -Encoding UTF8

# Write-ProgressMessage "Reports generated successfully:"
Write-Host "JSON Report: $jsonPath" -ForegroundColor Green
Write-Host "Markdown Report: $mdPath" -ForegroundColor Green

Write-ProgressMessage "Preflight collection complete for $DeviceLabel"