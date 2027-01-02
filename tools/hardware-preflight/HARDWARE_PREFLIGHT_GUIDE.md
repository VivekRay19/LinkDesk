# LinkDesk Hardware Preflight Guide

## Overview

This guide provides step-by-step instructions for running the LinkDesk Hardware Preflight Toolkit on both target laptops (HP Victus 15 and Acer Swift Go 14) and comparing the results.

**This is a READ-ONLY diagnostic toolkit.** It collects hardware and software inventory for validation planning. It does not modify system state, install software, or require internet access.

---

## Prerequisites

- **Windows 11** on both laptops
- **PowerShell 5.1+** (built into Windows 10/11)
- **No external dependencies** or internet access required
- **No administrator required** for basic collection (some commands may prompt for elevation)

---

## Step-by-Step Instructions

### 1. Prepare the Repository

```powershell
# Clone the repository (if not already done)
git clone https://github.com/VivekRay19/LinkDesk.git
cd D:\Projects\LinkDesk

# Verify you're on the correct commit
git log --oneline -1
# Should show: 8701608 docs(linkdesk): finalize V3.7 validation readiness audit
```

### 2. Prepare Both Laptops

#### HP Victus 15 (Main - Keyboard/Mouse Source)
- Ensure Windows 11 is up to date
- Connect to Wi-Fi (college or home network)
- Disable Ethernet if using Wi-Fi for testing
- Note: Keep Wi-Fi enabled for Wi-Fi Direct testing

#### Acer Swift Go 14 (Secondary - Input Receiver)
- Ensure Windows 11 is up to date
- Connect to same Wi-Fi network as HP Victus
- Enable Bluetooth
- Disable Ethernet if using Wi-Fi for testing

---

## Step-by-Step Execution

### On HP Victus 15 (Main / Keyboard & Mouse Source)

1. **Open PowerShell as Administrator (Recommended)**
   - Right-click Start → "Windows Terminal (Admin)" or "PowerShell (Admin)"
   - Accept UAC prompt if prompted

2. **Navigate to Toolkit Directory**
   ```powershell
   cd D:\Projects\LinkDesk\tools\hardware-preflight
   ```

3. **Run Collection Script**
   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "HP-Victus"
   ```

   **Expected Output:**
   ```
   [HH:MM:SS] Starting LinkDesk Hardware Preflight Collection v1.0.0
   [HH:MM:SS] Device Label: HP-Victus
   [HH:MM:SS] Collecting Operating System Information...
   [HH:MM:SS] Collecting CPU and Memory Information...
   [HH:MM:SS] Collecting Display Information...
   [HH:MM:SS] Collecting Wi-Fi Information...
   [HH:MM:SS] Collecting Bluetooth Information...
   [HH:MM:SS] Collecting Network and Firewall Information...
   [HH:MM:SS] Collecting Development Environment Information...
   [HH:MM:SS] Generating Preliminary Compatibility Assessment...
   [HH:MM:SS] Finalizing reports...
   JSON Report: .\reports\LinkDesk_Preflight_HP-Victus_20270102_143022.json
   Markdown Report: .\reports\LinkDesk_Preflight_HP-Victus_20270102_143022.md
   ```

3. **Verify Output**
   - Check `.\reports\` folder for two files:
     - `LinkDesk_Preflight_HP-Victus_<timestamp>.json`
     - `LinkDesk_Preflight_HP-Victus_<timestamp>.md`
   - Open the `.md` file to verify content looks complete

---

### On Acer Swift Go 14 (Secondary)

1. **Open PowerShell as Administrator**
   - Right-click Start → "Windows Terminal (Admin)" or "PowerShell (Admin)"

2. **Navigate to Toolkit Directory**
   ```powershell
   cd D:\Projects\LinkDesk\tools\hardware-preflight
   ```

3. **Run Collection Script**
   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "Acer-Swift-Go"
   ```

3. **Verify Output**
   - Check `.\reports\` for:
     - `LinkDesk_Preflight_Acer-Swift-Go_<timestamp>.json`
     - `LinkDesk_Preflight_Acer-Swift-Go_<timestamp>.md`

---

## Troubleshooting Collection

### Common Issues

| Issue | Solution |
|-------|----------|
| "Script execution disabled" | Run `Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process -Force` first |
| "Access denied" on WMI/CIM | Run PowerShell as Administrator |
| `netsh` commands fail | Ensure Wi-Fi adapter supports hosted networks; run as Admin |
| `WFDOpenHandle` fails | Requires elevation; run PowerShell as Admin |
| `Get-PnpDevice` fails | Run as Admin; ensure Bluetooth service is running |
| Bluetooth adapter not found | Check Device Manager → Bluetooth; enable if disabled |

### Expected Warnings (Safe to Ignore)

- "Could not retrieve Bluetooth radio information via Get-PnpDevice" - if Bluetooth service not running
- "Could not retrieve Bluetooth radio information via Get-PnpDevice" - normal if no Bluetooth hardware
- "Could not retrieve advanced Wi-Fi properties" - if adapter doesn't support advanced properties
- "Could not retrieve Wi-Fi Direct information" - if adapter doesn't support Wi-Fi Direct

### When to Run as Administrator

Run as Administrator if you want complete data for:
- `WFDOpenHandle` (Wi-Fi Direct)
- `Get-PnpDevice` (Bluetooth radios)
- `netsh wlan show wirelesscapabilities`
- `netsh wlan show interfaces`

---

## Comparing Reports

After collecting from both laptops:

```powershell
cd D:\Projects\LinkDesk\tools\hardware-preflight

.\Compare-LinkDeskPreflight.ps1 `
  -PrimaryReport ".\reports\LinkDesk_Preflight_HP-Victus_<timestamp>.json" `
  -SecondaryReport ".\reports\LinkDesk_Preflight_Acer-Swift-Go_<timestamp>.json" `
  -PrimaryLabel "HP-Victus" `
  -SecondaryLabel "Acer-Swift-Go" `
  -OutputPath ".\LinkDesk_Hardware_Comparison.md"
```

### Expected Output

```
Loading reports...
Comparing: HP-Victus vs Acer-Swift-Go
Comparison report written to: .\LinkDesk_Hardware_Comparison.md
```

Open `LinkDesk_Hardware_Comparison.md` to review the comparison.

---

## Interpreting Results

### Status Definitions

| Status | Meaning |
|--------|---------|
| **DETECTED** | Hardware/feature detected and accessible |
| **NOT_DETECTED** | Hardware/feature not found or inaccessible |
| **UNKNOWN** | Could not determine (command failed, permission denied) |
| **REQUIRES_HARDWARE_VALIDATION** | Detected in software but requires physical validation |

### Key Comparison Points

| Category | What to Look For |
|----------|------------------|
| **Wi-Fi Adapters** | Same vendor/driver? Both support Wi-Fi Direct? |
| **Bluetooth** | Both have adapters? Same SSP support? |
| **Bluetooth RFCOMM** | Both report adapters? Services running? |
| **Wi-Fi Direct** | Both report "Supported: Yes" in `netsh wlan show wirelesscapabilities`? |
| **Mobile Hotspot** | Both can manually enable? |
| **Ethernet** | Both have Ethernet ports? |
| **Bluetooth RFCOMM** | Both report SSP pairing? RFCOMM service available? |
| **Development Env** | Both have Rust, Node, Tauri CLI, Windows SDK? |

### Red Flags (⚠️ Blocking Issues)

| Issue | Impact |
|-------|--------|
| No Wi-Fi adapter detected | Blocks Wi-Fi LAN and Wi-Fi Direct |
| No Bluetooth adapter | Blocks RFCOMM transport |
| Wi-Fi Direct "Not Supported" | Native WFD not available |
| No Bluetooth adapter | Blocks RFCOMM transport |
| No Ethernet port | Limits fallback options |
| Missing Rust/Node/Tauri | Blocks development environment |

---

## Recording Results

Use `HARDWARE_PREFLIGHT_RESULTS_TEMPLATE.md` to record:

1. **HP Victus Results** - Paste key findings from Markdown report
2. **Acer Swift Go Results** - Paste key findings
3. **Comparison Findings** - From `LinkDesk_Hardware_Comparison.md`
4. **Unknown Capabilities** - List items marked UNKNOWN or REQUIRES_HARDWARE_VALIDATION
3. **Hardware Validation Questions** - Questions for Test A/B execution

---

## Next Steps After Collection

1. **Review Comparison Report** - Identify capability gaps
2. **Document Unknowns** - List items requiring hardware validation
2. **Schedule Hardware Tests** - Schedule Test A (Wi-Fi Direct) and Test B (Bluetooth RFCOMM)
2. **Do NOT proceed to implementation** until both Test A and Test B pass on both laptops with internet disabled

---

## Important Reminders

- ❌ **Do not** start Test A or Test B yet
- ❌ **Do not** implement LinkDesk application
- ❌ **Do not** pair Bluetooth devices yet
- ❌ **Do not** enable Mobile Hotspot programmatically
- ❌ **Do not** attempt Wi-Fi Direct connection yet
- ✅ Only run collection and comparison scripts
- ✅ Document all findings in results template
- ✅ Wait for explicit approval before hardware validation tests

---

## Support

- **Repository**: https://github.com/VivekRay19/LinkDesk.git
- **Architecture Reference**: `../LINKDESK_ARCHITECTURE_REPORT_V3_7.md`
- **Decision Gates**: D1–D7 in architecture report
- **Hardware Tests**: Test A (Wi-Fi Direct), Test B (Bluetooth RFCOMM)

**Remember:** No application implementation has been authorized. This is documentation-only phase. Wait for explicit approval after hardware validation.