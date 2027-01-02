<#>
.SYNOPSIS
    LinkDesk Hardware Preflight Comparison Script
    Compares two preflight JSON reports and generates a comparison Markdown.

.DESCRIPTION
    This script compares two LinkDesk hardware preflight JSON reports and generates
    a structured Markdown comparison highlighting similarities, differences, and
    validation requirements.

.EXAMPLE
    .\Compare-LinkDeskPreflight.ps1 -PrimaryReport ".\reports\LinkDesk_Preflight_HP-Victus.json" -SecondaryReport ".\reports\LinkDesk_Preflight_Acer-Swift-Go.json"
    .\Compare-LinkDeskPreflight.ps1 -PrimaryReport ".\reports\LinkDesk_Preflight_HP-Victus.json" -SecondaryReport ".\reports\LinkDesk_Preflight_Acer-Swift-Go.json" -OutputPath ".\comparison.md"

.NOTES
    This script is part of the LinkDesk Hardware Validation Preparation Kit (P0).
    It does not declare any transport as SUPPORTED based on comparison alone.
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateNotNullOrEmpty()]
    [string]$PrimaryReport,

    [Parameter(Mandatory=$true, Position=1)]
    [ValidateNotNullOrEmpty()]
    [string]$SecondaryReport,

    [Parameter()]
    [string]$OutputPath = ".\LinkDesk_Hardware_Comparison.md",

    [Parameter()]
    [string]$PrimaryLabel = "Primary",

    [Parameter()]
    [string]$SecondaryLabel = "Secondary"
)

#=============================================================================
# HELPER FUNCTIONS
#=============================================================================

function Get-SafeValue {
    param($obj, [string]$Path, $Default = "N/A")
    try {
        $value = $obj
        foreach ($part in $Path.Split('.')) {
            if ($null -eq $obj) { return "N/A" }
            $obj = $obj.$part
        }
        if ($null -eq $obj) { return "N/A" }
        return $obj
    }
    catch { return "ERROR" }
}

function Get-JsonProperty {
    param($obj, [string]$Path, $Default = "N/A")
    $value = Get-JsonProperty -obj $obj -Path $Path
    if ($value -eq "N/A") { return $Default }
    return $value
}

function Format-Value {
    param($value)
    if ($null -eq $value) { return "N/A" }
    if ($value -is [bool]) { return if ($value) { "Yes" } else { "No" } }
    if ($value -is [array]) { return ($value -join ", ") }
    return $value.ToString()
}

function Compare-Objects {
    param($val1, $val2, [string]$Label)
    $v1 = Format-Value $val1
    $v2 = Format-Value $val2
    $match = ($val1 -eq $val2)
    return @{
        Label = $Label
        Primary = $v1
        Secondary = $v2
        Match = $match
    }
}

function Format-Table {
    param([array]$Rows, [string[]]$Headers)
    $md = "| " + ($Headers -join " | ") + " |`n"
    $md += "| " + ($Headers | ForEach-Object { "---" }) -join " | " + " |`n"
    foreach ($row in $Rows) {
        $md += "| " + ($row -join " | ") + " |`n"
    }
    return $md
}

#=============================================================================
# MAIN
#=============================================================================

param(
    [Parameter(Mandatory=$true, Position=0)]
    [ValidateNotNullOrEmpty()]
    [string]$PrimaryReport,

    [Parameter(Mandatory=$true, Position=1)]
    [ValidateNotNullOrEmpty()]
    [string]$SecondaryReport,

    [Parameter()]
    [string]$OutputPath = ".\LinkDesk_Hardware_Comparison.md",

    [Parameter()]
    [string]$PrimaryLabel = "Primary",

    [Parameter()]
    [string]$SecondaryLabel = "Secondary"
)

# Validate input files
if (-not (Test-Path $PrimaryReport)) {
    Write-Error "Primary report not found: $PrimaryReport"
    exit 1
}
if (-not (Test-Path $SecondaryReport)) {
    Write-Error "Secondary report not found: $SecondaryReport"
    exit 1
}

Write-Host "Loading reports..." -ForegroundColor Cyan
$Primary = Get-Content $PrimaryReport | ConvertFrom-Json
$Secondary = Get-Content $SecondaryReport | ConvertFrom-Json

$PrimaryLabel = if ($Primary.DeviceLabel) { $Primary.DeviceLabel } else { $PrimaryLabel }
$SecondaryLabel = if ($Secondary.DeviceLabel) { $Secondary.DeviceLabel } else { $SecondaryLabel }

Write-Host "Comparing: $PrimaryLabel vs $SecondaryLabel" -ForegroundColor Cyan

#=============================================================================
# COMPARISON FUNCTIONS
#=============================================================================

function Compare-Values {
    param($v1, $v2, [string]$Label)
    $v1f = if ($null -eq $v1) { "N/A" } elseif ($v1 -is [bool]) { if ($v1) { "Yes" } else { "No" } } elseif ($v1 -is [array]) { $v1 -join ", " } else { $v1.ToString() }
    $v2f = if ($null -eq $v2) { "N/A" } elseif ($v2 -is [bool]) { if ($v2) { "Yes" } else { "No" } } elseif ($v2 -is [array]) { $v2 -join ", " } else { $v2.ToString() }
    $match = ($val1 -eq $val2)
    return [pscustomobject]@{
        Property = $Label
        Primary = $v1f
        Secondary = $v2f
        Match = $match
    }
}

#=============================================================================
# COMPARISONS
#=============================================================================

$comparisons = @()

#----------------------------------------
# OS Comparison
#----------------------------------------
$osComparisons = @(
    [pscustomobject]@{ Property = "Edition"; Primary = $Primary.Os.Edition; Secondary = $Secondary.Os.Edition; Match = ($Primary.Os.Edition -eq $Secondary.Os.Edition) }
    [pscustomobject]@{ Property = "Version"; Primary = $Primary.Os.Version; Secondary = $Secondary.Os.Version; Match = ($Primary.Os.Version -eq $Secondary.Os.Version) }
    [pscustomobject]@{ Property = "Build Number"; Primary = $Primary.Os.BuildNumber; Secondary = $Secondary.Os.BuildNumber; Match = ($Primary.Os.BuildNumber -eq $Secondary.Os.BuildNumber) }
    [pscustomobject]@{ Property = "Architecture"; Primary = $Primary.Os.Architecture; Secondary = $Secondary.Os.Architecture; Match = ($Primary.Os.Architecture -eq $Secondary.Os.Architecture) }
    [pscustomobject]@{ Property = "Build Lab"; Primary = $Primary.Os.BuildLab; Secondary = $Secondary.Os.BuildLab; Match = ($Primary.Os.BuildLab -eq $Secondary.Os.BuildLab) }
    [pscustomobject]@{ Property = "Manufacturer"; Primary = $Primary.Os.Manufacturer; Secondary = $Secondary.Os.Manufacturer; Match = ($Primary.Os.Manufacturer -eq $Secondary.Os.Manufacturer) }
    [pscustomobject]@{ Property = "Model"; Primary = $Primary.Os.Model; Secondary = $Secondary.Os.Model; Match = ($Primary.Os.Model -eq $Secondary.Os.Model) }
    [pscustomobject]@{ Property = "Total Memory (GB)"; Primary = $Primary.Os.TotalPhysicalMemoryGB; Secondary = $Secondary.Os.TotalPhysicalMemoryGB; Match = ($Primary.Os.TotalPhysicalMemoryGB -eq $Secondary.Os.TotalPhysicalMemoryGB) }
]

#----------------------------------------
# CPU and Memory
#----------------------------------------
$cpuComparisons = @(
    [pscustomobject]@{ Property = "CPU Name"; Primary = $Primary.CpuMemory.Cpu.Name; Secondary = $Secondary.CpuMemory.Cpu.Name; Match = ($Primary.CpuMemory.Cpu.Name -eq $Secondary.CpuMemory.Cpu.Name) }
    [pscustomobject]@{ Property = "Core Count"; Primary = $Primary.CpuMemory.Cpu.CoreCount; Secondary = $Secondary.CpuMemory.Cpu.CoreCount; Match = ($Primary.CpuMemory.Cpu.CoreCount -eq $Secondary.CpuMemory.Cpu.CoreCount) }
    [pscustomobject]@{ Property = "Logical Processors"; Primary = $Primary.CpuMemory.Cpu.LogicalProcessorCount; Secondary = $Secondary.CpuMemory.Cpu.LogicalProcessorCount; Match = ($Primary.CpuMemory.Cpu.LogicalProcessorCount -eq $Secondary.CpuMemory.Cpu.LogicalProcessorCount) }
    [pscustomobject]@{ Property = "Max Clock (MHz)"; Primary = $Primary.CpuMemory.Cpu.MaxClockSpeedMHz; Secondary = $Secondary.CpuMemory.Cpu.MaxClockSpeedMHz; Match = ($Primary.CpuMemory.Cpu.MaxClockSpeedMHz -eq $Secondary.CpuMemory.Cpu.MaxClockSpeedMHz) }
    [pscustomobject]@{ Property = "Total Memory (GB)"; Primary = $Primary.CpuMemory.Memory.TotalPhysicalMemoryGB; Secondary = $Secondary.CpuMemory.Memory.TotalPhysicalMemoryGB; Match = ($Primary.CpuMemory.Memory.TotalPhysicalMemoryGB -eq $Secondary.CpuMemory.Memory.TotalPhysicalMemoryGB) }
]

#----------------------------------------
# Displays
#----------------------------------------
$displayComparisons = @(
    [pscustomobject]@{ Property = "Display Adapter Count"; Primary = $Primary.Displays.Count; Secondary = $Secondary.Displays.Count; Match = ($Primary.Displays.Count -eq $Secondary.Displays.Count) }
    [pscustomobject]@{ Property = "DPI Info"; Primary = ($Primary.Displays | Where-Object { $_.DpiInfo } | Select-Object -First 1).DpiInfo; Secondary = $Secondary.Displays | Where-Object { $_.DpiInfo } | Select-Object -First 1 | Select-Object -ExpandProperty DpiInfo; Match = $false }
]

#----------------------------------------
# Wi-Fi Comparison
#----------------------------------------
$wifiComparisons = @(
    [pscustomobject]@{ Property = "Wi-Fi Adapter Count"; Primary = $Primary.Wifi.Adapters.Count; Secondary = $Secondary.Wifi.Adapters.Count; Match = ($Primary.Wifi.Adapters.Count -eq $Secondary.Wifi.Adapters.Count) }
    [pscustomobject]@{ Property = "Wi-Fi Driver Info"; Primary = ($Primary.Wifi.DriverInfo | Out-String).Trim(); Secondary = $Secondary.Wifi.DriverInfo; Match = $false }
    [pscustomobject]@{ Property = "Current Connection"; Primary = ($Primary.Wifi.CurrentConnection | Out-String).Trim(); Secondary = $Secondary.Wifi.CurrentConnection; Match = $false }
    [pscustomobject]@{ Property = "Capabilities"; Primary = ($Primary.Wifi.Capabilities | Out-String).Trim(); Secondary = $Secondary.Wifi.Capabilities; Match = $false }
]

#----------------------------------------
# Bluetooth Comparison
#----------------------------------------
$btComparisons = @(
    [pscustomobject]@{ Property = "Bluetooth Adapter Count"; Primary = $Primary.Bluetooth.Adapters.Count; Secondary = $Secondary.Bluetooth.Adapters.Count; Match = ($Primary.Bluetooth.Adapters.Count -eq $Secondary.Bluetooth.Adapters.Count) }
    [pscustomobject]@{ Property = "Bluetooth Enabled"; Primary = $Primary.Bluetooth.IsEnabled; Secondary = $Secondary.Bluetooth.IsEnabled; Match = ($Primary.Bluetooth.IsEnabled -eq $Secondary.Bluetooth.IsEnabled) }
    [pscustomobject]@{ Property = "Bluetooth Service Status"; Primary = ($Primary.Bluetooth.ServiceStatus.Status); Secondary = $Secondary.Bluetooth.ServiceStatus.Status; Match = ($Primary.Bluetooth.ServiceStatus.Status -eq $Secondary.Bluetooth.ServiceStatus.Status) }
    [pscustomobject]@{ Property = "Bluetooth Radios Count"; Primary = $Primary.Bluetooth.Radios.Count; Secondary = $Secondary.Bluetooth.Radios.Count; Match = ($Primary.Bluetooth.Radios.Count -eq $Secondary.Bluetooth.Radios.Count) }
]

#----------------------------------------
# Network Interfaces
#----------------------------------------
$netComparisons = @(
    [pscustomobject]@{ Property = "Network Interface Count"; Primary = $Primary.Network.Interfaces.Count; Secondary = $Secondary.Network.Interfaces.Count; Match = ($Primary.Network.Interfaces.Count -eq $Secondary.Network.Interfaces.Count) }
    [pscustomobject]@{ Property = "Firewall Profiles Count"; Primary = $Primary.Firewall.Profiles.Count; Secondary = $Secondary.Firewall.Profiles.Count; Match = ($Primary.Firewall.Profiles.Count -eq $Secondary.Firewall.Profiles.Count) }
    [pscustomobject]@{ Property = "Network Profiles Count"; Primary = $Primary.Network.ConnectionProfiles.Count; Secondary = $Secondary.Network.ConnectionProfiles.Count; Match = ($Primary.Network.ConnectionProfiles.Count -eq $Secondary.Network.ConnectionProfiles.Count) }
]

#----------------------------------------
# Firewall Profiles
#----------------------------------------
$fwComparisons = @(
    [pscustomobject]@{ Property = "Firewall Profile Count"; Primary = $Primary.Firewall.Profiles.Count; Secondary = $Secondary.Firewall.Profiles.Count; Match = ($Primary.Firewall.Profiles.Count -eq $Secondary.Firewall.Profiles.Count) }
)

#----------------------------------------
# Development Environment
#----------------------------------------
$devComparisons = @(
    [pscustomobject]@{ Property = "Git Version"; Primary = $Primary.DevelopmentEnvironment.Git.Version; Secondary = $Secondary.DevelopmentEnvironment.Git.Version; Match = ($Primary.DevelopmentEnvironment.Git.Version -eq $Secondary.DevelopmentEnvironment.Git.Version) }
    [pscustomobject]@{ Property = "Rust Version"; Primary = $Primary.DevelopmentEnvironment.Rust.RustcVersion; Secondary = $Secondary.DevelopmentEnvironment.Rust.RustcVersion; Match = ($Primary.DevelopmentEnvironment.Rust.RustcVersion -eq $Secondary.DevelopmentEnvironment.Rust.RustcVersion) }
    [pscustomobject]@{ Property = "Cargo Version"; Primary = $Primary.DevelopmentEnvironment.Rust.CargoVersion; Secondary = $Secondary.DevelopmentEnvironment.Rust.CargoVersion; Match = ($Primary.DevelopmentEnvironment.Rust.CargoVersion -eq $Secondary.DevelopmentEnvironment.Rust.CargoVersion) }
    [pscustomobject]@{ Property = "Node.js Version"; Primary = $Primary.DevelopmentEnvironment.Node.Version; Secondary = $Secondary.DevelopmentEnvironment.Node.Version; Match = ($Primary.DevelopmentEnvironment.Node.Version -eq $Secondary.DevelopmentEnvironment.Node.Version) }
    [pscustomobject]@{ Property = "npm Version"; Primary = $Primary.DevelopmentEnvironment.Node.NpmVersion; Secondary = $Secondary.DevelopmentEnvironment.Node.NpmVersion; Match = ($Primary.DevelopmentEnvironment.Node.NpmVersion -eq $Secondary.DevelopmentEnvironment.Node.NpmVersion) }
    [pscustomobject]@{ Property = "Windows SDK"; Primary = ($Primary.DevelopmentEnvironment.WindowsSDK.KitsRoot); Secondary = $Secondary.DevelopmentEnvironment.WindowsSDK.KitsRoot; Match = ($Primary.DevelopmentEnvironment.WindowsSDK.KitsRoot -eq $Secondary.DevelopmentEnvironment.WindowsSDK.KitsRoot) }
    [pscustomobject]@{ Property = "Visual Studio"; Primary = ($Primary.DevelopmentEnvironment.VisualStudio | ConvertTo-Json -Depth 2); Secondary = $Secondary.DevelopmentEnvironment.VisualStudio; Match = $false }
    [pscustomobject]@{ Property = "WebView2 Version"; Primary = $Primary.DevelopmentEnvironment.WebView2.Version; Secondary = $Secondary.DevelopmentEnvironment.WebView2.Version; Match = ($Primary.DevelopmentEnvironment.WebView2.Version -eq $Secondary.DevelopmentEnvironment.WebView2.Version) }
    [pscustomobject]@{ Property = "Tauri CLI Version"; Primary = $Primary.DevelopmentEnvironment.TauriCLI.Version; Secondary = $Secondary.DevelopmentEnvironment.TauriCLI.Version; Match = ($Primary.DevelopmentEnvironment.TauriCLI.Version -eq $Secondary.DevelopmentEnvironment.TauriCLI.Version) }
]

#----------------------------------------
# Preliminary Assessment
#----------------------------------------
$assessmentComparisons = @(
    [pscustomobject]@{ Property = "Wi-Fi LAN"; Primary = $Primary.PreliminaryAssessment.WifiLan.Status; Secondary = $Secondary.PreliminaryAssessment.WifiLan.Status; Match = ($Primary.PreliminaryAssessment.WifiLan.Status -eq $Secondary.PreliminaryAssessment.WifiLan.Status) }
    [pscustomobject]@{ Property = "Manual IP"; Primary = $Primary.PreliminaryAssessment.ManualIp.Status; Secondary = $Secondary.PreliminaryAssessment.ManualIp.Status; Match = ($Primary.PreliminaryAssessment.ManualIp.Status -eq $Secondary.PreliminaryAssessment.ManualIp.Status) }
    [pscustomobject]@{ Property = "Bluetooth"; Primary = $Primary.PreliminaryAssessment.Bluetooth.Status; Secondary = $Secondary.PreliminaryAssessment.Bluetooth.Status; Match = ($Primary.PreliminaryAssessment.Bluetooth.Status -eq $Secondary.PreliminaryAssessment.Bluetooth.Status) }
    [pscustomobject]@{ Property = "Wi-Fi Direct"; Primary = $Primary.PreliminaryAssessment.WifiDirect.Status; Secondary = $Secondary.PreliminaryAssessment.WifiDirect.Status; Match = ($Primary.PreliminaryAssessment.WifiDirect.Status -eq $Secondary.PreliminaryAssessment.WifiDirect.Status) }
    [pscustomobject]@{ Property = "Mobile Hotspot"; Primary = $Primary.PreliminaryAssessment.MobileHotspot.Status; Secondary = $Secondary.PreliminaryAssessment.MobileHotspot.Status; Match = ($Primary.PreliminaryAssessment.MobileHotspot.Status -eq $Secondary.PreliminaryAssessment.MobileHotspot.Status) }
    [pscustomobject]@{ Property = "Ethernet"; Primary = $Primary.PreliminaryAssessment.Ethernet.Status; Secondary = $Secondary.PreliminaryAssessment.Ethernet.Status; Match = ($Primary.PreliminaryAssessment.Ethernet.Status -eq $Secondary.PreliminaryAssessment.Ethernet.Status) }
]

#=============================================================================
# GENERATE MARKDOWN
#=============================================================================

$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$markdown = "# LinkDesk Hardware Comparison Report`n"
$markdown += "`n**Primary Device:** $($Primary.DeviceLabel) ($PrimaryLabel)`n"
$markdown += "**Secondary Device:** $($Secondary.DeviceLabel) ($SecondaryLabel)`n"
$markdown += "**Comparison Time:** $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`n"
$markdown += "`n---`n`n"

$markdown += "# Executive Summary`n`n"

$matchCount = 0
$totalComparisons = 0

function Add-ComparisonTable {
    param([string]$Title, [array]$Comparisons)
    global: $markdown += "## $Title`n`n"
    global: $markdown += "| Property | $PrimaryLabel | $SecondaryLabel | Match |`n"
    global: $markdown += "|---|---|---|---|`n"
    foreach ($comp in $Comparisons) {
        $matchIcon = if ($comp.Match) { "✅" } else { "❌" }
        global: $markdown += "| $($comp.Property) | $($comp.Primary) | $($comp.Secondary) | $matchIcon |`n"
        global: $totalComparisons++
        if ($comp.Match) { global: $matchCount++ }
    }
    global: $markdown += "`n"
}

$markdown += "## Summary`n`n"
$total = 0
$matched = 0

function Add-Summary {
    param([string]$Category, [int]$Total, [int]$Matched)
    global: $markdown += "- **$Category**: $Matched / $Total match`n"
    global: $total += $Total
    global: $matched += $Matched
}

Add-Summary "OS" ($osComparisons.Count) ($osComparisons | Where-Object { $_.Match }).Count
Add-Summary "CPU/Memory" ($cpuComparisons.Count) ($cpuComparisons | Where-Object { $_.Match }).Count
Add-Summary "Displays" ($displayComparisons.Count) ($displayComparisons | Where-Object { $_.Match }).Count
Add-Summary "Wi-Fi" ($wifiComparisons.Count) ($wifiComparisons | Where-Object { $_.Match }).Count
Add-Summary "Bluetooth" ($btComparisons.Count) ($btComparisons | Where-Object { $_.Match }).Count
Add-Summary "Network/Firewall" ($netComparisons.Count + $fwComparisons.Count) (($netComparisons + $fwComparisons) | Where-Object { $_.Match }).Count
Add-Summary "Development Environment" ($devComparisons.Count) ($devComparisons | Where-Object { $_.Match }).Count
Add-Summary "Preliminary Assessment" ($assessmentComparisons.Count) ($assessmentComparisons | Where-Object { $_.Match }).Count

$markdown += "`n**Overall: $matched / $total comparisons match**`n`n"

$markdown += "`n---`n`n"
$markdown += "# Detailed Comparisons`n`n"

Add-ComparisonTable "Operating System" $osComparisons
Add-ComparisonTable "CPU & Memory" $cpuComparisons
Add-ComparisonTable "Displays" $displayComparisons
Add-ComparisonTable "Wi-Fi" $wifiComparisons
Add-ComparisonTable "Bluetooth" $btComparisons
Add-ComparisonTable "Network & Firewall" ($netComparisons + $fwComparisons)
Add-ComparisonTable "Development Environment" $devComparisons
Add-ComparisonTable "Preliminary Assessment" $assessmentComparisons

$markdown += "`n---`n`n"
$markdown += "## Detailed Findings`n`n"

# Detailed differences
$markdown += "## Key Differences`n`n"

function Add-Differences {
    param([array]$Comparisons, [string]$Category)
    $diffs = $Comparisons | Where-Object { -not $_.Match }
    if ($diffs.Count -gt 0) {
        global: $markdown += "### $Category`n`n"
        global: $markdown += "| Property | $PrimaryLabel | $SecondaryLabel |`n|---|---|---|`n"
        foreach ($diff in $diffs) {
            global: $markdown += "| $($diff.Property) | $($diff.Primary) | $($diff.Secondary) |`n"
        }
        global: $markdown += "`n"
    }
}

Add-Differences $osComparisons "Operating System"
Add-Differences $cpuComparisons "CPU & Memory"
Add-Differences $displayComparisons "Displays"
Add-Differences $wifiComparisons "Wi-Fi"
Add-Differences $btComparisons "Bluetooth"
Add-Differences $netComparisons "Network Interfaces"
Add-Differences $devComparisons "Development Environment"
Add-Differences $assessmentComparisons "Preliminary Assessment"

$markdown += "`n---`n`n"
$markdown += "## Validation Requirements`n`n"

$markdown += "## Validation Requirements`n`n"
$markdown += "| Transport | Status | Validation Required |`n|---|---|---|`n"
$markdown += "| Wi-Fi LAN | $($Primary.PreliminaryAssessment.WifiLan.Status) | Verify ping + TCP between laptops with internet disabled |`n"
$markdown += "| Manual IP | $($Primary.PreliminaryAssessment.ManualIp.Status) | Verify manual IP connectivity with internet disabled |`n"
$markdown += "| Bluetooth RFCOMM | $($Primary.PreliminaryAssessment.Bluetooth.Status) | Pair → RFCOMM echo → TLS session on both laptops |`n"
$markdown += "| Wi-Fi Direct | $($Primary.PreliminaryAssessment.WifiDirect.Status) | Windows Pairing → WFD Session → TLS over session (Test A on both laptops) |`n"
$markdown += "| Mobile Hotspot | $($Primary.PreliminaryAssessment.MobileHotspot.Status) | Manual activation → mDNS discovery → TLS session |`n"
$markdown += "| Ethernet | $($Primary.PreliminaryAssessment.Ethernet.Status) | Static IP + mDNS + TLS works both directions |`n"
$markdown += "`n`n"

$markdown += "## Hardware Validation Gate`n`n"
$markdown += "**Required Gate:** Both Test A (Native Wi-Fi Direct) and Test B (Bluetooth RFCOMM) must pass on **both** laptops with internet disabled before proceeding to product implementation.`n`n"
$markdown += "- Test A must pass on HP Victus **and** Acer Swift Go (normal + elevated execution)`n"
$markdown += "- Test B must pass on HP Victus **and** Acer Swift Go (unpackaged, Wi-Fi disabled)`n"
$markdown += "- Both tests must work with internet disabled`n`n"

$markdown += "`n---`n`n"
$markdown += "*Report generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')*`n"
$markdown += "`n*Comparison based on preflight inventory only. Not a substitute for physical hardware validation.*`n"

# Output
$OutputPath = $OutputPath
$markdown | Out-File -FilePath $OutputPath -Encoding UTF8 -NoNewline
Write-Host "Comparison report written to: $OutputPath" -ForegroundColor Green