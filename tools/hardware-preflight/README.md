# LinkDesk Hardware Preflight Toolkit

## Purpose

This toolkit provides a **read-only diagnostic inventory** for the LinkDesk project. It collects hardware, OS, driver, networking, Bluetooth, and development environment information from the two target laptops (HP Victus 15 and Acer Swift Go 14) to assess feasibility of offline keyboard/mouse sharing transports.

**This is a READ-ONLY diagnostic toolkit.** It does not modify system state, install software, modify network configurations, or perform any active testing. It is safe to run on college Wi-Fi and does not require internet access.

## Files Included

```
tools/hardware-preflight/
├── Collect-LinkDeskPreflight.ps1       # Main collection script
├── Compare-LinkDeskPreflight.ps1       # Report comparison script
├── schemas/
│   └── linkdesk-preflight.schema.json  # JSON schema for report structure
├── README.md                           # This file
├── HARDWARE_PREFLIGHT_GUIDE.md         # Detailed usage guide
└── HARDWARE_PREFLIGHT_RESULTS_TEMPLATE.md  # Results recording template
```

## Requirements

- **Windows PowerShell 5.1+** (built into Windows 10/11)
- **Windows 11** (target OS)
- No external PowerShell modules required
- No external dependencies, paid APIs, or internet access required
- No administrator privileges required (some commands may provide more data when run elevated)

## Files Included

| File | Purpose |
|------|---------|
| `Collect-LinkDeskPreflight.ps1` | Main collection script - run on each laptop |
| `Compare-LinkDeskPreflight.ps1` | Comparison script - compares two JSON reports |
| `schemas/linkdesk-preflight.schema.json` | JSON Schema defining report structure |
| `README.md` | This file |
| `HARDWARE_PREFLIGHT_GUIDE.md` | Detailed usage guide |
| `HARDWARE_PREFLIGHT_RESULTS_TEMPLATE.md` | Template for recording results |

## Information Collected

| Category | Details |
|--------|---------|
| **OS** | Edition, version, build, architecture, manufacturer, model, memory |
| **CPU/Memory** | Name, cores, logical processors, clock speed, memory modules |
| **Displays** | Adapter names, driver versions, resolutions, DPI scaling |
| **Wi-Fi** | Adapters, drivers, current connection (SSID only), capabilities, interfaces |
| **Bluetooth** | Adapters, radios, services, enabled state |
| **Network** | Interfaces, IP config, DNS, gateways, connection profiles |
| **Firewall** | Profile states (domain/private/public) |
| **Dev Environment** | Git, Rust, Node.js, Windows SDK, Visual Studio, WebView2, Tauri CLI |

## What Is NOT Collected (Privacy)

- ❌ Wi-Fi passwords or saved credentials
- ❌ Personal user information (emails, tokens, keys)
- ❌ Registered Windows user name
- ❌ BIOS serial number
- ❌ MAC addresses (all network adapters)
- ❌ BSSID (Wi-Fi access point MAC)
- ❌ Full PnP hardware identifiers (PNPDeviceID, HardwareID, InstanceId)
- ❌ Saved Wi-Fi profile lists (only profile names collected)
- ❌ Browser history, cookies, or application data
- ❌ File contents or directory listings
- ❌ Keystrokes or input events

IP address information is collected for network interface configuration analysis. This includes IPv4/IPv6 addresses, prefix lengths, DNS servers, and default gateways. If this is a concern, the collection script can be modified to exclude IP details.

## Files Generated

Each run produces two files in the output directory:

```
LinkDesk_Preflight_<DeviceLabel>_<timestamp>.json    # Machine-readable
LinkDesk_Preflight_<DeviceLabel>_<timestamp>.md      # Human-readable
```

## How to Run

### Prerequisites

- Windows 11 on target laptop
- PowerShell 5.1+ (built into Windows 10/11)
- No external dependencies

### Run on HP Victus (Main)

```powershell
cd D:\Projects\LinkDesk\tools\hardware-preflight
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "HP-Victus"
```

### Run on Acer Swift Go (Secondary)

```powershell
cd D:\Projects\LinkDesk\tools\hardware-preflight
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Collect-LinkDeskPreflight.ps1 -DeviceLabel "Acer-Swift-Go"
```

### Optional Parameters

| Parameter | Description |
|-----------|-------------|
| `-DeviceLabel` | **Required.** Unique label for the device (e.g., "HP-Victus", "Acer-Swift-Go") |
| `-OutputDirectory` | Optional. Custom output directory (default: `.\reports`) |
| `-JsonOnly` | Generate only JSON output |
| `-MarkdownOnly` | Generate only Markdown output |

### Comparison

After collecting reports from both laptops:

```powershell
cd D:\Projects\LinkDesk\tools\hardware-preflight
.\Compare-LinkDeskPreflight.ps1 `
  -PrimaryReport ".\reports\LinkDesk_Preflight_HP-Victus_<timestamp>.json" `
  -SecondaryReport ".\reports\LinkDesk_Preflight_Acer-Swift-Go_<timestamp>.json" `
  -PrimaryLabel "HP-Victus" `
  -SecondaryLabel "Acer-Swift-Go" `
  -OutputPath ".\LinkDesk_Hardware_Comparison.md"
```

## Output Files

| File | Description |
|------|-------------|
| `LinkDesk_Preflight_<Label>_<timestamp>.json` | Machine-readable report (matches schema structure) |
| `LinkDesk_Preflight_<Label>_<timestamp>.md` | Human-readable Markdown report |
| `LinkDesk_Hardware_Comparison.md` | Side-by-side comparison of two reports |

## Safety & Privacy

- ✅ **Read-only**: No system modifications
- ✅ **No credentials collected** (no passwords, tokens, emails)
- ✅ **No network scanning** or active probing
- ✅ **No internet required** (fully offline)
- ✅ **No admin required** (some commands may provide more data when elevated)
- ✅ **No system modifications** (read-only WMI/CIM/registry/netsh)
- ✅ **College Wi-Fi safe** (passive inventory only)
- ✅ **MAC addresses excluded** from all network adapter reporting
- ✅ **BSSID excluded** from Wi-Fi connection reporting
- ✅ **Unique hardware identifiers excluded** (PNPDeviceID, InstanceId, SerialNumber)

## What This Toolkit Does NOT Do

- ❌ Does not implement LinkDesk application
- ❌ Does not create Tauri/React projects
- ❌ Does not install dependencies or modify system
- ❌ Does not perform hardware validation tests (Test A/B)
- ❌ Does not pair Bluetooth devices
- ❌ Does not open Wi-Fi Direct or RFCOMM connections
- ❌ Does not modify firewall or network settings

## Hardware Validation Gate

**This toolkit does NOT validate transports.** It only inventories hardware.

The implementation gate requires **both Test A and Test B to pass on BOTH laptops with internet disabled**:

| Test | Description |
|------|-------------|
| **Test A** | Native Wi-Fi Direct: WFDOpenHandle → WFDStartOpenSession → TLS over data plane |
| **Test B** | Bluetooth RFCOMM: Pair → RFCOMM echo → TLS session on both laptops |

**Both Test A and Test B must pass on BOTH laptops with internet disabled** before product implementation can be considered.

## Known Limitations

1. **Privilege requirements**: Some commands (e.g., `netsh wlan show wirelesscapabilities`) may provide more data when run elevated. The script works without admin but some data may be unavailable.
2. **Wi-Fi Direct**: Native WFD APIs (`wlanapi.h`) require Windows Pairing first. WinRT APIs require MSIX packaging.
2. **Bluetooth RFCOMM**: Unpackaged desktop apps can access RFCOMM, but behavior must be validated on target hardware.
3. **Mobile Hotspot**: Programmatic control requires `wiFiControl` restricted capability (MSIX + mobile operator approval). M0 uses manual activation only.
4. **Bluetooth capability**: Unpackaged desktop apps can access Bluetooth WinRT APIs without manifest declaration (per Microsoft docs), but must be validated on hardware.
5. **Mobile Hotspot programmatic control**: Requires `wiFiControl` restricted capability + mobile operator approval + MSIX packaging. Not available for unpackaged apps.

## Next Steps After Collection

1. Run collection on **both laptops** (HP Victus and Acer Swift Go)
2. Run comparison script to generate `LinkDesk_Hardware_Comparison.md`
3. Review comparison for:
   - Capabilities present on both laptops
   - Capabilities present on only one laptop
   - Information requiring further validation
   - Potential compatibility concerns
2. **Do not declare any transport SUPPORTED based on comparison alone**
3. Schedule hardware validation tests (Test A, Test B) on both laptops
3. Only proceed to implementation after **both Test A and Test B pass on both laptops with internet disabled**

## Support

- Report issues in the LinkDesk GitHub repository
- Reference: [V3.7 Architecture Report](../LINKDESK_ARCHITECTURE_REPORT_V3_7.md)
- Architecture decisions: [D1–D7 Decision Table](../LINKDESK_ARCHITECTURE_REPORT_V3_7.md#15-d1d7-decision-table-corrected)

---

**This is a documentation-only milestone. No application implementation has been started.**