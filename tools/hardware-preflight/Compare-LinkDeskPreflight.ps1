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

function Get-SafeProperty {
    param($obj, [string]$Path, $Default = "N/A")
    try {
        $value = $obj
        foreach ($part in $Path.Split('.')) {
            if ($null -eq $value -or $value -eq $null) { return $Default }
            if ($value -is [System.Collections.IList] -and $value.Count -gt 0) {
                # For arrays, we'll handle separately
                return $value
            }
            $value = $value.$part
        }
        if ($null -eq $value) { return $Default }
        return $value
    }
    catch { return $Default }
}

function Format-Value {
    param($value)
    if ($null -eq $value) { return "N/A" }
    if ($value -is [bool]) { 
        if ($value) { return "Yes" } else { return "No" }
    }
    if ($value -is [array]) { 
        if ($value.Count -eq 0) { return "N/A" }
        return ($value -join ", ") 
    }
    if ($value -is [string] -and [string]::IsNullOrWhiteSpace($value)) { return "N/A" }
    return $value.ToString()
}

function Compare-Scalar {
    param($v1, $v2)
    if ($null -eq $v1 -and $null -eq $v2) { return $true }
    if ($null -eq $v1 -or $null -eq $v2) { return $false }
    return $v1 -eq $v2
}

function Make-Comparison {
    param([string]$Property, $PrimaryValue, $SecondaryValue)
    $pv = Format-Value $PrimaryValue
    $sv = Format-Value $SecondaryValue
    $match = Compare-Scalar $PrimaryValue $SecondaryValue
    return [pscustomobject]@{
        Property = $Property
        Primary = $pv
        Secondary = $sv
        Match = $match
    }
}

function Make-Comparison-Object {
    param([string]$Property, $PrimaryObj, $SecondaryObj, [string]$Path)
    $pv = Get-SafeProperty -obj $PrimaryObj -Path $Path -Default $null
    $sv = Get-SafeProperty -obj $SecondaryObj -Path $Path -Default $null
    return Make-Comparison -Property $Property -PrimaryValue $pv -SecondaryValue $sv
}

function Make-Comparison-Count {
    param([string]$Property, $PrimaryArray, $SecondaryArray)
    $pc = if ($PrimaryArray) { $PrimaryArray.Count } else { 0 }
    $sc = if ($SecondaryArray) { $SecondaryArray.Count } else { 0 }
    return Make-Comparison -Property $Property -PrimaryValue $pc -SecondaryValue $sc
}

#=============================================================================
# MAIN
#=============================================================================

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

try {
    $Primary = Get-Content $PrimaryReport -Raw | ConvertFrom-Json
}
catch {
    Write-Error "Failed to parse primary report as JSON: $($_.Exception.Message)"
    exit 1
}

try {
    $Secondary = Get-Content $SecondaryReport -Raw | ConvertFrom-Json
}
catch {
    Write-Error "Failed to parse secondary report as JSON: $($_.Exception.Message)"
    exit 1
}

$PrimaryLabel = if ($Primary.DeviceLabel) { $Primary.DeviceLabel } else { $PrimaryLabel }
$SecondaryLabel = if ($Secondary.DeviceLabel) { $Secondary.DeviceLabel } else { $SecondaryLabel }

Write-Host "Comparing: $PrimaryLabel vs $SecondaryLabel" -ForegroundColor Cyan

#=============================================================================
# COMPARISONS
#=============================================================================

# OS Comparison
$osComparisons = @(
    (Make-Comparison "Edition" $Primary.Os.Edition $Secondary.Os.Edition)
    (Make-Comparison "Version" $Primary.Os.Version $Secondary.Os.Version)
    (Make-Comparison "Build Number" $Primary.Os.BuildNumber $Secondary.Os.BuildNumber)
    (Make-Comparison "Architecture" $Primary.Os.Architecture $Secondary.Os.Architecture)
    (Make-Comparison "Build Lab" $Primary.Os.BuildLab $Secondary.Os.BuildLab)
    (Make-Comparison "Manufacturer" $Primary.Os.Manufacturer $Secondary.Os.Manufacturer)
    (Make-Comparison "Model" $Primary.Os.Model $Secondary.Os.Model)
    (Make-Comparison "Total Memory (GB)" $Primary.Os.TotalPhysicalMemoryGB $Secondary.Os.TotalPhysicalMemoryGB)
)

# CPU and Memory
$cpuComparisons = @(
    (Make-Comparison "CPU Name" $Primary.CpuMemory.Cpu.Name $Secondary.CpuMemory.Cpu.Name)
    (Make-Comparison "Core Count" $Primary.CpuMemory.Cpu.CoreCount $Secondary.CpuMemory.Cpu.CoreCount)
    (Make-Comparison "Logical Processors" $Primary.CpuMemory.Cpu.LogicalProcessorCount $Secondary.CpuMemory.Cpu.LogicalProcessorCount)
    (Make-Comparison "Max Clock (MHz)" $Primary.CpuMemory.Cpu.MaxClockSpeedMHz $Secondary.CpuMemory.Cpu.MaxClockSpeedMHz)
    (Make-Comparison "Total Memory (GB)" $Primary.CpuMemory.Memory.TotalPhysicalMemoryGB $Secondary.CpuMemory.Memory.TotalPhysicalMemoryGB)
    (Make-Comparison "Memory Modules" $Primary.CpuMemory.Memory.ModuleCount $Secondary.CpuMemory.Memory.ModuleCount)
)

# Displays
$displayComparisons = @(
    (Make-Comparison-Count "Display Adapter Count" $Primary.Displays $Secondary.Displays)
)

# Wi-Fi Comparison
$wifiComparisons = @(
    (Make-Comparison-Count "Wi-Fi Adapter Count" $Primary.Wifi.Adapters $Secondary.Wifi.Adapters)
    (Make-Comparison "Wi-Fi Driver Info Available" ($Primary.Wifi.DriverInfo.Count -gt 0) ($Secondary.Wifi.DriverInfo.Count -gt 0))
    (Make-Comparison "Current Connection Info Available" ($Primary.Wifi.CurrentConnection.Count -gt 0) ($Secondary.Wifi.CurrentConnection.Count -gt 0))
    (Make-Comparison "Capabilities Info Available" ($Primary.Wifi.Capabilities -ne $null) ($Secondary.Wifi.Capabilities -ne $null))
)

# Bluetooth Comparison
$btComparisons = @(
    (Make-Comparison-Count "Bluetooth Adapter Count" $Primary.Bluetooth.Adapters $Secondary.Bluetooth.Adapters)
    (Make-Comparison "Bluetooth Enabled" $Primary.Bluetooth.IsEnabled $Secondary.Bluetooth.IsEnabled)
    (Make-Comparison "Bluetooth Service Status" $Primary.Bluetooth.ServiceStatus.Status $Secondary.Bluetooth.ServiceStatus.Status)
    (Make-Comparison-Count "Bluetooth Radios Count" $Primary.Bluetooth.Radios $Secondary.Bluetooth.Radios)
)

# Network Interfaces
$netComparisons = @(
    (Make-Comparison-Count "Network Interface Count" $Primary.Network.Interfaces $Secondary.Network.Interfaces)
    (Make-Comparison-Count "Firewall Profiles Count" $Primary.Firewall.Profiles $Secondary.Firewall.Profiles)
    (Make-Comparison-Count "Network Profiles Count" $Primary.Network.ConnectionProfiles $Secondary.Network.ConnectionProfiles)
)

# Development Environment
$devComparisons = @(
    (Make-Comparison "Git Version" $Primary.DevelopmentEnvironment.Git.Version $Secondary.DevelopmentEnvironment.Git.Version)
    (Make-Comparison "Rust Version" $Primary.DevelopmentEnvironment.Rust.RustcVersion $Secondary.DevelopmentEnvironment.Rust.RustcVersion)
    (Make-Comparison "Cargo Version" $Primary.DevelopmentEnvironment.Rust.CargoVersion $Secondary.DevelopmentEnvironment.Rust.CargoVersion)
    (Make-Comparison "Node.js Version" $Primary.DevelopmentEnvironment.Node.Version $Secondary.DevelopmentEnvironment.Node.Version)
    (Make-Comparison "npm Version" $Primary.DevelopmentEnvironment.Node.NpmVersion $Secondary.DevelopmentEnvironment.Node.NpmVersion)
    (Make-Comparison "Windows SDK" $Primary.DevelopmentEnvironment.WindowsSDK.KitsRoot $Secondary.DevelopmentEnvironment.WindowsSDK.KitsRoot)
    (Make-Comparison "Visual Studio Info Available" ($Primary.DevelopmentEnvironment.VisualStudio -ne $null) ($Secondary.DevelopmentEnvironment.VisualStudio -ne $null))
    (Make-Comparison "WebView2 Version" $Primary.DevelopmentEnvironment.WebView2.Version $Secondary.DevelopmentEnvironment.WebView2.Version)
    (Make-Comparison "Tauri CLI Version" $Primary.DevelopmentEnvironment.TauriCLI.Version $Secondary.DevelopmentEnvironment.TauriCLI.Version)
)

# Preliminary Assessment
$assessmentComparisons = @(
    (Make-Comparison "Wi-Fi LAN" $Primary.PreliminaryAssessment.WifiLan.Status $Secondary.PreliminaryAssessment.WifiLan.Status)
    (Make-Comparison "Manual IP" $Primary.PreliminaryAssessment.ManualIp.Status $Secondary.PreliminaryAssessment.ManualIp.Status)
    (Make-Comparison "Bluetooth" $Primary.PreliminaryAssessment.Bluetooth.Status $Secondary.PreliminaryAssessment.Bluetooth.Status)
    (Make-Comparison "Wi-Fi Direct" $Primary.PreliminaryAssessment.WifiDirect.Status $Secondary.PreliminaryAssessment.WifiDirect.Status)
    (Make-Comparison "Mobile Hotspot" $Primary.PreliminaryAssessment.MobileHotspot.Status $Secondary.PreliminaryAssessment.MobileHotspot.Status)
    (Make-Comparison "Ethernet" $Primary.PreliminaryAssessment.Ethernet.Status $Secondary.PreliminaryAssessment.Ethernet.Status)
)

#=============================================================================
# GENERATE MARKDOWN
#=============================================================================

$markdown = "# LinkDesk Hardware Comparison Report`n"
$markdown += "`n**Primary Device:** $($Primary.DeviceLabel) ($PrimaryLabel)`n"
$markdown += "**Secondary Device:** $($Secondary.DeviceLabel) ($SecondaryLabel)`n"
$markdown += "**Comparison Time:** $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`n"
$markdown += "`n---`n`n"

$markdown += "# Executive Summary`n`n"

$total = 0
$matched = 0

function Add-Summary {
    param([string]$Category, [array]$Comparisons)
    $catTotal = $Comparisons.Count
    $catMatched = ($Comparisons | Where-Object { $_.Match }).Count
    $global:markdown += "- **$Category**: $catMatched / $catTotal match`n"
    $global:total += $catTotal
    $global:matched += $catMatched
}

Add-Summary "OS" $osComparisons
Add-Summary "CPU/Memory" $cpuComparisons
Add-Summary "Displays" $displayComparisons
Add-Summary "Wi-Fi" $wifiComparisons
Add-Summary "Bluetooth" $btComparisons
Add-Summary "Network/Firewall" $netComparisons
Add-Summary "Development Environment" $devComparisons
Add-Summary "Preliminary Assessment" $assessmentComparisons

$markdown += "`n**Overall: $matched / $total comparisons match**`n`n"

$markdown += "`n---`n`n"
$markdown += "# Detailed Comparisons`n`n"

function Add-ComparisonTable {
    param([string]$Title, [array]$Comparisons)
    $global:markdown += "## $Title`n`n"
    $global:markdown += "| Property | $global:PrimaryLabel | $global:SecondaryLabel | Match |`n"
    $global:markdown += "|---|---|---|---|`n"
    foreach ($comp in $Comparisons) {
        $matchIcon = if ($comp.Match) { "✅" } else { "❌" }
        $global:markdown += "| $($comp.Property) | $($comp.Primary) | $($comp.Secondary) | $matchIcon |`n"
    }
    $global:markdown += "`n"
}

Add-ComparisonTable "Operating System" $osComparisons
Add-ComparisonTable "CPU & Memory" $cpuComparisons
Add-ComparisonTable "Displays" $displayComparisons
Add-ComparisonTable "Wi-Fi" $wifiComparisons
Add-ComparisonTable "Bluetooth" $btComparisons
Add-ComparisonTable "Network & Firewall" $netComparisons
Add-ComparisonTable "Development Environment" $devComparisons
Add-ComparisonTable "Preliminary Assessment" $assessmentComparisons

$markdown += "`n---`n`n"
$markdown += "## Detailed Findings`n`n"

function Add-Differences {
    param([array]$Comparisons, [string]$Category)
    $diffs = $Comparisons | Where-Object { -not $_.Match }
    if ($diffs.Count -gt 0) {
        $global:markdown += "### $Category`n`n"
        $global:markdown += "| Property | $global:PrimaryLabel | $global:SecondaryLabel |`n|---|---|---|`n"
        foreach ($diff in $diffs) {
            $global:markdown += "| $($diff.Property) | $($diff.Primary) | $($diff.Secondary) |`n"
        }
        $global:markdown += "`n"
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

$markdown += "| Transport | Primary Status | Secondary Status | Validation Required |`n|---|---|---|---|`n"
$markdown += "| Wi-Fi LAN | $($Primary.PreliminaryAssessment.WifiLan.Status) | $($Secondary.PreliminaryAssessment.WifiLan.Status) | Verify ping + TCP between laptops with internet disabled |`n"
$markdown += "| Manual IP | $($Primary.PreliminaryAssessment.ManualIp.Status) | $($Secondary.PreliminaryAssessment.ManualIp.Status) | Verify manual IP connectivity with internet disabled |`n"
$markdown += "| Bluetooth RFCOMM | $($Primary.PreliminaryAssessment.Bluetooth.Status) | $($Secondary.PreliminaryAssessment.Bluetooth.Status) | Pair → RFCOMM echo → TLS session on both laptops |`n"
$markdown += "| Wi-Fi Direct | $($Primary.PreliminaryAssessment.WifiDirect.Status) | $($Secondary.PreliminaryAssessment.WifiDirect.Status) | Windows Pairing → WFD Session → TLS over session (Test A on both laptops) |`n"
$markdown += "| Mobile Hotspot | $($Primary.PreliminaryAssessment.MobileHotspot.Status) | $($Secondary.PreliminaryAssessment.MobileHotspot.Status) | Manual activation → mDNS discovery → TLS session |`n"
$markdown += "| Ethernet | $($Primary.PreliminaryAssessment.Ethernet.Status) | $($Secondary.PreliminaryAssessment.Ethernet.Status) | Static IP + mDNS + TLS works both directions |`n"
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
$markdown | Out-File -FilePath $OutputPath -Encoding UTF8 -NoNewline
Write-Host "Comparison report written to: $OutputPath" -ForegroundColor Green