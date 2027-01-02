# LinkDesk Hardware Preflight Results Template

**Date:** ___________  
**Performed By:** ___________  
**Repository Commit:** ___________  
**V3.7 Architecture Report Commit:** ___________

---

## 1. HP Victus 15 (Main) — Results

**Device Label:** HP-Victus  
**Collection Date/Time:** ___________  
**Collection Method:** [ ] Normal  [ ] Elevated (Admin)  
**JSON Report:** `LinkDesk_Preflight_HP-Victus_<timestamp>.json`  
**Markdown Report:** `LinkDesk_Preflight_HP-Victus_<timestamp>.md`

### 1.1 Operating System

| Property | Value |
|----------|-------|
| Edition | |
| Version | |
| Build Number | |
| Architecture | |
| Manufacturer | |
| Model | |
| Total Physical Memory (GB) | |

### 1.2 CPU & Memory

| Property | Value |
|----------|-------|
| CPU Name | |
| Core Count | |
| Logical Processors | |
| Max Clock (MHz) | |
| Total Memory (GB) | |
| Module Count | |
| Modules (Cap/GB, Speed/MHz, Mfr, Part #) | |

### 1.3 Displays

| Property | Value |
|----------|-------|
| Adapter Count | |
| Adapter 1 Name | |
| Adapter 1 Driver Version | |
| Adapter 1 Resolution | |
| DPI Scaling % | |

### 1.4 Wi-Fi

| Property | Value |
|----------|-------|
| Adapter Count | |
| Adapter 1 Name | |
| Adapter 1 Driver Version | |
| Wi-Fi Direct Supported (netsh) | [ ] Yes  [ ] No  [ ] Unknown |
| Current Connection SSID | |
| Signal Strength | |

### 1.5 Bluetooth

| Property | Value |
|----------|-------|
| Adapter Count | |
| Adapter 1 Name | |
| Bluetooth Enabled | [ ] Yes  [ ] No |
| Service Status | |
| RFCOMM SDP Discovery Available | [ ] Yes  [ ] No  [ ] Unknown |

### 1.6 Network & Firewall

| Property | Value |
|----------|-------|
| Network Interfaces Count | |
| Ethernet Adapter Present | [ ] Yes  [ ] No |
| Firewall Profiles Active | [ ] Domain  [ ] Private  [ ] Public |
| IPv4 Connectivity | |

### 1.6 Development Environment

| Tool | Version |
|--------|---------|
| Git | |
| Rust (rustc) | |
| Cargo | |
| Node.js | |
| npm | |
| Windows SDK | |
| Visual Studio | |
| WebView2 Runtime | |
| Tauri CLI | |

### 1.7 Preliminary Assessment (from report)

| Transport | Status | Notes |
|-----------|--------|-------|
| Wi-Fi LAN | | |
| Manual IP | | |
| Bluetooth | | |
| Wi-Fi Direct | | |
| Mobile Hotspot | | |
| Ethernet | | |
| Missing Drivers/Info | | |

### 1.8 Hardware Validation Questions (HP Victus)

| Question | Answer |
|----------|--------|
| Does `netsh wlan show wirelesscapabilities` show "Wi-Fi Direct Supported: Yes"? | [ ] Yes  [ ] No  [ ] Unknown |
| Does `WFDOpenHandle` succeed in normal PowerShell? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `WFDOpenHandle` succeed in elevated PowerShell? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `netsh wlan show wirelesscapabilities` show "Wi-Fi Direct Supported: Yes"? | [ ] Yes  [ ] No  [ ] Unknown |
| Does Bluetooth service (bthserv) show as Running? | [ ] Yes  [ ] No |
| Does `RfcommServiceProvider::CreateAsync` work in unpackaged PowerShell? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `RfcommDeviceService::FromIdAsync` return RFCOMM services? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `Get-PnpDevice -Class Bluetooth` show Bluetooth radios? | [ ] Yes  [ ] No  [ ] Unknown |

---

## 2. Acer Swift Go 14 (Secondary) — Results

**Device Label:** Acer-Swift-Go  
**Collection Date/Time:** ___________  
**Collection Method:** [ ] Normal  [ ] Elevated (Admin)  
**JSON Report:** `LinkDesk_Preflight_Acer-Swift-Go_<timestamp>.json`  
**Markdown Report:** `LinkDesk_Preflight_Acer-Swift-Go_<timestamp>.md`

### 2.1 Operating System

| Property | Value |
|----------|-------|
| Edition | |
| Version | |
| Build Number | |
| Architecture | |
| Manufacturer | |
| Model | |
| Total Physical Memory (GB) | |

### 2.2 CPU & Memory

| Property | Value |
|----------|-------|
| CPU Name | |
| Core Count | |
| Logical Processors | |
| Max Clock (MHz) | |
| Total Memory (GB) | |
| Module Count | |
| Modules (Cap/GB, Speed/MHz, Mfr, Part #) | |

### 2.3 Displays

| Property | Value |
|----------|-------|
| Adapter Count | |
| Adapter 1 Name | |
| Adapter 1 Driver Version | |
| Adapter 1 Resolution | |
| DPI Scaling % | |

### 2.4 Wi-Fi

| Property | Value |
|----------|-------|
| Adapter Count | |
| Adapter 1 Name | |
| Adapter 1 Driver Version | |
| Wi-Fi Direct Supported (netsh) | [ ] Yes  [ ] No  [ ] Unknown |
| Current Connection SSID | |
| Signal Strength | |

### 2.5 Bluetooth

| Property | Value |
|----------|-------|
| Adapter Count | |
| Adapter 1 Name | |
| Bluetooth Enabled | [ ] Yes  [ ] No |
| Service Status | |
| RFCOMM SDP Discovery Available | [ ] Yes  [ ] No  [ ] Unknown |

### 2.6 Network & Firewall

| Property | Value |
|----------|-------|
| Network Interfaces Count | |
| Ethernet Adapter Present | [ ] Yes  [ ] No |
| Firewall Profiles Active | [ ] Domain  [ ] Private  [ ] Public |
| IPv4 Connectivity | |

### 2.6 Development Environment

| Tool | Version |
|--------|---------|
| Git | |
| Rust (rustc) | |
| Cargo | |
| Node.js | |
| npm | |
| Windows SDK | |
| Visual Studio | |
| WebView2 Runtime | |
| Tauri CLI | |

### 2.7 Preliminary Assessment (from report)

| Transport | Status | Notes |
|-----------|--------|-------|
| Wi-Fi LAN | | |
| Manual IP | | |
| Bluetooth | | |
| Wi-Fi Direct | | |
| Mobile Hotspot | | |
| Ethernet | | |
| Missing Drivers/Info | | |

### 2.8 Hardware Validation Questions (Acer Swift Go)

| Question | Answer |
|----------|--------|
| Does `netsh wlan show wirelesscapabilities` show "Wi-Fi Direct Supported: Yes"? | [ ] Yes  [ ] No  [ ] Unknown |
| Does `WFDOpenHandle` succeed in normal PowerShell? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `WFDOpenHandle` succeed in elevated PowerShell? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `netsh wlan show wirelesscapabilities` show "Wi-Fi Direct Supported: Yes"? | [ ] Yes  [ ] No  [ ] Unknown |
| Does Bluetooth service (bthserv) show as Running? | [ ] Yes  [ ] No |
| Does `RfcommServiceProvider::CreateAsync` work in unpackaged PowerShell? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `RfcommDeviceService::FromIdAsync` return RFCOMM services? | [ ] Yes  [ ] No  [ ] Not tested |
| Does `Get-PnpDevice -Class Bluetooth` show Bluetooth radios? | [ ] Yes  [ ] No  [ ] Unknown |

---

## 3. Comparison Findings (from LinkDesk_Hardware_Comparison.md)

### 3.1 Capabilities Present on BOTH Laptops

| Capability | HP Victus | Acer Swift Go | Match |
|------------|-----------|---------------|-------|
| Windows 11 | | | [ ] Yes  [ ] No |
| Wi-Fi Adapter Present | | | [ ] Yes  [ ] No |
| Bluetooth Adapter Present | | | [ ] Yes  [ ] No |
| Bluetooth Service Running | | | [ ] Yes  [ ] No |
| Ethernet Port | | | [ ] Yes  [ ] No |
| Rust Toolchain | | | [ ] Yes  [ ] No |
| Node.js / npm | | | [ ] Yes  [ ] No |
| Tauri CLI | | | [ ] Yes  [ ] No |
| Windows SDK | | | [ ] Yes  [ ] No |

### 3.2 Capabilities Present on ONLY ONE Laptop

| Capability | HP Victus | Acer Swift Go | Notes |
|------------|-----------|---------------|-------|
| | | | |
| | | | |

### 3.3 Capabilities Requiring Further Validation

| Capability | HP Victus Status | Acer Swift Go Status | Validation Needed |
|------------|------------------|----------------------|-------------------|
| Wi-Fi Direct (Native WFD) | | | [ ] Test A on both |
| Bluetooth RFCOMM (unpackaged) | | | [ ] Test B on both |
| Manual Mobile Hotspot | | | [ ] Test C on both |
| Ethernet Fallback | | | [ ] Test E on both |
| Wi-Fi LAN | | | [ ] Test D on both |

### 3.4 Capabilities Present on Only One Laptop

| Capability | Present On | Missing On | Impact |
|------------|------------|------------|--------|
| | | | |

---

## 4. Hardware Validation Questions & Decisions

### 4.1 Test A — Native Wi-Fi Direct (Native WFD)

| Question | HP Victus | Acer Swift Go | Decision |
|----------|-----------|---------------|----------|
| `netsh wlan show wirelesscapabilities` shows "Wi-Fi Direct Supported: Yes"? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| `WFDOpenHandle` succeeds (normal PowerShell)? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| `WFDOpenHandle` succeeds (elevated)? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Windows Pairing completes on both? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| `WFDStartOpenSession` establishes session? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| IP assigned on WFD interface? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Ping works over WFD interface? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| TCP + TLS handshake works? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Data transfer (1 MB each way)? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Works with internet disabled? | [ ] Yes [ ] No | [ ] Yes [ ] No | |

**Test A Result:** [ ] PASS on both  [ ] FAIL on one/both  [ ] Not tested

### 4.2 Test B — Bluetooth Classic RFCOMM

| Question | HP Victus | Acer Swift Go | Decision |
|----------|-----------|---------------|----------|
| Bluetooth paired in Windows Settings? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| RFCOMM echo test (unpackaged) works? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| SDP discovery works (`FromIdAsync`)? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| `StreamSocket` connection established? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| TLS handshake over RFCOMM works? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Disconnect/reconnect cycle (10x) works? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Works with Wi-Fi completely disabled? | [ ] Yes [ ] No | [ ] Yes [ ] No | |
| Unpackaged EXE works without MSIX? | [ ] Yes [ ] No | [ ] Yes [ ] No | |

**Test B Result:** [ ] PASS on both  [ ] FAIL on one/both  [ ] Not tested

### 4.3 Test C — Manual Mobile Hotspot

| Question | Result |
|----------|--------|
| Victus Mobile Hotspot enabled manually? | [ ] Yes [ ] No |
| Swift Go connects to hotspot? | [ ] Yes [ ] No |
| mDNS discovery works (`_linkdesk._tcp.local`)? | [ ] Yes [ ] No |
| Manual IP fallback works? | [ ] Yes [ ] No |
| TCP + TLS session establishes? | [ ] Yes [ ] No |
| Works with internet disabled on Victus? | [ ] Yes [ ] No |

**Test C Result:** [ ] PASS  [ ] FAIL  [ ] Not tested

### 4.4 Test D — Existing Wi-Fi LAN

| Question | Result |
|----------|--------|
| Both connect to same Wi-Fi? | [ ] Yes [ ] No |
| Works with internet enabled? | [ ] Yes [ ] No |
| Works with internet unavailable? | [ ] Yes [ ] No |
| mDNS/DNS-SD discovery works? | [ ] Yes [ ] No |
| Manual IP fallback works? | [ ] Yes [ ] No |
| Client isolation behavior documented? | [ ] Yes [ ] No |

**Test D Result:** [ ] PASS  [ ] FAIL  [ ] Not tested

### 4.5 Test E — Direct Ethernet

| Question | Result |
|----------|--------|
| Crossover cable / switch connects both? | [ ] Yes [ ] No |
| Static IPs configured? | [ ] Yes [ ] No |
| Bidirectional TCP works? | [ ] Yes [ ] No |
| mDNS + manual IP discovery works? | [ ] Yes [ ] No |
| TLS session establishes? | [ ] Yes [ ] No |
| Works with internet disconnected? | [ ] Yes [ ] No |

**Test E Result:** [ ] PASS  [ ] FAIL  [ ] Not tested

---

## 5. Final Architecture Gate Decision

### 5.1 Implementation Gate Status

| Gate | Criteria | Status |
|------|----------|--------|
| **Test A (Wi-Fi Direct)** | PASS on HP Victus AND Acer Swift Go with internet disabled | [ ] PASS  [ ] FAIL  [ ] Pending |
| **Test B (Bluetooth RFCOMM)** | PASS on HP Victus AND Acer Swift Go with internet disabled | [ ] PASS  [ ] FAIL  [ ] Pending |
| **At least one offline transport validated** | At least one of {Test A, Test B, Test C, Test E} passes on both laptops offline | [ ] Yes  [ ] No |

### 5.2 Architecture Gate Decision

| Decision | Criteria | Outcome |
|----------|----------|---------|
| **Proceed to Implementation** | Both Test A AND Test B PASS on both laptops with internet disabled | [ ] PROCEED  [ ] WAIT  [ ] ABORT |
| **Defer Implementation** | Any required test FAILS or PENDING | [ ] DEFER |

**Final Decision:** ________________________________________

**Authorized By:** ________________________  **Date:** ___________

---

## 5. Summary & Next Steps

### Summary of Findings

| Category | Finding |
|----------|---------|
| Wi-Fi LAN Capability | |
| Wi-Fi Direct Capability | |
| Bluetooth RFCOMM Capability | |
| Mobile Hotspot Capability | |
| Ethernet Capability | |
| Development Environment Readiness | |

### Unresolved Items Requiring Hardware Validation

| Item | Priority | Assigned To | Target Date |
|------|----------|-------------|-------------|
| | | | |
| | | | |

### Next Steps

- [ ] Schedule Test A (Wi-Fi Direct) on both laptops
- [ ] Schedule Test B (Bluetooth RFCOMM) on both laptops
- [ ] Schedule Test C (Manual Hotspot) if needed
- [ ] Schedule Test E (Ethernet) if needed
- [ ] Review comparison report for capability gaps
- [ ] Decision: Proceed / Defer / Abort implementation

---

**Prepared By:** ________________________  
**Date:** ___________  
**Reviewed By:** ________________________  
**Approved By:** ________________________  

---

*This template is part of the LinkDesk Hardware Validation Preparation Kit (P0).  
All hardware tests remain ⏳ Pending until physically performed.  
No production implementation authorized until validation gate passes.*