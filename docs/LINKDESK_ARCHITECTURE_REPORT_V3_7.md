# LinkDesk — Architecture Research & M0 Planning Report (V3.7)

**Status:** Planning Phase — Do Not Implement Yet  
**Prepared by:** Lead Systems Architect  
**Date:** 2027-01-02  
**Version:** 3.7  
**Based on:** V3.6 with final documentation audit and validation-readiness corrections

---

## Table of Contents

1. [Product Understanding](#1-product-understanding)
2. [Final Recommended Architecture](#2-final-recommended-architecture)
3. [Transport Comparison Table](#3-transport-comparison-table)
4. [Wi-Fi Direct Feasibility Analysis (Native WFD APIs — Corrected)](#4-wi-fi-direct-feasibility-analysis-native-wfd-apis--corrected)
5. [Windows Mobile Hotspot Feasibility Analysis (API Distinctions — Corrected)](#5-windows-mobile-hotspot-feasibility-analysis-api-distinctions--corrected)
6. [Bluetooth Classic RFCOMM Feasibility Analysis (Capability Clarified — Security Terminology Corrected)](#6-bluetooth-classic-rfcomm-feasibility-analysis-capability-clarified--security-terminology-corrected)
7. [Offline Pairing and Security Protocol Specification (Full Mutual TLS for M0)](#7-offline-pairing-and-security-protocol-specification-full-mutual-tls-for-m0)
8. [Device Discovery Design (Repaired)](#8-device-discovery-design-repaired)
9. [Main/Secondary Role Design](#9-mainsecondary-role-design)
10. [Input Engine Architecture](#10-input-engine-architecture)
11. [Proposed Rust Module Structure](#11-proposed-rust-module-structure)
12. [Dependency Recommendations (Verified)](#12-dependency-recommendations-verified)
13. [Revised M0 Milestones (Dependencies Resolved)](#12-revised-m0-milestones-dependencies-resolved)
13. [M0 Acceptance Criteria](#12-m0-acceptance-criteria)
13. [Multi-Device Testing Matrix](#13-multi-device-testing-matrix)
14. [Threat Model](#14-threat-model)
15. [Technical Risks and Unresolved Questions](#14-technical-risks-and-unresolved-questions)
14. [Realistic Milestone Roadmap](#14-realistic-milestone-roadmap)
15. [Recommended Implementation Order](#15-recommended-implementation-order)
15. [D1–D7 Decision Table (Corrected)](#15-d1d7-decision-table-corrected)
16. [Key Documentation References](#16-key-documentation-references)
16. [Physical Hardware Validation Plan](#16-physical-hardware-validation-plan)
16. [Implementation Status Audit](#17-implementation-status-audit)
17. [Appendix: Verification Checklist](#17-appendix-verification-checklist)
17. [Appendix: Legend](#17-appendix-legend)

---

## 1. Product Understanding

### 1.1 Core Vision
LinkDesk is an **offline-first, encrypted software KVM** for Windows 11 that enables seamless keyboard/mouse sharing between two or more physical computers over local networking only. No internet, no cloud, no external dependencies.

### 1.2 Target Hardware
| Device | Role | Specs |
|--------|------|-------|
| HP Victus 15 | Main (Keyboard/Mouse source) | Intel i5, RTX 4050, Windows 11 |
| Acer Swift Go 14 | Secondary (Input receiver) | Intel i5-13500H, Iris Xe, Windows 11 |

### 1.3 User Flow
1. User works on HP Victus (main)
2. Mouse reaches right screen edge
3. Cursor transitions to Acer Swift Go (secondary)
4. All input (mouse, keyboard, scroll) now directs to Acer
5. Moving mouse back across boundary returns control to Victus
6. **Experience = Single extended multi-monitor workspace across physical machines**

### 1.4 Non-Negotiable Constraints
- **Zero internet dependency** — Works in all scenarios A–G from requirements
- **No cloud auth, no accounts, no activation, no relay, no paid APIs**
- **Previously paired devices reconnect entirely offline**
- **React/Tauri UI is NOT in the high-frequency input path**
- **Windows 11 initial target**

---

## 2. Final Recommended Architecture

### 2.1 High-Level Layered Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    TAURI 2 + REACT UI LAYER                     │
│  Dashboard │ Device Management │ Pairing UI │ Settings │ Diag   │
└─────────────────────────────────────────────────────────────────┘
                              │ IPC (Tauri Commands/Events)
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    RUST CORE (TOKIO RUNTIME)                    │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐             │
│  │ Device       │ │ Identity &   │ │ Session &    │             │
│  │ Manager      │ │ Pairing      │ │ Security Mgr │             │
│  └──────────────┘ └──────────────┘ └──────────────┘             │
│         │                │                │                      │
│         ▼                ▼                ▼                      │
│  ┌──────────────────────────────────────────────────┐           │
│  │         TRANSPORT ABSTRACTION LAYER              │           │
│  │  ┌─────────┐ ┌──────────┐ ┌────────┐ ┌────────┐ │           │
│  │  │WiFi LAN │ │WiFi Direct│ │Hotspot │ │Bluetooth│Ethernet│ │
│  │  └─────────┘ └──────────┘ └────────┘ └────────┘ └────────┘ │
│  └──────────────────────────────────────────────────┘           │
│                              │                                  │
│                              ▼                                  │
│  ┌──────────────────────────────────────────────────┐           │
│  │         LINKDESK SECURE LOCAL NETWORK (LSN)      │           │
│  │  TLS 1.3 │ Framing │ Sequence Numbers │ Heartbeats│           │
│  └──────────────────────────────────────────────────┘           │
│                              │                                  │
│                              ▼                                  │
│  ┌──────────────────────────────────────────────────┐           │
│  │            INPUT ENGINE (NATIVE RUST)            │           │
│  │  WH_MOUSE_LL │ WH_KEYBOARD_LL │ SendInput        │           │
│  │  Coordinate Transform │ Boundary Detection       │           │
│  └──────────────────────────────────────────────────┘           │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2 Key Architectural Decisions

| Decision | Rationale |
|----------|-----------|
| **Rust for all networking/input** | Zero-copy, deterministic latency, memory safety, no GC pauses |
| **Tauri 2 for UI only** | React handles dashboards/pairing; not in input hot path |
| **Transport abstraction** | Single input protocol over any transport; swap without session break |
| **TLS 1.3 (rustls) for LSN** | Industry-standard, no custom crypto, mutual auth with device certificates |
| **Ed25519 device identities** | Small keys, fast verify, no CA needed, persistent offline identity |
| **Tokio runtime** | Mature async I/O, IOCP on Windows, unified TCP/UDP/Unix |
| **SQLite for persistence** | Local device DB, pairing records, config — no external DB |

### 2.3 LinkDesk Secure Local Network (LSN) Design

The LSN is a **logical encrypted overlay** independent of physical transport.

```
Physical Transport (any) → TLS 1.3 Session → Application Protocol Frames
```

**LSN Properties:**
- Mutual authentication via Ed25519 device certificates (not symmetric PSK)
- Forward secrecy via ephemeral X25519 per session
- Replay protection via sequence numbers (u64 per direction)
- **Full mutual TLS for M0** — PSK resumption deferred entirely
- Transport-agnostic: same application session can migrate transports (with safe handoff)

---

## 2. Transport Comparison Table

| Category | Wi-Fi LAN (Existing) | Wi-Fi Direct (Native WFD) | Windows Mobile Hotspot | Bluetooth Classic (RFCOMM) | BLE GATT | Direct Ethernet |
|----------|---------------------|---------------------------|------------------------|---------------------------|----------|-----------------|
| **Windows 11 Support** | Yes (standard sockets) | Yes (Native `wlanapi.h` WFD APIs) | Yes (OS feature) | Yes (WinRT `Windows.Devices.Bluetooth.Rfcomm`) | Yes (WinRT `Windows.Devices.Bluetooth.Gatt`) | Yes (standard sockets) |
| **Rust Implementation** | `tokio::net` + `windows-rs` WinRT | `windows-rs` Win32 `wlanapi.h` (WFD*) | Manual activation (M0); `windows-rs` tethering (later) | `windows-rs` WinRT RFCOMM | `windows-rs` WinRT GATT | `tokio::net` |
| **Requires Internet** | No | No | No | No | No | No |
| **Requires Router** | Yes (existing AP) | **No** | No (host creates AP) | No | No | No (crossover or switch) |
| **Hardware Dependency** | Standard Wi-Fi NIC | **Both NICs must support Wi-Fi Direct** (WFD API check) | Host NIC must support hosted network | Both BT radios (Classic) | Both BT radios (LE) | Both Ethernet ports |
| **Discovery Method** | mDNS / DNS-SD + custom UDP beacon + manual IP | Windows Pairing experience + WFD APIs | mDNS on hotspot subnet, manual IP | SDP via `RfcommDeviceService` | BLE advertising (`BluetoothLEAdvertisementWatcher`) | mDNS, manual IP, link-local |
| **Data Transport** | TCP (TLS) over UDP/IP | TCP (TLS) over WFD session | TCP (TLS) over hotspot IP | RFCOMM stream (TLS over RFCOMM) | GATT notifications/indications | TCP (TLS) |
| **Security** | TLS 1.3 mutual auth | TLS 1.3 mutual auth (WPA2 on WFD link) | TLS 1.3 mutual auth (WPA2 on hotspot) | AES-CCM (BT link) + TLS 1.3 app-layer | AES-CCM (BLE link) + TLS 1.3 app-layer | TLS 1.3 mutual auth |
| **Reliability** | High (mature stack) | **Medium** (driver-dependent, Windows Pairing required) | Medium (ICS quirks, firewall) | Medium (RFCOMM ~1–3 Mbps, legacy stack) | **Medium** (LE throughput ~1 Mbps, reconnection flaky) | High (wired, no interference) |
| **Complexity** | Low | **High** (WFD APIs, Windows Pairing, privilege testing) | **High** (programmatic control restricted) | Medium (RFCOMM, SDP, pairing) | **High** (GATT design, MTU, pairing UI) | Low |
| **Testing Method** | Both on same Wi-Fi, verify ping + TCP | **Must test on actual Victus + Swift Go** — verify WFD APIs, Windows Pairing, TLS over session | Enable hotspot manually, join from Swift, verify TCP | Pair via Windows Settings, test RFCOMM throughput | Pair via Windows Settings, test GATT throughput | Connect Ethernet, static IPs, verify TCP |
| **M0 Status** | Proposed | Prototype required | Manual activation | Prototype required | Deferred | Proposed |
| **Validated on Both Laptops** | Pending | **Pending** | Pending | Pending | N/A | Pending |

> **Critical Rule:** A transport is **only** "Supported" after: compiles → runs on one laptop → passes two-laptop validation (discovery → pair → TLS session → heartbeat → reconnect) **with internet disabled**. API availability or successful compilation alone does not constitute support.

---

## 3. Transport Comparison Table

(See Section 2 above)

---

## 3. Wi-Fi Direct Feasibility Analysis (Native WFD APIs — Corrected)

### 3.1 WinRT vs Native Wi-Fi Direct APIs — Critical Distinction

| API Family | Namespace / Header | Target | Packaging Requirement |
|------------|-------------------|--------|----------------------|
| **WinRT Wi-Fi Direct** | `Windows.Devices.WiFiDirect` | UWP / Packaged apps | **Requires MSIX/AppX packaging** for `Proximity` capability |
| **Native Wi-Fi Direct** | `wlanapi.h` (WFD* functions) | Desktop / Console apps | Works from unpackaged EXE; **privilege requirements to be verified** |

**Verified Finding:** The `Windows.Devices.WiFiDirect` WinRT APIs are designed for **UWP/packaged applications**. Microsoft Learn explicitly states: "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices" and capabilities are declared in `Package.appxmanifest`. Unpackaged desktop apps **do not have a package identity**, so capability declarations are ignored. Result: `WiFiDirectAdvertisementPublisher`, `WiFiDirectConnectionListener`, `WiFiDirectDevice.FromIdAsync()` **will fail or return access denied** when called from an unpackaged Tauri EXE.

**Reference:** [WiFiDirectDevice Class - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) — "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices."

### 3.2 Native Wi-Fi Direct APIs (wlanapi.h) — Verified Function Signatures

The **actual Native Wi-Fi Direct APIs** are in `wlanapi.h`. Verified from [wlanapi.h header - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/):

| Function | Signature (C) | Purpose |
|----------|---------------|---------|
| `WFDOpenHandle` | `DWORD WFDOpenHandle(DWORD dwClientVersion, PDWORD pdwNegotiatedVersion, PHANDLE phClientHandle)` | Opens a handle to the Wi-Fi Direct service and negotiates API version |
| `WFDStartOpenSession` | `DWORD WFDStartOpenSession(HANDLE hClientHandle, const WFD_SESSION_INFO *pSessionInfo, WFD_START_OPEN_SESSION_CALLBACK pfnCallback, PVOID pvCallbackContext)` | Starts an on-demand connection to a specific Wi-Fi Direct device, **which has been previously paired through the Windows Pairing experience** |
| `WFDCloseSession` | `DWORD WFDCloseSession(HANDLE hClientHandle, const WFD_DEVICE_ADDRESS *pDeviceAddress)` | Closes a session after a successful `WFDStartOpenSession` |
| `WFDCloseHandle` | `VOID WFDCloseHandle(HANDLE hClientHandle)` | Closes a handle to the Wi-Fi Direct service |
| `WFDCancelOpenSession` | `DWORD WFDCancelOpenSession(HANDLE hClientHandle, const WFD_DEVICE_ADDRESS *pDeviceAddress)` | Cancels a pending `WFDStartOpenSession` |
| `WFDOpenLegacySession` | `DWORD WFDOpenLegacySession(HANDLE hClientHandle, const WFD_DEVICE_ADDRESS *pDeviceAddress, const WFD_SESSION_INFO *pSessionInfo)` | Retrieves and applies a stored profile for a Wi-Fi Direct legacy device |
| `WFDUpdateDeviceVisibility` | `DWORD WFDUpdateDeviceVisibility(HANDLE hClientHandle, BOOL bVisible)` | Updates device visibility for a given Wi-Fi Direct device node |
| `WFD_OPEN_SESSION_COMPLETE_CALLBACK` | Callback signature: `VOID CALLBACK(WFD_START_OPEN_SESSION_CALLBACK_PARAMETERS*)` | Callback for when session open completes |

**Reference:** [wlanapi.h header - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) — Functions section lists all WFD* functions.

**Critical:** The documented native function `WFDOpenHandle` has **three parameters**:
1. `dwClientVersion` — Client API version (input)
2. `pdwNegotiatedVersion` — Negotiated version output (output)
3. `phClientHandle` — Client handle output (output)

The `windows-rs` bindings **must be verified** against the exact crate version. Do not assume the C API signature maps identically to Rust syntax. **Do not include a compilable Rust example unless the exact binding signature has been verified.** Provide pseudocode clearly labelled as such.

**Windows Pairing Requirements (Mandatory):**
- Wi-Fi Direct connections **require Windows-level pairing** via the Windows Pairing experience (similar to Bluetooth).
- `WFDStartOpenSession` explicitly states: "Starts an on-demand connection to a specific Wi-Fi Direct device, **which has been previously paired through the Windows Pairing experience**."
- The OS shows a system pairing dialog (PIN/confirmation) on **both devices**.
- This pairing is **separate from LinkDesk application-level pairing**.
- An unpackaged app cannot suppress or automate this system pairing dialog.

### 4.3 Two-Layer Pairing Model

| Layer | Mechanism | Purpose |
|-------|-----------|---------|
| **OS Layer (Wi-Fi Direct)** | Windows Pairing dialog (PIN/confirmation) | Authorizes WFD session establishment via `WFDStartOpenSession` |
| **App Layer (LinkDesk)** | TLS 1.3 mutual auth + SAS verification | Establishes cryptographic trust for input forwarding |

**Both layers are required.** Windows Pairing authorizes the radio link; LinkDesk pairing authorizes input forwarding.

### 4.3 Native Wi-Fi Direct vs WinRT Wi-Fi Direct — Clear Separation

| Aspect | Native WFD (`wlanapi.h`) | WinRT Wi-Fi Direct (`Windows.Devices.WiFiDirect`) |
|--------|-------------------------|--------------------------------------------------|
| **API Surface** | `wlanapi.h` (WFD* functions) | `Windows.Devices.WiFiDirect` namespace |
| **Target Application** | Desktop / Console apps (unpackaged) | UWP / Packaged apps (MSIX) |
| **Packaging Requirement** | Works from unpackaged EXE | **Requires MSIX/AppX packaging** for `Proximity` capability |
| **Key Capability** | Works from unpackaged EXE | Requires `Proximity` capability in `Package.appxmanifest` |
| **Key API** | `WFDOpenHandle`, `WFDStartOpenSession` | `WiFiDirectDevice.FromIdAsync()`, `WiFiDirectAdvertisementPublisher` |
| **Packaging Status** | **Unverified** — privilege requirements to be verified | **Requires MSIX/AppX** with `Proximity` capability |

**Key Distinction:** Native WFD (`wlanapi.h` WFD* functions) works from **unpackaged desktop applications** (no MSIX required). WinRT Wi-Fi Direct (`Windows.Devices.WiFiDirect`) is designed for **UWP/packaged applications** and requires MSIX packaging with the `Proximity` capability. **Do not claim that all Wi-Fi Direct implementations universally require MSIX** — Native WFD works from unpackaged EXE (privilege requirements to be verified). **Do not claim that unpackaged applications universally work with WinRT Wi-Fi Direct APIs** — they require package identity for capability declarations.

**Verified Finding:** The `Windows.Devices.WiFiDirect` WinRT APIs are designed for **UWP/packaged applications**. Microsoft Learn explicitly states: "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices" and capabilities are declared in `Package.appxmanifest`. Unpackaged desktop apps **do not have a package identity**, so capability declarations are ignored. Result: `WiFiDirectAdvertisementPublisher`, `WiFiDirectConnectionListener`, `WiFiDirectDevice.FromIdAsync()` **will fail or return access denied** when called from an unpackaged Tauri EXE.

**Reference:** [WiFiDirectDevice Class - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) — "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices."

### 4.2 Native Wi-Fi Direct APIs (wlanapi.h) — Verified Function Signatures

The **actual Native Wi-Fi Direct APIs** are in `wlanapi.h`. Verified from [wlanapi.h header - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/):

| Function | Signature (C) | Purpose |
|----------|---------------|---------|
| `WFDOpenHandle` | `DWORD WFDOpenHandle(DWORD dwClientVersion, PDWORD pdwNegotiatedVersion, PHANDLE phClientHandle)` | Opens a handle to the Wi-Fi Direct service and negotiates API version |
| `WFDStartOpenSession` | `DWORD WFDStartOpenSession(HANDLE hClientHandle, const WFD_SESSION_INFO *pSessionInfo, WFD_START_OPEN_SESSION_CALLBACK pfnCallback, PVOID pvCallbackContext)` | Starts an on-demand connection to a specific Wi-Fi Direct device, **which has been previously paired through the Windows Pairing experience** |
| `WFDCloseSession` | `DWORD WFDCloseSession(HANDLE hClientHandle, const WFD_DEVICE_ADDRESS *pDeviceAddress)` | Closes a session after a successful `WFDStartOpenSession` |
| `WFDCloseHandle` | `VOID WFDCloseHandle(HANDLE hClientHandle)` | Closes a handle to the Wi-Fi Direct service |
| `WFDCancelOpenSession` | `DWORD WFDCancelOpenSession(HANDLE hClientHandle, const WFD_DEVICE_ADDRESS *pDeviceAddress)` | Cancels a pending `WFDStartOpenSession` |
| `WFDOpenLegacySession` | `DWORD WFDOpenLegacySession(HANDLE hClientHandle, const WFD_DEVICE_ADDRESS *pDeviceAddress, const WFD_SESSION_INFO *pSessionInfo)` | Retrieves and applies a stored profile for a Wi-Fi Direct legacy device |
| `WFDUpdateDeviceVisibility` | `DWORD WFDUpdateDeviceVisibility(HANDLE hClientHandle, BOOL bVisible)` | Updates device visibility for a given Wi-Fi Direct device node |
| `WFD_OPEN_SESSION_COMPLETE_CALLBACK` | Callback signature: `VOID CALLBACK(WFD_START_OPEN_SESSION_CALLBACK_PARAMETERS*)` | Callback for when session open completes |

**Reference:** [wlanapi.h header - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) — Functions section lists all WFD* functions.

**Critical:** The documented native function `WFDOpenHandle` has **three parameters**:
1. `dwClientVersion` — Client API version (input)
2. `pdwNegotiatedVersion` — Negotiated version output (output)
3. `phClientHandle` — Client handle output (output)

The `windows-rs` bindings **must be verified** against the exact crate version. Do not assume the C API signature maps identically to Rust syntax. **Do not include a compilable Rust example unless the exact binding signature has been verified.** Provide pseudocode clearly labelled as such.

**Windows Pairing Requirements (Mandatory):**
- Wi-Fi Direct connections **require Windows-level pairing** via the Windows Pairing experience (similar to Bluetooth).
- `WFDStartOpenSession` explicitly states: "Starts an on-demand connection to a specific Wi-Fi Direct device, **which has been previously paired through the Windows Pairing experience**."
- The OS shows a system pairing dialog (PIN/confirmation) on **both devices**.
- This pairing is **separate from LinkDesk application-level pairing**.
- An unpackaged app cannot suppress or automate this system pairing dialog.

### 4.3 Two-Layer Pairing Model

| Layer | Mechanism | Purpose |
|-------|-----------|---------|
| **OS Layer (Wi-Fi Direct)** | Windows Pairing dialog (PIN/confirmation) | Authorizes WFD session establishment via `WFDStartOpenSession` |
| **App Layer (LinkDesk)** | TLS 1.3 mutual auth + SAS verification | Establishes cryptographic trust for input forwarding |

**Both layers are required.** Windows Pairing authorizes the radio link; LinkDesk pairing authorizes input forwarding.

### 4.4 Rust Integration via `windows-rs`

```toml
# Win32 Wi-Fi Direct bindings (require "Win32_NetworkManagement_WiFi" feature)
windows = { version = "0.62", features = [
    "Win32_NetworkManagement_WiFi",  # WFD* functions
    "Win32_Foundation",
    "Win32_System_IO",               # For OVERLAPPED async
] }
```

- `windows-rs` provides `WFDOpenHandle`, `WFDStartOpenSession`, etc. in `windows::Win32::NetworkManagement::WiFi`
- **Privilege requirements must be verified on hardware** — do not assume Administrator is mandatory without testing
- These work from **unpackaged EXE** (no MSIX required)
- WinRT `StreamSocket` can be used for data plane after WFD session established

### 4.4 Native WFD API Example (Pseudocode)

```rust
// Pseudocode — exact windows-rs binding signature must be verified against the selected crate version
// use windows::Win32::NetworkManagement::WiFi::*;

// fn test_wfd_open_handle() -> windows::core::Result<()> {
//     let mut handle: HANDLE = 0;
//     let mut negotiated_version: u32 = 0;
//     unsafe {
//         // WFDOpenHandle signature: (dwClientVersion, pdwNegotiatedVersion, phClientHandle)
//         // Client version constant should be obtained from Windows SDK headers, not hardcoded
//         WFDOpenHandle(WFD_API_VERSION_1_0, &mut negotiated_version, &mut handle)?;
//     }
//     println!("WFD Handle: {:?}, Version: {}", handle, negotiated_version);
//     Ok(())
// }
```

**Notes:**
- The `windows-rs` bindings **must be verified** against the exact crate version before showing compilable code
- The client version constant (`WFD_API_VERSION_1_0` or similar) should be obtained from Windows SDK headers, not hardcoded as a literal
- The native function returns a `DWORD` Win32 status code; do not incorrectly treat every nonzero return code as a Rust `Result`
- Distinguish native API return values (`DWORD`) from Rust error handling (`Result`)

### 4.5 Windows Pairing Requirements (Mandatory)

- Wi-Fi Direct connections **require Windows-level pairing** via the Windows Pairing experience (similar to Bluetooth).
- `WFDStartOpenSession` explicitly states: "Starts an on-demand connection to a specific Wi-Fi Direct device, **which has been previously paired through the Windows Pairing experience**."
- The OS shows a system pairing dialog (PIN/confirmation) on **both devices**.
- This pairing is **separate from LinkDesk application-level pairing**.
- An unpackaged app cannot suppress or automate this system pairing dialog.

### 4.4 Two-Layer Pairing Model

| Layer | Mechanism | Purpose |
|-------|-----------|---------|
| **OS Layer (Wi-Fi Direct)** | Windows Pairing dialog (PIN/confirmation) | Authorizes WFD session establishment via `WFDStartOpenSession` |
| **App Layer (LinkDesk)** | TLS 1.3 mutual auth + SAS verification | Establishes cryptographic trust for input forwarding |

**Both layers are required.** Windows Pairing authorizes the radio link; LinkDesk pairing authorizes input forwarding.

### 4.5 Rust Integration via `windows-rs`

```toml
# Win32 Wi-Fi Direct bindings (require "Win32_NetworkManagement_WiFi" feature)
windows = { version = "0.62", features = [
    "Win32_NetworkManagement_WiFi",  # WFD* functions
    "Win32_Foundation",
    "Win32_System_IO",               # For OVERLAPPED async
] }
```

- `windows-rs` provides `WFDOpenHandle`, `WFDStartOpenSession`, etc. in `windows::Win32::NetworkManagement::WiFi`
- **Privilege requirements must be verified on hardware** — do not assume Administrator is mandatory without testing
- These work from **unpackaged EXE** (no MSIX required)
- WinRT `StreamSocket` can be used for data plane after WFD session established

### 4.5 Validation Procedure (HP Victus 15 + Acer Swift Go 14)

**Prerequisite:** Both laptops on Windows 11, Wi-Fi enabled, no Ethernet.

**Step 1: Check Hardware Support**
```powershell
# Check Wi-Fi Direct support
Get-NetAdapter | Where-Object { $_.NdisVersion -ge "6.40" } | Select-Object Name, NdisVersion
# Or: netsh wlan show wirelesscapabilities
# Look for "Wi-Fi Direct Supported: Yes"
```

**Step 2: Test Native WFD API Access (Test both normal and elevated)**
```rust
// Pseudocode — exact windows-rs binding signature must be verified
// use windows::Win32::NetworkManagement::WiFi::*;

// fn test_wfd_open_handle() -> windows::core::Result<()> {
//     let mut handle: HANDLE = 0;
//     let mut negotiated_version: u32 = 0;
//     unsafe {
//         // WFDOpenHandle signature: (dwClientVersion, pdwNegotiatedVersion, phClientHandle)
//         // Client version constant should be obtained from Windows SDK headers, not hardcoded
//         WFDOpenHandle(WFD_API_VERSION_1_0, &mut negotiated_version, &mut handle)?;
//     }
//     println!("WFD Handle: {:?}, Version: {}", handle, negotiated_version);
//     Ok(())
// }
```

**Step 3: Test Windows Pairing + WFD Session**
1. Pair devices via Windows Settings → Bluetooth & devices → Add device → Wi-Fi Direct
2. Accept pairing dialog on **both** laptops
3. Use `WFDStartOpenSession` to establish session
4. Establish TLS over resulting session

**Step 4: Validate Data Plane**
- Verify actual IP address assignment and routing
- Test bidirectional TCP connectivity
- Test with internet disabled

**Decision Gate:** If Steps 1–4 fail on **either** laptop, Wi-Fi Direct is **demoted to experimental** and Mobile Hotspot/Ethernet become primary offline transports.

---

## 4. Windows Mobile Hotspot Feasibility Analysis (API Distinctions — Corrected)

### 4.1 Six Distinct Operations — Each with Different Requirements

| Operation | Exact API | Required Capability | Works Unpackaged? | Restricted? | Mobile Operator Approval? | Notes |
|-----------|-----------|---------------------|-------------------|-------------|---------------------------|-------|
| **1. Detect active hotspot** | `NetworkInformation` / mDNS | None | ✅ Yes | No | No | Passive scan |
| **2. Connect to hotspot** | Standard TCP/mDNS | None | ✅ Yes | No | No | Standard client |
| **3. Create tethering manager** | `NetworkOperatorTetheringManager.CreateFromConnectionProfile` | `wiFiControl` | ❌ No (packaged + capability) | Yes | Yes (mobile operator) | "Any app can create the manager" but call requires capability |
| **2. Start tethering** | `StartTetheringAsync` | `wiFiControl` (restricted) | ❌ No | Yes | Yes | Requires mobile operator approval |
| **3. Configure access point** | `ConfigureAccessPointAsync` | `wiFiControl` (restricted) | ❌ No | Yes | Yes | |
| **3. Stop tethering** | `StopTetheringAsync` | `wiFiControl` (restricted) | ❌ No | Yes | Yes | |

**Verified from [NetworkOperatorTetheringManager.CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile):**
> "Any app can create the manager using this method. The call requires the `wiFiControl` device capability in the app manifest. Without that capability, the call fails."

**Required capability:** `wiFiControl` (listed in Windows requirements)
- This is a **restricted capability** requiring Microsoft Store approval
- Only available to mobile operator apps with specific approval
- **Unpackaged Tauri EXE cannot use this API** — no package identity for capability declaration

### 4.2 Legacy Hosted Network (`netsh wlan hostednetwork`) — Not a Replacement

| Feature | Legacy Hosted Network | Modern Mobile Hotspot |
|---------|----------------------|----------------------|
| API | `netsh wlan start hostednetwork` | `NetworkOperatorTetheringManager` |
| Max Clients | Limited (1–8) | Up to 8 |
| Band | 2.4 GHz only | 2.4 GHz + 5 GHz |
| Security | WPA2-PSK only | WPA2/WPA3-PSK |
| Internet Sharing | Manual ICS required | Built-in, automatic |
| Programmatic Control | `netsh` (unpackaged, admin) | Restricted capability |
| **Status** | **Deprecated** (may be removed) | **Current standard** |

**Do not use legacy hostednetwork as replacement** for modern Mobile Hotspot.

### 4.3 M0 Decision: Manual Hotspot Activation Only

**For M0, Mobile Hotspot transport uses manual user activation:**
1. User opens Windows Settings → Network & Internet → Mobile Hotspot
2. User enables "Share my Internet connection" (even without internet)
3. User configures SSID/password (or accepts defaults)
4. LinkDesk detects hotspot subnet (typically `192.168.137.0/24` or `172.16.x.0/24`)
4. LinkDesk uses mDNS + manual IP fallback for discovery
5. TCP + TLS session established normally

**Programmatic control deferred to post-M0** (requires MSIX packaging + restricted capability approval + mobile operator status).

### 4.4 Corrected Mobile Hotspot Activation Procedure

**For M0, Mobile Hotspot transport uses manual user activation:**
1. Open Windows Settings → Network & Internet → Mobile Hotspot
2. Enable Mobile Hotspot
3. Configure or confirm SSID and password
4. Connect the secondary laptop
5. Discover the peer using mDNS or manual IP
6. Establish the normal TCP and TLS connection

---

## 4. Bluetooth Classic RFCOMM Feasibility Analysis (Capability Clarified — Security Terminology Corrected)

### 5.1 Bluetooth Classic (RFCOMM) vs. BLE (GATT)

| Aspect | Bluetooth Classic (RFCOMM) | BLE (GATT) |
|--------|---------------------------|------------|
| **Throughput** | 1–3 Mbps (practical) | 0.5–1 Mbps (practical) |
| **Latency** | ~5–20 ms | ~10–50 ms |
| **Pairing** | Windows handles (SSP) | Windows handles (LE Secure Connections) |
| **Rust API** | `windows::Devices::Bluetooth::Rfcomm` | `windows::Devices::Bluetooth::GenericAttributeProfile` |
| **Service Discovery** | SDP (auto via `RfcommDeviceService`) | GATT (custom service UUID) |
| **Reconnection** | Moderate (legacy stack) | Good (LE privacy) |
| **M0 Suitability** | **Preferred for input streaming** | Viable but needs custom GATT design |

### 5.2 Security Terminology — Corrected

**Correction:**
- **Bluetooth Classic (BR/EDR)** uses **Secure Simple Pairing (SSP)**.
- **Bluetooth Low Energy (LE)** uses **Security Manager Protocol (SMP)**.

**Never describe Classic pairing as SMP.**

**Official Reference:** [Windows.Devices.Bluetooth namespace](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) — The namespace documentation explicitly distinguishes packaged vs. unpackaged application requirements.

**Impact:**
- **Classic Bluetooth (BR/EDR)** uses **Secure Simple Pairing (SSP)**.
- **Bluetooth Low Energy (LE)** uses **Security Manager Protocol (SMP)**.
- **Never describe Classic pairing as SMP.**
- Keep operating-system Bluetooth pairing separate from LinkDesk application-level authentication.

### 5.2 Capability Requirement — Clarified from Official Documentation

**Correction from Microsoft's Windows.Devices.Bluetooth documentation:**
> **Packaged applications must declare the `bluetooth` capability.**
> **Unpackaged desktop applications can access Bluetooth without a manifest declaration.**

**Official Reference:** [Windows.Devices.Bluetooth namespace](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) — The namespace documentation explicitly distinguishes packaged vs. unpackaged application requirements.

**Impact:**
- The `bluetooth` capability in `Package.appxmanifest` is **only required for packaged applications (MSIX)**.
- **Unpackaged desktop applications (standard EXE) can access Bluetooth WinRT APIs without a manifest declaration.**
- The `bluetooth` capability requirement cited from RfcommServiceProvider page applies to **packaged applications**.
- **D3 decision:** Approved — Physical RFCOMM validation remains mandatory. MSIX packaging is NOT required for Bluetooth access.

### 5.3 Bluetooth Discovery — Classic vs BLE (Separated)

**Classic Bluetooth (RFCOMM):**
- Windows Bluetooth device discovery via `DeviceInformation::FindAllAsync` with Bluetooth selector
- RFCOMM service discovery through SDP via `RfcommDeviceService`
- Service provider: `RfcommServiceProvider`
- Socket communication: `StreamSocket` / `StreamSocketListener`

**Bluetooth Low Energy (GATT):**
- Advertising: `BluetoothLEAdvertisementPublisher`
- Discovery: `BluetoothLEAdvertisementWatcher`
- GATT services and characteristics via `GattDeviceService`

**Do not combine the two mechanisms or imply BLE advertising discovers a Classic RFCOMM service.**

### 5.4 RFCOMM Remains Preferred Bluetooth Prototype

**Rationale:**
- Stream-oriented (like TCP) — natural fit for TLS + framed input protocol
- Higher practical throughput for mouse motion bursts
- Simpler implementation: `RfcommServiceProvider` (server) + `RfcommDeviceService` (client)
- Windows pairing UI handles authentication; we add app-layer mutual auth

**BLE as Deferred Option:** Implement only if RFCOMM proves unstable.

### 4.5 Corrected Rust Implementation Sketch (RFCOMM — Pseudocode)

```rust
// Official API references:
// - RfcommServiceProvider: https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider
// - RfcommServiceProvider.StartAdvertising: https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider.startadvertising
// - RfcommDeviceService.FromIdAsync: https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommdeviceservice.fromidasync
// - Send or receive files with RFCOMM: https://learn.microsoft.com/en-us/windows/apps/develop/devices-sensors/send-or-receive-files-with-rfcomm

// Server (Secondary laptop - receives input)
// Pseudocode — exact windows-rs binding signature must be verified

// async fn start_rfcomm_server() -> Result<()> {
//     // 1. Create service provider with LinkDesk service UUID
//     let provider = RfcommServiceProvider::CreateAsync(LINKDESK_SERVICE_UUID).await?;
//
//     // 2. Configure SDP attributes for LinkDesk service
//     // provider.SdpRawAttributes().insert(...); // LinkDesk service UUID, name, etc.
//
//     // 1. Create and bind the listener BEFORE starting advertising
//     let listener = StreamSocketListener::new();
//     listener.ConnectionReceived += |sender, args| { /* TLS handshake */ };
//
//     // 2. Bind the listener
//     listener.BindServiceNameAsync(provider.ServiceId()?.Name()?).await?;
//
//     // 2. Register connection-received handler BEFORE advertising
//     // (already done above)
//
//     // 3. Start advertising the SDP record
//     provider.StartAdvertising(listener, BluetoothServiceCapabilities::None).await?;
//
//     Ok(())
// }

// Client (Main laptop - sends input)
// Pseudocode — exact windows-rs binding signature must be verified

// async fn connect_rfcomm_client(device_id: &str) -> Result<()> {
//     // 1. Get device selector for the RFCOMM service
//     let selector = RfcommDeviceService::GetDeviceSelector(RfcommServiceId::FromUuid(LINKDESK_SERVICE_UUID));
//
//     // 2. Find all devices advertising this service
//     let devices = DeviceInformation::FindAllAsync(selector).await?;
//
//     // 2. Select the correct DeviceInformation entry (by ID, name, etc.)
//     let target_device = devices.iter().find(|d| d.Id() == device_id).ok_or("Device not found")?;
//
//     // 3. Get the RFCOMM service from the device
//     // FromIdAsync returns a single RfcommDeviceService, NOT an array
//     let service = RfcommDeviceService::FromIdAsync(target_device.Id()).await?;
//
//     // 3. Use the returned service's connection information
//     let socket = StreamSocket::new();
//     socket.ConnectAsync(service.ConnectionHostName(), service.ConnectionServiceName()).await?;
//
//     // 4. Perform TLS handshake over the socket
//     // ...
//
//     Ok(())
// }
```

**Key Corrections:**
1. ✅ Replace `AdvertiseAsync()` with documented `StartAdvertising(StreamSocketListener)`
2. ✅ Create and bind the listener **before** starting advertising
3. ✅ Register connection-received handler **before** advertising
4. ✅ Explain SDP attributes and LinkDesk service UUID configuration
4. ✅ Correct client discovery: `GetDeviceSelector` → `FindAllAsync` → select entry → `FromIdAsync` (returns **single** `RfcommDeviceService`, not array)
4. ✅ Use returned `RfcommDeviceService` connection information (`ConnectionHostName`, `ConnectionServiceName`)
4. ✅ Clearly separate official API pseudocode from verified Rust code
4. ✅ Retain distinction between packaged and unpackaged Bluetooth applications

**Do not claim the sketch compiles unless the exact windows-rs binding has been verified.**

### 6.6 Validation Plan (Mandatory)
1. Pair both laptops via Windows Settings (Bluetooth)
2. Implement minimal RFCOMM echo server/client in Rust (unpackaged)
3. Verify SDP discovery works
4. Establish RFCOMM connection
5. Exchange data in both directions
5. Test disconnect and reconnect
5. Test with Wi-Fi disabled
5. Do not require MSIX solely to test Bluetooth capability
5. Record exact failures, Windows build and Bluetooth adapter/driver

---

## 5. Offline Pairing and Security Protocol Specification (Full Mutual TLS for M0)

### 5.1 Design Goals
- **No internet, no CA, no TOFU without explicit verification**
- **Persistent device identity** — survives OS reinstall if user backs up key
- **Explicit user approval** — physical confirmation on both devices
- **Forward secrecy** — session keys ephemeral
- **Replay protection** — sequence numbers
- **Revocation** — user can "forget" a device

### 5.2 Device Identity

```
Device Identity = Ed25519 Keypair (32-byte private, 32-byte public)
Stored: %APPDATA%\LinkDesk\identity.key (encrypted with DPAPI)
Backup: User can export PEM file for migration (QR code optional)
```

**Generation:** On first run, generate keypair via `ed25519-dalek`. Public key = Device ID (base64url encoded, 43 chars).

**Notation:**
- `ID_A` = Device A's Ed25519 public key (identity)
- `sk_A` = Device A's Ed25519 private key
- `cert_A` = Self-signed X.509 certificate containing `ID_A` (subject = `ID_A`, issuer = `ID_A`)

### 5.3 TLS Credential Representation

Each device generates a **self-signed X.509 certificate** at identity creation:

```rust
cert_A = X509Certificate {
    version: v3,
    serial_number: random(),
    signature_algorithm: Ed25519,
    issuer: "CN=LinkDesk Device, O=LinkDesk, OU=DeviceID={ID_A}",
    validity: not_before=now, not_after=now + 10 years,
    subject: "CN=LinkDesk Device, O=LinkDesk, OU=DeviceID={ID_A}",
    subject_public_key_info: ID_A (Ed25519),
    extensions: [
        KeyUsage: DigitalSignature, KeyCertSign,
        ExtendedKeyUsage: ClientAuth, ServerAuth,
        SubjectKeyIdentifier: hash(ID_A),
        AuthorityKeyIdentifier: hash(ID_A),  // self-signed
    ],
    signature: sk_A.sign(tbs_certificate)
}
```

- **Private key (`sk_A`)** never leaves DPAPI-encrypted storage.
- **Certificate (`cert_A`)** is sent during TLS handshake as peer certificate.
- **No CA exists** — trust is established by verifying `cert_A` matches the expected `ID_A` stored in `trusted_devices`.

### 5.3 First-Time Pairing Protocol

```
MAIN (Initiator)                          SECONDARY (Responder)
     │                                         │
     ├──── Discovery Beacon ─────────────────►│
     │  { protocol: "linkdesk/1",             │
     │    device_id: ID_M, role: "main",      │
     │    transports: [...], port: 54321 }    │
     │                                         │
     │◄─── Discovery Response ────────────────┤
     │  { protocol: "linkdesk/1",             │
     │    device_id: ID_S, role: "secondary", │
     │    transports: [...], port: 54321 }    │
     │                                         │
     │  USER: "Pair with device ID_S?" [YES]  │
     │  USER: "Pair with device ID_M?" [YES]  │
     │                                         │
     ├──── TCP Connect ──────────────────────►│
     │                                         │
     ├──── TLS 1.3 ClientHello ─────────────►│
     │   (key_share: X25519,                  │
     │    signature_algorithms: Ed25519,      │
     │    alpn: "linkdesk/1")                 │
     │                                         │
     │◄─── TLS 1.3 ServerHello ───────────────┤
     │   (key_share: X25519,                  │
     │    certificate: cert_S,                │
     │    certificate_verify: sk_S.sign(...)) │
     │                                         │
     ├──── TLS 1.3 Certificate: cert_M ─────►│
     ├──── TLS 1.3 CertificateVerify ───────►│
     │   (sk_M.sign(handshake_context))       │
     │                                         │
     │  TLS 1.3 Handshake Complete            │
     │  (mutual auth via Ed25519 certs)       │
     │                                         │
     │  DERIVE SAS:                           │
     │  sas = TLS13_Exporter("linkdesk-sas", 32)│
     │  Display: 6-digit decimal (000000–999999)│
     │                                         │
     │  USER VERIFIES: "123456" == "123456"   │
     │  USER CONFIRMS ON BOTH DEVICES         │
     │                                         │
     │  STORE: trusted_devices {               │
     │    peer_id: ID_S, role: "secondary",   │
     │    cert_fingerprint: SHA256(cert_S),   │
     │    paired_at: now,                     │
     │  }                                     │
```

**Removed from M0:** `last_session_ticket` field — PSK resumption deferred entirely.

### 5.4 Relationship Between Identity Components

| Component | Relationship |
|-----------|-------------|
| **Advertised Device ID** | Base64url-encoded Ed25519 public key (`ID_A`) |
| **Ed25519 Public Key** | The cryptographic identity; used for CertificateVerify in TLS |
| **Self-Signed X.509 Certificate** | Contains `ID_A` in Subject/SubjectAltName; signed by `sk_A` |
| **Certificate Fingerprint** | SHA-256 of DER-encoded certificate; stored in `trusted_devices` |
| **Trusted-Device Record** | Contains `peer_id` (Device ID), `cert_fingerprint`, `role`, `paired_at` |

### 5.4 SAS Derivation (Corrected — ~19.93 bits entropy)

**V2/V3 Error:** Claimed "6 bytes = 48 bits" entropy. **Correction:** The TLS 1.3 exporter returns 32 bytes (256 bits). Converting to 6-digit decimal (modulo 1,000,000) yields **~19.93 bits of entropy** (log₂(1,000,000) ≈ 19.93), **not 48 bits**. The modulo operation discards most of the entropy.

**Corrected Rust Example (rustls 0.23+ API):**

```rust
// After TLS handshake completes, both sides compute:
// rustls 0.23+ API: export_keying_material(output, label, context)
// output: &mut [u8], label: &[u8], context: Option<&[u8]>
let mut sas_bytes = [0u8; 32];
tls_connection.export_keying_material(
    &mut sas_bytes,                    // output buffer (first parameter)
    b"EXPORTER-Keying-Material",       // label (RFC 8446 Section 7.5)
    Some(b"linkdesk-sas-v1"),          // context: Option<&[u8]>
)?;
// Convert to 6-digit decimal:
let sas_value = u64::from_le_bytes(sas_bytes[0..8].try_into()?) % 1_000_000;
let sas_display = format!("{:06}", sas_value);  // e.g., "123456"
```

**Properties:**
- Bound to the specific TLS handshake (includes ephemeral X25519 keys)
- **~19.93 bits entropy** → 1:1,000,000 guess probability (acceptable for SAS with user verification)
- Computed identically on both sides without network round-trip
- Displayed only during pairing; never stored
- **Reference:** [TLS 1.3 Exporter - RFC 8446 Section 7.5](https://www.rfc-editor.org/rfc/rfc8446#section-7.5)

### 5.5 TLS 1.3 Resumption — **Full Mutual TLS for M0, PSK Deferred**

**Decision for M0: Full mutual TLS handshakes only. PSK resumption deferred entirely.**

**Rationale:**
- Full mutual TLS with certs is simpler to implement correctly
- Session establishment < 1s on LAN (acceptable for M0)
- PSK resumption adds complexity with marginal latency benefit for first release
- Custom ticket design (`HKDF(sk_S, "linkdesk-ticket-key-v1")`) **removed** — not part of M0 architecture
- Can be added later as optimization without protocol changes

**M0 Reconnection Flow (Full Mutual TLS):**

```
MAIN                                         SECONDARY
     │                                         │
     ├──── TCP Connect ────────────────────────►│
     │                                         │
     ├──── TLS 1.3 ClientHello ────────────────►│
     │   (key_share: X25519,                    │
     │    signature_algorithms: Ed25519,        │
     │    alpn: "linkdesk/1")                   │
     │                                         │
     │◄─── TLS 1.3 ServerHello ─────────────────┤
     │   (key_share: X25519,                    │
     │    certificate: cert_S,                  │
     │    certificate_verify: sk_S.sign(...))   │
     │                                         │
     ├──── TLS 1.3 Certificate: cert_M ────────►│
     ├──── TLS 1.3 CertificateVerify ──────────►│
     │   (sk_M.sign(handshake_context))         │
     │                                         │
     │  TLS 1.3 Handshake Complete              │
     │  VERIFY: peer certificate fingerprint    │
     │  matches stored trusted_devices entry    │
     │  Resume application session              │
```

**PSK Resumption — Deferred to Post-M0:**
- If implemented later, use rustls built-in session resumption APIs
- No custom ticket encryption design (`HKDF(sk_S, "linkdesk-ticket-key-v1")` **removed**)
- Identity binding via rustls built-in mechanisms

### 5.6 Crypto Libraries (No Custom Crypto)

| Purpose | Crate | Version |
|---------|-------|---------|
| TLS 1.3 (client/server, exporter) | `rustls` + `tokio-rustls` | 0.23+ |
| X.509 certificate generation | `rcgen` | 0.12+ |
| Ed25519 signing/verification | `ed25519-dalek` | 2.1+ |
| X25519 key agreement | via `rustls` (internal) | — |
| HKDF / key derivation | `hkdf` | 0.12+ |
| DPAPI | `windows-rs` `Security::Cryptography::DataProtection` | 0.62+ |
| Secure memory zeroize | `zeroize` | 1.8+ |

**Reference:** [rustls - Rust](https://docs.rs/rustls/latest/rustls/) — TLS 1.3, exporter API

---

## 5. Device Discovery Design (Repaired)

### 6.1 Requirements
- **Intentional announcement** — no passive sniffing
- **Minimal metadata** — device_id, role, supported transports, port
- **No trust establishment** — discovery ≠ authentication
- **Works across all transports** — unified discovery message format

### 6.2 Discovery Message Format (CBOR)

```cbor
{
  1: "linkdesk/1",           // protocol version (text)
  2: "h3s9...",              // device_id (base64url Ed25519 pubkey)
  3: "main",                 // role: "main" | "secondary"
  4: ["wifi", "hotspot", "bt", "ethernet"], // transports (wifidirect omitted if not validated)
  5: 54321,                  // TCP port (for Wi-Fi transports)
  6: 1704067200              // timestamp (unix, for freshness)
}
```

### 6.3 Two Independent Discovery Mechanisms

#### A. Standard mDNS / DNS-SD (RFC 6762, RFC 6763)

| Property | Value |
|----------|-------|
| IPv4 Multicast | 224.0.0.251 |
| IPv6 Multicast | FF02::FB |
| UDP Port | 5353 |
| Service Name | `_linkdesk._tcp.local` |
| TXT Record | `version=1`, `device_id=<base64url>`, `role=main\|secondary`, `port=54321`, `transports=wifi,hotspot,bt,ethernet` |

- Use standard multicast group and port (224.0.0.251:5353 / FF02::FB:5353)
- Advertise `_linkdesk._tcp.local` via DNS-SD
- Define the service record and required TXT metadata
- Do not place secrets or authentication material in DNS records
- Document multicast limitations on college networks

#### B. LinkDesk Application Discovery Beacon (Custom UDP)

If a custom UDP beacon is still required for faster local discovery:

- **Multicast Group:** 239.255.255.250 (administratively scoped, per RFC 2365)
- **UDP Port:** 54320 (application-specific)
- **Packet Format (CBOR):**

```cbor
{
  1: "linkdesk/1",           // protocol version
  2: "h3s9...",              // device_id (base64url Ed25519 pubkey)
  3: "main",                 // role: "main" | "secondary"
  4: ["wifi", "hotspot", "bt", "ethernet"], // transports
  5: 54321,                  // TCP port
  6: 1704067200,             // timestamp (unix)
  7: "nonce..."              // optional freshness nonce
}
```

- Select an administratively scoped multicast group (239.255.255.250) that does not conflict with established protocols
- Assign a dedicated application UDP port (54320)
- Document the packet format and protocol version
- Add nonce or freshness design where useful
- Clearly state that discovery is unauthenticated and can be spoofed
- Never treat beacon identity as trusted identity

#### C. Manual IP

Manual IP entry must always remain available.

It must work even when:
- Multicast is blocked
- mDNS is unavailable
- College Wi-Fi client isolation prevents discovery
- DNS-SD is filtered

Distinguish discovery failure from actual network connectivity failure.

### 6.4 Discovery Security

- **No encryption** — discovery is public metadata
- **Rate limiting** — max 1 beacon/second per transport
- **Stale-message filtering** — timestamp field; ignore beacons >30 s old
- **Nonce/freshness** — optional nonce for stronger replay resistance
- **TLS authentication** = trusted peer identity
- **Discovery beacon** = public, untrusted metadata
- Never treat beacon identity as trusted identity
- Do not claim that an unauthenticated beacon is protected against all replay or spoofing attacks

---

## 6. Main/Secondary Role Design

### 6.1 Role Definition
| Role | Responsibilities |
|------|------------------|
| **Main** | Owns physical keyboard/mouse; captures input; initiates connections; controls screen topology; decides active destination |
| **Secondary** | Receives input events; injects via `SendInput`; reports display geometry (resolution, DPI, arrangement); passive listener |

### 6.2 Role Assignment
- **First run:** User selects role via UI (stored in config)
- **Changeable:** Settings → "Switch Role" (requires restart of input engine)
- **M0 Scope:** One Main + One Secondary, single active destination

---

## 6. Input Engine Architecture

### 9.1 Design Principle
**All high-frequency input processing in native Rust. Zero React/Tauri involvement in hot path.**

### 6.2 Capture Path (Main Laptop)

```
┌─────────────────────────────────────────────────────────────────┐
│                    DEDICATED HOOK THREAD                        │
│  Windows Message Loop (GetMessage/DispatchMessage)             │
│                                                                 │
│  WH_MOUSE_LL (LowLevelMouseProc)                               │
│      │                                                          │
│      ├─► Filter: suppress synthetic events (injected by us)    │
│      ├─► Transform: screen coords → logical topology coords    │
│      ├─► Boundary Check: crossed edge? → switch active device  │
│      ├─► Encode: InputFrame { seq, type, data, timestamp }     │
│      └─► Push to: lock-free mpsc queue → Network Task          │
│                                                                 │
│  WH_KEYBOARD_LL (LowLevelKeyboardProc)                         │
│      │                                                          │
│      ├─► Filter: suppress synthetic; track modifier state      │
│      ├─► Encode: InputFrame { seq, type, vk, flags, timestamp }│
│      └─► Push to: lock-free mpsc queue → Network Task          │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                   NETWORK TASK (TOKIO)                          │
│  mpsc receiver → TLS Write → Transport                          │
└─────────────────────────────────────────────────────────────────┘
```

**Key Implementation Details:**
- **Dedicated hook thread** with Windows message loop (`GetMessage`/`DispatchMessage`)
- **Minimal, non-blocking low-level hook callbacks** — immediate handoff to worker queue
- **Immediate handoff from callback to worker queue** (lock-free mpsc channel)
- **Hook health monitoring and recovery** — detect stuck hooks, restart if needed
- **Filtering injected events** to avoid recapture loops (track synthetic event markers)
- **Preservation of keyboard and mouse button transitions** — accurate down/up ordering
- **Coalescing only safe mouse movement events** — reduce queue pressure
- **Boundary detection and cursor clamping** — clamp to virtual desktop bounds
- **Correct mapping across different screen resolutions and DPI** — per-monitor DPI awareness
- **Return transition from secondary to main** — symmetric boundary logic
- **Emergency local hotkey** — `Ctrl+Alt+Shift+L` via `RegisterHotKey` toggles `InputEngine::pause()`
- **Receiver-side release of held inputs** — on socket closure, heartbeat timeout, session invalidation, or process shutdown, receiver locally releases all tracked remote inputs (independent watchdog)

### 6.2 Injection Path (Secondary Laptop)

```
┌─────────────────────────────────────────────────────────────────┐
│                    RECEIVER INJECTION                           │
│  TLS Read → Decode InputFrame → Validate seq (replay check)    │
│      │                                                          │
│      ├─► Track all remotely held keys and mouse buttons        │
│      ├─► Mouse: SetCursorPos + SendInput (MOUSEINPUT)          │
│      ├─► Keyboard: SendInput (KEYBDINPUT) with proper VK/Scan  │
│      ├─► Ack: Send InputAck { seq } back to Main               │
│      │                                                          │
│      └─► INDEPENDENT WATCHDOG:                                  │
│           On socket closure / heartbeat timeout / session      │
│           invalidation / process shutdown:                     │
│           → Release ALL tracked remote inputs (KEYUP/MOUSEUP)  │
└─────────────────────────────────────────────────────────────────┘
```

**Critical Safety Property:** Input state must never leak into a subsequent peer session. Receiver has independent watchdog that releases all tracked inputs on any connection termination.

### 6.3 Critical Windows Considerations (Corrected)

| Issue | Impact | Mitigation |
|-------|--------|------------|
| **UIPI** | `SendInput` blocked for elevated apps (Admin, UAC, Secure Desktop) | **Microsoft explicitly states** neither `SendInput` return value nor `GetLastError` identifies UIPI as cause. Document limitation; treat incomplete delivery as failure requiring safe recovery. Do not claim `GetLastError() == ERROR_ACCESS_DENIED` reliably detects UIPI. |
| **Secure Desktop** | Input hooks don't see events; injection blocked | Detect `OpenInputDesktop` failure; pause forwarding; show UI indicator |
| **Login/Lock Screen** | Different desktop; hooks not active | Detect session 0; pause; resume on user desktop switch |
| **DPI Scaling** | Physical vs logical coords differ | `SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2)` |
| **Multi-Monitor** | Coordinates span virtual desktop; negative coords possible | Maintains logical topology map (device → rect in virtual space) |
| **Key Release on Disconnect** | Stuck keys if connection drops mid-press | **Receiver-side:** On socket closure/timeout/shutdown, receiver locally releases ALL tracked remote inputs (independent watchdog). **Sender-side:** Stops capture and clears local session state. |
| **Emergency Pause** | User needs instant disable | Global hotkey (`Ctrl+Alt+Shift+L`) → `RegisterHotKey` → toggles `InputEngine::pause()` |

### 6.3 Input Protocol Frame (Versioned)

```rust
enum InputFrame {
    MouseMove { seq: u64, x: i32, y: i32, timestamp: u64 },
    MouseButton { seq: u64, button: MouseButton, down: bool, timestamp: u64 },
    MouseWheel { seq: u64, delta_x: i32, delta_y: i32, timestamp: u64 },
    KeyDown { seq: u64, vk: u16, scan: u16, flags: u32, timestamp: u64 },
    KeyUp { seq: u64, vk: u16, scan: u16, flags: u32, timestamp: u64 },
    TopologyChange { seq: u64, displays: Vec<DisplayInfo> }, // Secondary → Main
    Heartbeat { seq: u64 },
    Ack { seq: u64 },
    Pause { seq: u64 },
    Resume { seq: u64, last_acked_seq: u64 },
}
```
- **Framing:** Length-prefixed (u32 LE) + CBOR payload
- **Sequence numbers:** Per-direction u64, wrap at 2^64
- **Heartbeat:** Every 500 ms idle; timeout 3 s → reconnect

---

## 8. Proposed Rust Module Structure

```
linkdesk/
├── Cargo.toml
├── build.rs
├── src/
│   ├── main.rs
│   ├── lib.rs
│   ├── identity/
│   │   ├── mod.rs
│   │   ├── keys.rs
│   │   ├── fingerprint.rs
│   │   └── backup.rs
│   ├── discovery/
│   │   ├── mod.rs
│   │   ├── beacon.rs
│   │   ├── wifi_lan.rs
│   │   ├── wifi_direct.rs
│   │   ├── hotspot.rs
│   │   ├── bluetooth_classic.rs  # Classic RFCOMM discovery
│   │   ├── bluetooth_le.rs       # BLE discovery (deferred)
│   │   └── ethernet.rs
│   ├── transport/
│   │   ├── mod.rs
│   │   ├── trait.rs
│   │   ├── tcp.rs
│   │   ├── wifi_direct.rs
│   │   ├── hotspot.rs
│   │   ├── bluetooth_rfcomm.rs   # Classic RFCOMM
│   │   └── manager.rs
│   ├── session/
│   │   ├── mod.rs
│   │   ├── handshake.rs
│   │   ├── crypto.rs
│   │   ├── framing.rs
│   │   ├── heartbeat.rs
│   │   ├── state.rs
│   │   ├── handoff.rs
│   │   └── ticket.rs
│   ├── pairing/
│   │   ├── mod.rs
│   │   ├── protocol.rs
│   │   ├── ui.rs
│   │   └── store.rs
│   ├── input/
│   │   ├── mod.rs
│   │   ├── capture.rs
│   │   ├── inject.rs
│   │   ├── topology.rs
│   │   ├── protocol.rs
│   │   ├── pipeline.rs
│   │   ├── dpi.rs
│   │   └── safety.rs
│   ├── device/
│   │   ├── mod.rs
│   │   ├── manager.rs
│   │   ├── config.rs
│   │   └── database.rs
│   ├── ipc/
│   │   ├── mod.rs
│   │   ├── commands.rs
│   │   └── events.rs
│   └── error.rs
├── tauri/
│   ├── tauri.conf.json
│   ├── capabilities/
│   └── src/
│       ├── main.ts
│       ├── App.tsx
│       ├── components/
│       ├── hooks/
│       └── api.ts
├── migrations/
│   └── 001_initial.sql
├── tests/
│   ├── integration/
│   └── unit/
�── docs/
    ├── ARCHITECTURE.md
    ├── THREAT_MODEL.md
    ├── SECURITY_PROTOCOL.md
    └── TEST_PLAN.md
```

---

## 11. Dependency Recommendations (Verified)

```toml
[dependencies]
# Async Runtime
tokio = { version = "1.40", features = ["full", "rt-multi-thread"] }
tokio-rustls = "0.26"

# TLS & Crypto
rustls = { version = "0.23", features = ["aws-lc-rs", "logging", "tls12", "tls13"] }
aws-lc-rs = "0.1"
rcgen = "0.12"
ed25519-dalek = "2.1"
x25519-dalek = "2.0"
hkdf = "0.12"

# Windows API (WinRT + Win32)
windows = { version = "0.62", features = [
    "Devices_Bluetooth",
    "Devices_Bluetooth_Rfcomm",
    "Devices_Enumeration",
    "Networking_Sockets",
    "Networking_Connectivity",
    "Win32_UI_WindowsAndMessaging",
    "Win32_UI_Input_KeyboardAndMouse",
    "Win32_Foundation",
    "Win32_System_Threading",
    "Win32_Security_Cryptography_DataProtection",
    "Win32_Graphics_Gdi",
    "Win32_NetworkManagement_WiFi",  # WFD* functions
    "Foundation",
    "Storage_Streams",
] }

# Serialization
serde = { version = "1.0", features = ["derive"] }
cbor4ii = "0.3"

# Database
sqlx = { version = "0.8", features = ["sqlite", "runtime-tokio-rustls", "migrate"] }

# Tauri
tauri = { version = "2.0", features = ["macros"] }
tauri-plugin-shell = "2.0"
tauri-plugin-fs = "2.0"
tauri-plugin-dialog = "2.0"
tauri-plugin-notification = "2.0"
tauri-plugin-opener = "2.0"

# Utilities
anyhow = "1.0"
thiserror = "1.0"
tracing = { version = "0.1", features = ["std"] }
tracing-subscriber = { version = "0.3", features = ["env-filter", "fmt"] }
parking_lot = "0.12"
bytes = "1.5"
uuid = { version = "1.8", features = ["v4", "serde"] }
zeroize = "1.8"
```

---

## 11. Revised M0 Milestones (Dependencies Resolved)

### 11.1 M0 Split Overview

| Milestone | Focus | Outcome | Gate |
|-----------|-------|---------|------|
| **M0.1 Foundation** | Tauri, Identity, SQLite, Wi-Fi LAN Discovery, Raw TLS (no pairing) | App runs; devices discover over Wi-Fi LAN; raw TLS sessions work | Core compiles |
| **M0.2 Pairing & Trust** | Device pairing, SAS, trusted_devices, **full mutual TLS**, heartbeat | **First secure offline connection with internet disabled** | Pairing works |
| **M0.3 Router-Free Wi-Fi** | Mobile Hotspot (manual), Wi-Fi Direct (validation), Ethernet | Validates router-free scenarios; WFD promoted/demoted | WFD decision |
| **M0.4 Bluetooth & Ethernet** | RFCOMM + TLS, Ethernet static IP + mDNS | Prototypes validated; marked prototype/deferred | BT decision |
| **M0.5 Resilience** | Transport fallback, handoff, revocation, diagnostics, full test matrix | Production-ready networking foundation; M1 can begin | All tests pass |

### 12.1 M0.1 Foundation (Weeks 1–2) — **No Pairing Yet**

| Deliverable | Success Criteria |
|-------------|------------------|
| Tauri 2 + Rust workspace | `cargo tauri dev` launches React UI |
| Ed25519 identity + DPAPI + cert generation | Generate → Store → Export → Import works |
| SQLite schema + sqlx migrations | `trusted_devices`, `config`, `sessions` tables |
| Wi-Fi LAN Discovery (mDNS + custom UDP beacon) | Two laptops discover each other < 2 s |
| TCP Transport + rustls (raw, no auth) | TLS handshake + heartbeat works (self-signed certs accepted) |

**Note:** M0.1 establishes raw TLS connectivity. Self-signed certs are accepted. No pairing/trust yet. No input forwarding.

### 12.2 M0.2 Pairing & Trust (Weeks 3–4) — **First Secure Offline Connection**

| Deliverable | Success Criteria |
|-------------|------------------|
| Mutual TLS with certificate verification | Cert fingerprint matches `trusted_devices` |
| Pairing Protocol (full, with SAS) | First-time pair → SAS verify → `trusted_devices` populated |
| **Full TLS handshake on reconnect** | Restart apps → reconnect < 3 s (full handshake) |
| Heartbeat + Timeout + Reconnect | 3 s idle timeout → reconnect attempt |
| **Offline Test: Internet Disabled** | **M0-01, M0-02, M0-03 PASS with Wi-Fi/router, no internet** |

### 12.3 M0.3 Router-Free Wi-Fi Validation (Weeks 5–6)

| Deliverable | Success Criteria |
|-------------|------------------|
| Mobile Hotspot (manual activation) | Victus hotspot → Swift joins → Discover → Pair → Session |
| **Wi-Fi Direct Hardware Validation** | **Run Section 4.6 validation on both laptops** |
| Ethernet (crossover/static IP) | Static IPs → mDNS → Discover → Pair → Session |
| Transport Manager (selection + fallback) | Auto-select best; manual override; fallback works |

### 12.4 M0.4 Bluetooth & Ethernet Prototypes (Weeks 6–7)

| Deliverable | Success Criteria |
|-------------|------------------|
| Bluetooth RFCOMM + TLS | Pair via Windows Settings → RFCOMM echo → TLS session |
| **Bluetooth capability validation** | Test unpackaged RFCOMM works (no MSIX required) |
| Ethernet validated | Static IP + mDNS + TLS works both directions |

### 12.4 M0.5 Resilience (Weeks 7–8)

| Deliverable | Success Criteria |
|-------------|------------------|
| Safe Transport Handoff | Primary fails → fallback succeeds; held keys released |
| Revocation (Forget Device) | Deleted peer → next connection fails auth |
| Diagnostics UI | Real-time: transport, latency, seq, errors, tickets |
| **Full M0 Test Matrix (Section 13)** | **All applicable tests PASS offline** |

---

## 12. M0 Acceptance Criteria

| Test ID | Scenario | Pass Criteria | Milestone |
|---------|----------|---------------|-----------|
| **M0-01** | Both on college Wi-Fi (internet) | Discover → Pair → Session → Heartbeat 60 s | M0.2 |
| **M0-02** | College Wi-Fi, **no internet** | Same as M0-01 | M0.2 |
| **M0-03** | Local router, **no internet** | Same as M0-01 | M0.2 |
| **M0-04** | **Wi-Fi Direct only** (no router) | Windows Pairing → WFD Session → Pair → Session | M0.3 |
| **M0-05** | **Victus Hotspot** (no internet) | Manual hotspot → Swift joins → Discover → Pair → Session | M0.3 |
| **M0-06** | **Bluetooth only** (Wi-Fi off) | BT pair → RFCOMM → TLS Session → Heartbeat | M0.4 |
| **M0-07** | **Direct Ethernet** (crossover) | Static IPs → Discover → Pair → Session | M0.3 |
| **M0-08** | Restart both apps | Reconnect (full handshake) < 3 s | M0.2 |
| **M0-09** | Restart both laptops | Same as M0-08 | M0.5 |
| **M0-10** | Disconnect during session | Detect timeout (3 s) → Reconnect → Resume | M0.5 |
| **M0-11** | Reconnect previously paired offline | No internet; full handshake reconnect works | M0.2 |
| **M0-12** | Reject unpaired third device | Third device discovers but TLS auth fails | M0.2 |
| **M0-13** | Unauthorized connection attempt | Invalid cert → connection rejected; logged | M0.2 |
| **M0-14** | Multicast blocked (college Wi-Fi) | Fallback to mDNS/manual IP works | M0.1 |
| **M0-15** | Manual IP connection | Enter peer IP:port → connects without discovery | M0.1 |
| **M0-16** | Transport failure → fallback | Primary fails → auto-try fallback → succeeds | M0.5 |
| **M0-17** | Revoked device rejection | "Forget Device" → next connection fails auth | M0.5 |
| **M0-18** | Transport handoff + held-key release | Disconnect → receiver releases inputs → new transport → resume | M0.5 |

---

## 13. Multi-Device Testing Matrix

### 13.1 Hardware Requirements
| Item | Qty | Notes |
|------|-----|-------|
| HP Victus 15 (Main) | 1 | Primary test device |
| Acer Swift Go 14 (Secondary) | 1 | Primary test device |
| Ethernet cable (crossover or switch) | 1 | For M0-07 |
| USB Bluetooth dongles (if built-in unreliable) | 2 | Backup |
| College Wi-Fi access | As needed | For M0-01, M0-02, M0-14 |
| Isolated Wi-Fi router (no WAN) | 1 | For M0-03 |

### 13.2 Test Matrix

| Test | Wi-Fi LAN | Wi-Fi LAN (No Internet) | Local Router (No WAN) | Wi-Fi Direct | Victus Hotspot | Bluetooth | Ethernet |
|------|-----------|------------------------|----------------------|--------------|----------------|-----------|----------|
| **Discovery** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Pairing (First)** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Session + Heartbeat** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **App Restart Reconnect** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **OS Restart Reconnect** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Mid-Session Disconnect** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Offline Re-pair** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Reject Unknown** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Revoked Device Rejection** | ✅ | ✅ | ✅ | ⚠️ | ✅ | ✅ | ✅ |
| **Multicast Blocked** | N/A | ✅ | ✅ | N/A | N/A | N/A | N/A |
| **Manual IP** | ✅ | ✅ | ✅ | ⚠️ | ✅ | N/A | ✅ |
| **Transport Fallback** | N/A | N/A | N/A | → Hotspot | → Wi-Fi LAN | → Ethernet | → Wi-Fi LAN |
| **Transport Handoff** | N/A | N/A | N/A | → Hotspot | → Wi-Fi LAN | → Ethernet | → Wi-Fi LAN |

⚠️ = Only if validated on both laptops

---

## 14. Threat Model

### 14.1 Assets
| Asset | Sensitivity | Protection |
|-------|-------------|------------|
| Device Identity Private Key (`sk`) | Critical | DPAPI-encrypted at rest; zeroized on export |
| Session Keys | High | Ephemeral; TLS 1.3 forward secrecy |
| Input Keystrokes | High | Encrypted in transit (TLS); not logged |
| Pairing SAS | Medium | Displayed only during pairing; not stored |
| Trusted Device List | Medium | SQLite (local); user can revoke |
| Session Tickets | Medium | Not applicable for M0 (PSK deferred) |

### 14.2 Threat Analysis (STRIDE)

| Threat | Vector | Mitigation | Residual Risk |
|--------|--------|------------|---------------|
| **Spoofing** | Fake discovery beacon | Discovery ≠ trust; TLS mutual auth requires private key | Low (key protected by DPAPI) |
| **Tampering** | Modify input frames in transit | TLS 1.3 AEAD (AES-GCM/ChaCha20-Poly1305) | None |
| **Repudiation** | Deny pairing occurred | SAS verification recorded in UI log; user action required | Low |
| **Information Disclosure** | Sniff keystrokes | TLS encryption; no plaintext on wire | None (if TLS correct) |
| **DoS** | Flood discovery, exhaust connections | Rate limit beacons (1/s); connection limits; firewall | Medium (network-level DoS unavoidable) |
| **Elevation of Privilege** | Inject input into elevated apps | UIPI blocks `SendInput` to higher IL; documented limitation | **Accepted** — cannot bypass Windows security |

---

## 14. Technical Risks and Unresolved Questions

### 14.1 High-Risk Items (Must Resolve in M0)

| Risk | Impact | Resolution Plan |
|------|--------|-----------------|
| **Wi-Fi Direct WFD APIs privilege requirements** | Unknown if Admin required | **Validate Week 1** (normal + elevated); if fails → demote to experimental |
| **Wi-Fi Direct requires Windows Pairing first** | Adds UX step before LinkDesk pairing | Document as two-layer pairing; test UX |
| **Native WFD data plane validation** | WFD session ≠ TCP/IP connectivity | **Validate data plane** (IP assignment, routing, TCP) |
| **Mobile Hotspot programmatic control restricted** | Cannot start/stop hotspot from app | Manual activation for M0; deferred |
| **TLS 1.3 full handshake on reconnect** | Acceptable latency for M0 | **Full mutual TLS for M0**; defer PSK |
| **DPAPI key storage on Windows** | Identity persistence | Test key export/import across user sessions |
| **UIPI blocking SendInput** | Core functionality limitation | Document clearly; test all elevation scenarios in M1 |

### 15.2 Unresolved Questions

| # | Question | Options | Recommendation |
|---|----------|---------|----------------|
| **Q1** | Wi-Fi Direct: Native WFD APIs (privilege?) vs WinRT (MSIX)? | Native WFD / WinRT+MSIX / Defer | **Native WFD (unpackaged)**; test both normal + elevated |
| **Q2** | Hotspot: Manual-only for M0? | Manual / MSIX+approval | **Manual for M0** (guaranteed) |
| **Q3** | Bluetooth: RFCOMM works unpackaged? | Works / Requires MSIX / Fails | **Validate on hardware** |
| **Q4** | TLS resumption: PSK or full handshake for M0? | PSK / Full handshake | **Full mutual TLS for M0**; defer PSK |
| **Q5** | Minimum Windows version: Windows 11 only? | Yes / Win10 1809+ | **Windows 11 only** |
| **Q6** | Packaging: MSIX vs MSI vs Portable ZIP? | MSIX / MSI / ZIP | **Deferred** (depends on Q1, Q3) |
| **Q7** | Code signing: EV cert or self-sign? | EV / Self-signed | **Deferred** (depends on packaging) |

---

## 14. Realistic Milestone Roadmap

```
Week 1-2   │ M0.1 Foundation: Tauri, Identity, SQLite, Wi-Fi LAN Discovery, Raw TLS
Week 3-4   │ M0.2 Pairing & Trust: Mutual TLS, Pairing, SAS, trusted_devices, Heartbeat
Week 5-6   │ M0.3 Router-Free: Hotspot (manual), Wi-Fi Direct (validate), Ethernet
Week 6-7   │ M0.4 Bluetooth: RFCOMM + TLS (capability test), Ethernet validation
Week 7-8   │ M0.5 Resilience: Handoff, Revocation, Diagnostics, Full Test Matrix
──────────┼──────────────────────────────────────────────────────────────────────
Week 9-10  │ M1 Input Engine: Hooks, Capture, Injection, DPI, Safety
Week 11-12 │ M1 Integration: Input over LSN, Topology, Boundary Switch
Week 13-14 │ M2 Screen Topology: Multi-display, Arrangement UI, Transition
Week 15-16 │ M3 Reliability: Reconnect, Clipboard, Latency, CPU/Mem
Week 17-18 │ M4 Packaging: Installer, Signing, Docs, Security Review
```

---

## 15. Recommended Implementation Order

### Phase 1: Core Infrastructure (Week 1–2)
1. `cargo tauri init` → Tauri 2 + React + TypeScript
2. Rust workspace: `linkdesk-core`, `linkdesk-input`, `linkdesk-tauri`
3. Device Identity (Ed25519 + DPAPI + X.509 cert via `rcgen`)
4. SQLite + sqlx migrations
5. Basic Tauri commands: `get_identity`, `set_role`, `get_devices`

### Phase 2: Wi-Fi LAN Discovery & Raw TLS (Week 2–3)
6. Discovery trait + beacon codec (CBOR)
7. Wi-Fi LAN: mDNS + custom UDP beacon
8. TCP Transport + rustls (raw, accept self-signed)

### Phase 3: Pairing & Mutual TLS (Week 3–4)
9. TLS 1.3 config (rustls): mutual auth, cert fingerprint verification
10. Session Manager: handshake, framing, heartbeat, seq numbers
11. Pairing Protocol: SAS via TLS exporter, UI dialog, `trusted_devices` store
12. **Offline test: Internet disabled** — validate M0.2 criteria

### Phase 4: Router-Free Transports (Week 5–6)
13. **Wi-Fi Direct validation sprint** (Section 4.6) — parallel, 3 days
14. Hotspot: Manual activation + mDNS discovery
15. Ethernet: Static IP + mDNS + manual IP fallback
16. Transport Manager: Priority order, fallback, migration logic

### Phase 5: Bluetooth & Integration (Week 6–7)
17. Bluetooth RFCOMM + rustls (capability test)
18. Bluetooth validation: latency, throughput, reconnection
19. Integration: All transports through Transport Manager

### Phase 6: Reliability & Testing (Week 7–8)
20. Safe Transport Handoff (held key release, sequence sync)
21. Revocation (Forget Device)
21. Diagnostics UI (real-time transport monitor)
22. **Full M0 Test Matrix execution** (document results)
23. M0 Retrospective → M1 planning

### Phase 7: Input Engine (Week 9–12)
25. WH_MOUSE_LL / WH_KEYBOARD_LL hooks (crate `linkdesk-input`)
26. SendInput wrapper with UIPI-safe failure handling
27. Input Protocol implementation
28. Topology + Boundary Detection
29. Safety: stuck keys, emergency pause
30. M1 E2E test

---

## 15. D1–D7 Decision Table (Corrected)

| # | Decision | Status | Technical Justification | Evidence Required | Blocks Core? |
|---|----------|--------|-------------------------|-------------------|--------------|
| **D1** | **Wi-Fi Direct: Pursue as primary offline transport?** | **Approved with conditions** | Native WFD APIs exist in `wlanapi.h` for unpackaged apps; privilege requirements to be validated | Validate WFD APIs on both laptops (normal + elevated); if fails → demote | No (Hotspot/Ethernet fallback) |
| **D2** | **Mobile Hotspot: Manual-only for M0?** | **Approved** | `NetworkOperatorTetheringManager` requires `wiFiControl` restricted capability + mobile operator approval; manual activation guaranteed | Manual hotspot tested on both laptops | No |
| **D3** | **Bluetooth: RFCOMM vs BLE?** | **Approved** | RFCOMM works for "UWP and desktop apps"; **unpackaged desktop apps do not require manifest capability** per Microsoft docs; physical validation remains | Test RFCOMM from unpackaged Tauri on both laptops | No (Ethernet fallback) |
| **D4** | **Minimum Windows version: Windows 11 only?** | **Approved** | Simplifies DPI (`PER_MONITOR_AWARE_V2`), WinRT APIs, WebView2 | N/A | No |
| **D5** | **Input protocol: CBOR vs custom binary?** | **Approved** | CBOR (via `cbor4ii`) provides self-describing frames, debuggability, negligible overhead | N/A | No |
| **D6** | **Packaging: MSIX vs MSI vs Portable ZIP?** | **Deferred** | Depends on D1 (Wi-Fi Direct WinRT needs MSIX) and D3 (Bluetooth capability) | Decide after D1/D3 hardware validation | No (M0 uses unpackaged) |
| **D7** | **Code signing: EV certificate or self-sign?** | **Deferred** | If D6=MSIX → EV cert required; if D6=MSI/ZIP → self-sign for test, EV for production | Decide after D6 | No (M0 uses unpackaged) |

### Decision Dependencies
```
D1 (Wi-Fi Direct) ──affects──► D6 (Packaging: MSIX needed if D1=WinRT)
D3 (Bluetooth) ───affects────► D6 (Packaging: MSIX needed if capability required)
                                    │
                                    ▼
                               D7 (Code signing: EV cert needed if D6=MSIX)
```

---

## 16. Key Documentation References

### Microsoft Learn (Verified)
| Topic | URL |
|-------|-----|
| WiFiDirectDevice (WinRT) | https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice |
| wlanapi.h (Native WFD) | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/ |
| WFDOpenHandle | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle |
| WFDStartOpenSession | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdstartopensession |
| NetworkOperatorTetheringManager | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager |
| CreateFromConnectionProfile | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile |
| RfcommServiceProvider | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider |
| RfcommServiceProvider.StartAdvertising | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider.startadvertising |
| RfcommDeviceService.FromIdAsync | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommdeviceservice.fromidasync |
| Send/receive files with RFCOMM | https://learn.microsoft.com/en-us/windows/apps/develop/devices-sensors/send-or-receive-files-with-rfcomm |
| Bluetooth namespace (packaged vs unpackaged) | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth |
| NetworkOperatorTetheringManager.CreateFromConnectionProfile | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile |
| rustls export_keying_material | https://docs.rs/rustls/latest/rustls/struct.ConnectionCommon.html |
| SendInput (UIPI note) | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput |
| MSIX signing overview | https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview |
| Microsoft Store publishing FAQ | https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store |
| RFC 6762 (mDNS) | https://www.rfc-editor.org/rfc/rfc6762 |
| RFC 6763 (DNS-SD) | https://www.rfc-editor.org/rfc/rfc6763 |

### Rust Crates
| Crate | URL |
|-------|-----|
| `windows-rs` | https://microsoft.github.io/windows-docs-rs/ |
| `rustls` | https://docs.rs/rustls/latest/rustls/ |
| `tokio` | https://docs.rs/tokio/latest/tokio/ |
| `rcgen` | https://docs.rs/rcgen/latest/rcgen/ |
| `sqlx` | https://docs.rs/sqlx/latest/sqlx/ |
| `tauri` | https://tauri.app/v2/guides/ |

### Standards & RFCs
| Spec | Reference |
|------|-----------|
| TLS 1.3 | RFC 8446 |
| TLS PSK Resumption | RFC 8446 Section 2.2, 4.2.11 |
| TLS Exporter | RFC 8446 Section 7.5 |
| Ed25519 | RFC 8032 |
| X25519 | RFC 7748 |
| HKDF | RFC 5869 |
| CBOR | RFC 8949 |
| mDNS / DNS-SD | RFC 6762, RFC 6763 |

---

## 17. Physical Hardware Validation Plan

### 16.1 Test A — Native Wi-Fi Direct

**Target:** HP Victus 15 (Main) + Acer Swift Go 14 (Secondary)

**Steps:**
1. **Check adapter and driver support:**
   - `Get-NetAdapter | Where-Object { $_.NdisVersion -ge "6.40" }`
   - `netsh wlan show wirelesscapabilities` → "Wi-Fi Direct Supported: Yes"
   - Record Windows build (`ver`), Wi-Fi adapter model, driver version/date

2. **Test WFDOpenHandle (both normal and elevated):**
   - Run test binary as normal user → record return code, handle, negotiated version
   - Run test binary as Administrator → record return code, handle, negotiated version

3. **Test Windows Pairing:**
   - Settings → Bluetooth & devices → Add device → Wi-Fi Direct
   - Accept pairing dialog on **both** laptops
   - Verify devices appear as paired

4. **Test WFDStartOpenSession:**
   - Use paired device address from Step 3
   - Call `WFDStartOpenSession` with correct `WFD_SESSION_INFO`
   - Record return code, session establishment time

5. **Validate Data Plane:**
   - After session established, check IP address assignment (`ipconfig`)
   - Verify routing table shows WFD interface
   - Ping between laptops over WFD interface
   - Establish TCP connection + TLS handshake
   - Transfer test data (1 MB each direction)

6. **Record:**
   - Windows build (`ver`)
   - Wi-Fi adapter model + driver version/date
   - All API return codes (success/error codes)
   - Normal vs elevated execution results
   - Data plane connectivity results
   - Repeat with internet disabled

---

### 17.2 Test B — Bluetooth Classic RFCOMM

**Target:** HP Victus 15 + Acer Swift Go 14

**Steps:**
1. **Pair in Windows Settings:**
   - Settings → Bluetooth & devices → Add device → Bluetooth
   - Accept pairing on both laptops
   - Verify paired status

2. **Minimal RFCOMM Echo Test (unpackaged Tauri):**
   - Implement `RfcommServiceProvider::CreateAsync` on Secondary
   - Implement `RfcommDeviceService::FromIdAsync` on Main
   - Establish `StreamSocket` connection
   - Exchange 1 KB test data each direction

3. **Validate:**
   - SDP discovery (`RfcommDeviceService::FromIdAsync`)
   - Connection establishment time
   - Throughput (10 MB transfer each direction)
   - Latency (ping-pong 1000x small messages)
   - Disconnect/reconnect cycle (10x)
   - Test with Wi-Fi completely disabled

4. **Record:**
   - Windows build, Bluetooth adapter model, driver version
   - All API results (success/failure with codes)
   - Throughput, latency, reconnection time
   - Confirm unpackaged EXE works without MSIX

---

### 17.3 Test C — Manual Mobile Hotspot

**Steps:**
1. **Activate on Victus:**
   - Settings → Network & Internet → Mobile Hotspot → On
   - Configure SSID/password (or defaults)
   - Note subnet (typically `192.168.137.0/24`)

2. **Connect Swift Go:**
   - Wi-Fi settings → Connect to Victus hotspot
   - Verify IP assignment (DHCP)

3. **Validate Connectivity:**
   - Ping between laptops
   - mDNS discovery (`_linkdesk._tcp.local`)
   - Manual IP connection fallback
   - TCP + TLS session establishment
   - Disable internet on Victus → repeat all tests

---

### 17.4 Test D — Existing Wi-Fi LAN

**Steps:**
1. Connect both to same Wi-Fi network (college or isolated router)
2. Test with internet enabled
3. Test with internet unavailable (router WAN disconnected)
3. Test mDNS / DNS-SD discovery
3. Test custom UDP beacon discovery
3. Test manual IP fallback (disable multicast via firewall)
3. Document behavior if client isolation prevents peer-to-peer

---

### 17.5 Test E — Direct Ethernet

**Steps:**
1. Connect crossover cable or via switch
2. Static IP config (e.g., `10.0.0.1/24` and `10.0.0.2/24`)
3. Verify bidirectional TCP connectivity
4. Test mDNS + manual IP discovery
4. TLS session establishment
4. Test with internet disconnected

---

### 17.6 Test Documentation Template (Per Test)

For every test, record:
- **Purpose**
- **Preconditions**
- **Exact commands or Windows UI steps**
- **Expected result**
- **Failure result**
- **Diagnostic information collected** (API return codes, logs, Windows Event Viewer)
- **Pass/fail criteria**
- **Whether it blocks core architecture or only that optional transport**

**All hardware tests marked ⏳ Pending until actually performed.**

---

## 18. Implementation Status Audit

Per PHASE 9 of the correction mandate, the repository currently contains **documentation only**. No application features are implemented. No transport has been hardware validated. All physical tests remain Pending. No production-ready claim is permitted.

### Corrected Status Labels (V3.7)

| Transport / Feature | V3.6 Label | V3.7 Corrected Status |
|---------------------|------------|----------------------|
| Wi-Fi LAN (transport) | Proposed | **Pending** |
| Wi-Fi Direct (Native WFD) | Prototype required | **Pending** |
| Windows Mobile Hotspot (manual) | Proposed | **Pending** |
| Bluetooth Classic RFCOMM | Prototype required | **Pending** |
| BLE GATT | Deferred | **Not Started** |
| Direct Ethernet | Proposed | **Pending** |
| TLS 1.3 Mutual Auth | Proposed | **Not Started** |
| Device Identity / DPAPI | Proposed | **Not Started** |
| Pairing Protocol (SAS) | Proposed | **Not Started** |
| Input Engine (hooks) | Proposed | **Not Started** |
| Input Injection (SendInput) | Proposed | **Not Started** |
| M0.1 Foundation | Proposed | **Not Started** |
| M0.2 Pairing & Trust | Proposed | **Not Started** |
| M0.3 Router-Free | Proposed | **Not Started** |
| M0.4 Bluetooth & Ethernet | Proposed | **Not Started** |
| M0.5 Resilience | Proposed | **Not Started** |

**Status Legend (V3.7):**

**Implementation Maturity Statuses:**
- **Implemented** — Code compiles, runs, and passes all tests
- **Validated** — Tested on both laptops with internet disabled; all acceptance criteria met
- **Pending** — Architecture defined, implementation or hardware validation pending
- **Blocked** — Cannot proceed due to external dependency or validation failure
- **Not Started** — No implementation work has begun

**Architectural Decision Statuses:**
- **Approved** — Decision made, ready for implementation
- **Deferred** — Decision postponed pending validation or additional data
- **Unsupported** — Explicitly not supported in current scope
- **Rejected** — Decision rejected after evaluation

**Evidence Required for Each Status:**
- **Implemented** — Code compiles, runs, passes all tests
- **Validated** — Integration tests pass on both target laptops with internet disabled
- **Pending** — Architecture defined, implementation or hardware validation pending
- **Blocked** — Cannot proceed due to external dependency or validation failure
- **Not Started** — No implementation work has begun

**At current repository state:**
- No application feature is implemented
- No transport has been hardware validated
- All physical tests remain **Pending**
- No production-ready claim is permitted

---

## Appendix: Verification Checklist

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

## Appendix: Legend

| Symbol | Meaning |
|--------|---------|
| ✅ | **Verified fact** — confirmed via Microsoft Learn, crate docs, or testing |
| 📋 | **Assumption** — reasonable but not yet validated on target hardware |
| 💡 | **Recommendation** — architectural choice with rationale |
| ⏳ | **Pending validation** — requires hardware test or future decision |
| ❌ | **Explicitly not supported/deferred** |

---

**End of Architecture Report V3.7**

*This document represents the complete revised planning and research phase. Implementation must not begin until D1 (Wi-Fi Direct Native WFD) and D3 (Bluetooth RFCOMM) hardware validation is complete on both target laptops.*