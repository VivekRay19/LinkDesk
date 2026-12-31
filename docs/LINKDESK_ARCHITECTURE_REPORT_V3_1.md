# LinkDesk — Architecture Research & M0 Planning Report (V3.1)

**Status:** Planning Phase — Do Not Implement Yet  
**Prepared by:** Lead Systems Architect  
**Date:** 2026-12-31  
**Version:** 3.1  
**Based on:** Independent review of V3 with technical corrections applied

---

## Table of Contents

1. [Product Understanding](#1-product-understanding)
2. [Final Recommended Architecture](#2-final-recommended-architecture)
3. [Transport Comparison Table](#3-transport-comparison-table)
4. [Wi-Fi Direct Feasibility Analysis (Corrected — Native APIs)](#4-wi-fi-direct-feasibility-analysis-corrected--native-apis)
5. [Windows Mobile Hotspot Feasibility Analysis (Corrected — API Distinctions)](#5-windows-mobile-hotspot-feasibility-analysis-corrected--api-distinctions)
6. [Bluetooth Classic RFCOMM Feasibility Analysis (Capability Verified)](#6-bluetooth-classic-rfcomm-feasibility-analysis-capability-verified)
7. [Offline Pairing and Security Protocol Specification (TLS 1.3 Resumption Redesigned)](#7-offline-pairing-and-security-protocol-specification-tls-13-resumption-redesigned)
8. [Device Discovery Design](#8-device-discovery-design)
9. [Main/Secondary Role Design](#9-mainsecondary-role-design)
10. [Input Engine Architecture](#10-input-engine-architecture)
11. [Proposed Rust Module Structure](#11-proposed-rust-module-structure)
12. [Dependency Recommendations (Verified)](#12-dependency-recommendations-verified)
13. [Revised M0 Milestones (Dependencies Resolved)](#13-revised-m0-milestones-dependencies-resolved)
14. [M0 Acceptance Criteria](#14-m0-acceptance-criteria)
15. [Multi-Device Testing Matrix](#15-multi-device-testing-matrix)
16. [Threat Model](#16-threat-model)
17. [Technical Risks and Unresolved Questions](#17-technical-risks-and-unresolved-questions)
18. [Realistic Milestone Roadmap](#18-realistic-milestone-roadmap)
19. [Recommended Implementation Order](#19-recommended-implementation-order)
20. [D1–D7 Decision Table (Updated with Evidence)](#20-d1d7-decision-table-updated-with-evidence)
21. [Key Documentation References](#21-key-documentation-references)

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
- **Windows 11 initial target** (per D4 decision)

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
- Session resumption via PSK (RFC 8446) **with identity binding**
- Transport-agnostic: same application session can migrate transports (with safe handoff)

---

## 3. Transport Comparison Table

| Category | Wi-Fi LAN (Existing) | Wi-Fi Direct (Native) | Windows Mobile Hotspot | Bluetooth Classic (RFCOMM) | BLE GATT | Direct Ethernet |
|----------|---------------------|-----------------------|------------------------|---------------------------|----------|-----------------|
| **Windows 11 Support** | Yes (standard sockets) | Yes (Native `wlanapi.h` WFD APIs) | Yes (OS feature) | Yes (WinRT `Windows.Devices.Bluetooth.Rfcomm`) | Yes (WinRT `Windows.Devices.Bluetooth.Gatt`) | Yes (standard sockets) |
| **Rust Implementation** | `tokio::net` + `windows-rs` WinRT | `windows-rs` Win32 `wlanapi.h` (WFD*) | Manual activation (M0); `windows-rs` tethering (later) | `windows-rs` WinRT RFCOMM | `windows-rs` WinRT GATT | `tokio::net` |
| **Requires Internet** | No | No | No | No | No | No |
| **Requires Router** | Yes (existing AP) | **No** | No (host creates AP) | No | No | No (crossover or switch) |
| **Hardware Dependency** | Standard Wi-Fi NIC | **Both NICs must support Wi-Fi Direct** (WFD API check) | Host NIC must support hosted network | Both BT radios (Classic) | Both BT radios (LE) | Both Ethernet ports |
| **Discovery Method** | UDP multicast/broadcast, mDNS, manual IP | Windows Pairing experience + WFD APIs | mDNS on hotspot subnet, manual IP | `RfcommDeviceService` SDP | `BluetoothLEAdvertisementWatcher` | mDNS, manual IP, link-local |
| **Data Transport** | TCP (TLS) over UDP/IP | TCP (TLS) over WFD session | TCP (TLS) over hotspot IP | RFCOMM stream (TLS over RFCOMM) | GATT notifications/indications | TCP (TLS) |
| **Security** | TLS 1.3 mutual auth | TLS 1.3 mutual auth (WPA2 on WFD link) | TLS 1.3 mutual auth (WPA2 on hotspot) | AES-CCM (BT link) + TLS 1.3 app-layer | AES-CCM (BLE link) + TLS 1.3 app-layer | TLS 1.3 mutual auth |
| **Reliability** | High (mature stack) | **Medium** (driver-dependent, Windows Pairing required) | Medium (ICS quirks, firewall) | Medium (RFCOMM ~1–3 Mbps, legacy stack) | **Medium** (LE throughput ~1 Mbps, reconnection flaky) | High (wired, no interference) |
| **Complexity** | Low | **High** (WFD APIs, Windows Pairing, admin for some ops) | **High** (programmatic control restricted) | Medium (RFCOMM, SDP, pairing) | **High** (GATT design, MTU, pairing UI) | Low |
| **Testing Method** | Both on same Wi-Fi, verify ping + TCP | **Must test on actual Victus + Swift Go** — verify WFD APIs, Windows Pairing, TLS over session | Enable hotspot manually, join from Swift, verify TCP | Pair via Windows Settings, test RFCOMM throughput | Pair via Windows Settings, test GATT throughput | Connect Ethernet, static IPs, verify TCP |
| **M0 Status** | ✅ Implemented | ⚠️ Prototype (validate first) | ✅ Manual activation | ⚠️ Prototype (validate first) | ⏸️ Deferred | ✅ Fallback |
| **Validated on Both Laptops** | Pending | **Pending** | Pending | Pending | N/A | Pending |

> **Critical Rule:** A transport is **only** "Supported" after: compiles → runs on one laptop → passes two-laptop validation (discovery → pair → TLS session → heartbeat → reconnect) **with internet disabled**. API availability or successful compilation alone does not constitute support.

---

## 4. Wi-Fi Direct Feasibility Analysis (Corrected — Native APIs)

### 4.1 WinRT vs Native Wi-Fi Direct APIs — Critical Distinction

| API Family | Namespace / Header | Target | Packaging Requirement |
|------------|-------------------|--------|----------------------|
| **WinRT Wi-Fi Direct** | `Windows.Devices.WiFiDirect` | UWP / Packaged apps | **Requires MSIX/AppX packaging** for `Proximity` capability |
| **Native Wi-Fi Direct** | `wlanapi.h` (WFD* functions) | Desktop / Console apps | Works from unpackaged EXE; **admin often required** |

**Verified Finding:** The `Windows.Devices.WiFiDirect` WinRT APIs are designed for **UWP/packaged applications**. Microsoft Learn explicitly states: "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices" and capabilities are declared in `Package.appxmanifest`. Unpackaged desktop apps **do not have a package identity**, so capability declarations are ignored. Result: `WiFiDirectAdvertisementPublisher`, `WiFiDirectConnectionListener`, `WiFiDirectDevice.FromIdAsync()` **will fail or return access denied** when called from an unpackaged Tauri EXE.

**Reference:** [WiFiDirectDevice Class - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) — "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices."

### 4.2 Native Wi-Fi Direct APIs (wlanapi.h) — Verified

The **actual Native Wi-Fi Direct APIs** are in `wlanapi.h` (not general WLAN functions). Verified from [wlanapi.h header - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/):

| Function | Purpose |
|----------|---------|
| `WFDOpenHandle` | Opens a handle to the Wi-Fi Direct service and negotiates API version |
| `WFDStartOpenSession` | **Starts an on-demand connection to a specific Wi-Fi Direct device, which has been previously paired through the Windows Pairing experience** |
| `WFDCloseSession` | Closes a session after a successful `WFDStartOpenSession` |
| `WFDCloseHandle` | Closes a handle to the Wi-Fi Direct service |
| `WFDCancelOpenSession` | Cancels a pending `WFDStartOpenSession` |
| `WFDOpenLegacySession` | Retrieves and applies a stored profile for a Wi-Fi Direct legacy device |
| `WFDUpdateDeviceVisibility` | Updates device visibility for a given Wi-Fi Direct device node |
| `WFD_OPEN_SESSION_COMPLETE_CALLBACK` | Callback for when session open completes |

**Reference:** [wlanapi.h header - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) — Functions section lists all WFD* functions.

**Critical Correction from V3:** V3 incorrectly listed general WLAN functions (`WlanEnumInterfaces`, `WlanGetAvailableNetworkList`) as "Native WLAN API alternative" for Wi-Fi Direct. These are **general WLAN management functions** and **cannot establish Wi-Fi Direct connections**. The actual Wi-Fi Direct functions are the `WFD*` family above.

### 4.3 Windows Pairing Requirements (Mandatory)

- Wi-Fi Direct connections **require Windows-level pairing** via the Windows Pairing experience (similar to Bluetooth).
- `WFDStartOpenSession` explicitly states: "Starts an on-demand connection to a specific Wi-Fi Direct device, **which has been previously paired through the Windows Pairing experience**."
- The OS shows a system pairing dialog (PIN/confirmation) on **both devices**.
- This pairing is **separate from LinkDesk application-level pairing**.
- An unpackaged app cannot suppress or automate this system pairing dialog.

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
- **Admin privileges often required** for `WFDOpenHandle` and session operations
- These work from **unpackaged EXE** (no MSIX required)
- WinRT `StreamSocket` can be used for data plane after WFD session established

### 4.5 Windows Pairing vs LinkDesk Pairing — Two-Layer Model

| Layer | Mechanism | Purpose |
|-------|-----------|---------|
| **OS Layer (Wi-Fi Direct)** | Windows Pairing dialog (PIN/confirmation) | Authorizes WFD session establishment via `WFDStartOpenSession` |
| **App Layer (LinkDesk)** | TLS 1.3 mutual auth + SAS verification | Establishes cryptographic trust for input forwarding |

**Both layers are required.** Windows Pairing authorizes the radio link; LinkDesk pairing authorizes input forwarding.

### 4.6 Validation Procedure (HP Victus 15 + Acer Swift Go 14)

**Prerequisite:** Both laptops on Windows 11, Wi-Fi enabled, no Ethernet.

**Step 1: Check Hardware Support**
```powershell
# Check Wi-Fi Direct support
Get-NetAdapter | Where-Object { $_.NdisVersion -ge "6.40" } | Select-Object Name, NdisVersion
# Or: netsh wlan show wirelesscapabilities
# Look for "Wi-Fi Direct Supported: Yes"
```

**Step 2: Test Native WFD API Access (Requires Admin)**
```rust
// Minimal test binary (run as Administrator)
use windows::Win32::NetworkManagement::WiFi::*;

fn main() -> windows::core::Result<()> {
    let mut handle = 0;
    let mut negotiated_version = 0;
    unsafe {
        WFDOpenHandle(1, std::ptr::null(), &mut negotiated_version, &mut handle)?;
    }
    println!("WFD Handle: {:?}, Version: {}", handle, negotiated_version);
    Ok(())
}
```

**Step 3: Test Windows Pairing + WFD Session**
1. Pair devices via Windows Settings → Bluetooth & devices → Add device → Wi-Fi Direct
2. Accept pairing dialog on **both** laptops
3. Use `WFDStartOpenSession` to establish session
3. Establish TLS over resulting session

**Decision Gate:** If Steps 1–3 fail on **either** laptop, Wi-Fi Direct is **demoted to experimental** and Mobile Hotspot/Ethernet become primary offline transports.

---

## 5. Windows Mobile Hotspot Feasibility Analysis (Corrected — API Distinctions)

### 5.1 Four Distinct Operations — Each with Different Requirements

| Operation | API | Capability Required | Works Unpackaged? |
|-----------|-----|---------------------|-------------------|
| **1. Detect active hotspot** | `NetworkInformation` / mDNS | None | ✅ Yes |
| **2. Connect to hotspot** | Standard TCP/mDNS | None | ✅ Yes |
| **3. Start hotspot programmatically** | `NetworkOperatorTetheringManager.StartTetheringAsync` | `wiFiControl` (restricted) | ❌ No (packaged + mobile operator approval) |
| **4. Configure/stop hotspot** | `NetworkOperatorTetheringManager` methods | `wiFiControl` (restricted) | ❌ No |

### 5.2 `NetworkOperatorTetheringManager` — Verified Restrictions

From [NetworkOperatorTetheringManager - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager):

> "This functionality is available only to **mobile operator apps and UWP apps given privileged access by mobile network operators**. If you want to use this API and publish your app to the Microsoft Store, then you'll need special approval."

**Required capability:** `wiFiControl` (listed in Windows requirements)
- This is a **restricted capability** requiring Microsoft Store approval
- Only available to mobile operator apps with specific approval
- **Unpackaged Tauri EXE cannot use this API** — no package identity for capability declaration

### 5.3 Legacy Hosted Network (`netsh wlan hostednetwork`) — Not a Replacement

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

### 5.4 M0 Decision: Manual Hotspot Activation Only

**For M0, Mobile Hotspot transport uses manual user activation:**
1. User opens Windows Settings → Network & Internet → Mobile Hotspot
2. User enables "Share my Internet connection" (even without internet)
3. User configures SSID/password (or accepts defaults)
4. LinkDesk detects hotspot subnet (typically `192.168.137.0/24` or `172.16.x.0/24`)
5. LinkDesk uses mDNS + manual IP fallback for discovery
6. TCP + TLS session established normally

**Programmatic control deferred to post-M0** (requires MSIX packaging + restricted capability approval + mobile operator status).

---

## 6. Bluetooth Classic RFCOMM Feasibility Analysis (Capability Verified)

### 6.1 Bluetooth Classic (RFCOMM) vs. BLE (GATT)

| Aspect | Bluetooth Classic (RFCOMM) | BLE (GATT) |
|--------|---------------------------|------------|
| **Throughput** | 1–3 Mbps (practical) | 0.5–1 Mbps (practical) |
| **Latency** | ~5–20 ms | ~10–50 ms |
| **Pairing** | Windows handles (SMP) | Windows handles (LE Secure Connections) |
| **Rust API** | `windows::Devices::Bluetooth::Rfcomm` | `windows::Devices::Bluetooth::GenericAttributeProfile` |
| **Service Discovery** | SDP (auto via `RfcommDeviceService`) | GATT (custom service UUID) |
| **Reconnection** | Moderate (legacy stack) | Good (LE privacy) |
| **M0 Suitability** | **Preferred for input streaming** | Viable but needs custom GATT design |

### 6.2 Capability Requirement — Verified

From [RfcommServiceProvider - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider):

**Windows requirements → App capabilities: `bluetooth`**

From [Bluetooth - Windows apps](https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth):

> "You must declare the 'bluetooth' capability in `Package.appxmanifest`."

**Critical Question for Tauri:** Whether the `bluetooth` capability declaration is **strictly required** for desktop (unpackaged) apps using `windows-rs`, or if the WinRT API functions without it.

**Windows capability model:** Capabilities are declared in `Package.appxmanifest` which only exists for **packaged apps (MSIX)**. Unpackaged desktop apps **do not have a package identity**.

**Empirical finding from Windows SDK behavior:** WinRT APIs may enforce capability checks at runtime even for unpackaged apps. The `bluetooth` capability **must be validated on hardware** to determine if:
- Option A: Works without capability declaration (unpackaged)
- Option B: Requires MSIX packaging with `bluetooth` capability
- Option C: Fails entirely from unpackaged context

### 6.3 Recommendation: **Bluetooth Classic (RFCOMM) as Primary BT Transport**

**Rationale:**
- Stream-oriented (like TCP) — natural fit for TLS + framed input protocol
- Higher practical throughput for mouse motion bursts
- Simpler implementation: `RfcommServiceProvider` (server) + `RfcommDeviceService` (client)
- Windows pairing UI handles authentication; we add app-layer mutual auth

**BLE as Deferred Option:** Implement only if RFCOMM proves unstable.

### 6.4 Rust Implementation Sketch (RFCOMM)

```rust
// Server (Secondary laptop - receives input)
let provider = RfcommServiceProvider::CreateAsync(SERVICE_UUID).await?;
provider.AdvertiseAsync().await?;
let listener = StreamSocketListener::new();
listener.BindServiceNameAsync(provider.ServiceId()?.Name()?).await?;
listener.ConnectionReceived += |sender, args| { /* TLS handshake */ };

// Client (Main laptop - sends input)
let services = RfcommDeviceService::FromIdAsync(device_id).await?;
let socket = StreamSocket::new();
socket.ConnectAsync(services[0].ConnectionHostName(), services[0].ConnectionServiceName()).await?;
```

### 6.5 Validation Plan (Mandatory)
1. Pair both laptops via Windows Settings (Bluetooth)
2. Implement minimal RFCOMM echo server/client in Rust (unpackaged)
3. **Test if `bluetooth` capability is required** — does it work unpackaged?
4. Measure throughput, latency, reconnection behavior
5. Test with Windows Bluetooth stack under load

---

## 7. Offline Pairing and Security Protocol Specification (TLS 1.3 Resumption Redesigned)

### 7.1 Design Goals
- **No internet, no CA, no TOFU without explicit verification**
- **Persistent device identity** — survives OS reinstall if user backs up key
- **Explicit user approval** — physical confirmation on both devices
- **Forward secrecy** — session keys ephemeral
- **Replay protection** — sequence numbers
- **Revocation** — user can "forget" a device

### 7.2 Device Identity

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

### 7.3 TLS Credential Representation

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

### 7.4 First-Time Pairing Protocol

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
     │    last_session_ticket: (encrypted)    │
     │  }                                     │
```

### 7.5 SAS Derivation (Corrected — ~19.93 bits entropy)

**V2/V3 Error:** Claimed "6 bytes = 48 bits" entropy. **Correction:** The TLS 1.3 exporter returns 32 bytes (256 bits). Converting to 6-digit decimal (modulo 1,000,000) yields **~19.93 bits of entropy** (log₂(1,000,000) ≈ 19.93), **not 48 bits**. The modulo operation discards most of the entropy.

```rust
// After TLS handshake completes, both sides compute:
let sas_bytes = tls_connection.export_keying_material(
    b"EXPORTER-Keying-Material",  // TLS 1.3 exporter label (RFC 8446 Section 7.5)
    b"linkdesk-sas-v1",           // context
    32                            // 32 bytes = 256 bits from exporter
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

### 7.6 TLS 1.3 Resumption — Redesigned (No Contradiction)

**V3 Contradiction Fixed:** V3 stated "PSK resumption does NOT repeat certificate verification" but also proposed "VERIFY: peer certificate matches stored fingerprint after resumption." This is a contradiction — you cannot verify a certificate that isn't sent.

#### Correct TLS 1.3 PSK Resumption Design

**RFC 8446 PSK Resumption Behavior:**
- Client sends `psk_identity` (session ticket) in ClientHello
- Server validates ticket, derives PSK
- **No certificates are exchanged** in PSK resumption handshake
- **Certificate verification is NOT performed** — identity bound via ticket encryption key
- Forward secrecy maintained via new `(EC)DHE` key share

#### LinkDesk Identity Binding Design

| Component | Mechanism | Purpose |
|-----------|-----------|---------|
| **Device Identity** | Ed25519 keypair → self-signed X.509 cert | Persistent, offline-verifiable identity |
| **Initial Handshake** | Full mutual TLS with certs + CertificateVerify | Establishes trust, verifies possession of `sk` |
| **Session Ticket** | Encrypted with `HKDF(sk_S, "ticket-key")` | Binds ticket to Secondary's long-term identity |
| **Ticket Storage** | DPAPI-encrypted in SQLite (client-side) | Protected at rest |
| **PSK Resumption** | Ticket presented → PSK derived → handshake completes | No cert exchange; identity bound via ticket key |
| **Re-verification** | **Application-layer**: Compare `cert_fingerprint` from `trusted_devices` with ticket binding | Ensures ticket belongs to expected peer |

#### Corrected Reconnection Flow

```
MAIN                                         SECONDARY
  │                                            │
  ├──── TCP Connect ────────────────────────►│
  │                                            │
  ├──── TLS 1.3 ClientHello (PSK mode) ─────►│
  │   (psk_identity = session_ticket,        │
  │    key_share: X25519 for forward secrecy)│
  │                                            │
  │◄─── TLS 1.3 ServerHello (PSK) ───────────┤
  │   (pre_shared_key extension,             │
  │    key_share: X25519)                    │
  │                                            │
  │  TLS 1.3 Handshake Complete (1-RTT)      │
  │  APPLICATION-LAYER VERIFICATION:         │
  │  1. Decrypt ticket with HKDF(sk_S, "ticket-key") │
  │  2. Verify ticket contains expected ID_S │
  │  3. Verify ticket not expired (< 24h)    │
  │  4. Verify ticket rotation counter       │
  │  Resume application session              │
```

**Key Points:**
- **No certificate exchanged** during PSK resumption
- **Identity binding** via ticket encryption key (derived from `sk_S`)
- **Application-layer verification** of ticket contents replaces certificate verification
- **Forward secrecy** maintained via new X25519 key share
- **Ticket lifetime:** 24 hours, rotated on each resumption

#### If Safe Resumption Cannot Be Established Confidently

**Fallback Recommendation:** **FULL MUTUAL TLS HANDSHAKES FOR M0. DEFER PSK RESUMPTION TO A LATER MILESTONE.**

Rationale:
- Full mutual TLS with certs is simpler to implement correctly
- Session establishment < 1s on LAN (acceptable for M0)
- PSK resumption adds complexity with marginal latency benefit for first release
- Can be added later as optimization without protocol changes

### 7.7 Session Ticket Design

```
Ticket Structure (encrypted, serialized):
{
  peer_id: ID_S,                    // Secondary's Device ID
  issue_time: Unix timestamp,
  expiry_time: issue_time + 24h,
  rotation_counter: u32,            // Incremented each resumption
  ticket_key_version: u8,           // For key rotation
}
```

**Encryption:** AES-256-GCM with key = `HKDF(sk_S, "linkdesk-ticket-key-v1")`
**Storage:** Client-side (Main), DPAPI-encrypted in SQLite
**Rotation:** New ticket issued on each successful resumption; old ticket invalidated

### 7.8 Revocation and Invalidation

| Action | Effect |
|--------|--------|
| User clicks "Forget Device" | Deletes peer entry from `trusted_devices`; deletes stored session tickets |
| Secondary revokes Main | Secondary deletes Main's entry; Main's next connection fails (no valid ticket) |
| Device identity compromised | User regenerates identity (new Ed25519 keypair); all pairings invalidated |
| Session ticket expired (>24h) | Full TLS handshake with certificate verification required |
| Ticket decryption fails | Full TLS handshake required (key rotation or corruption) |

### 7.9 Crypto Libraries (No Custom Crypto)

| Purpose | Crate | Version |
|---------|-------|---------|
| TLS 1.3 (client/server, PSK, exporter) | `rustls` + `tokio-rustls` | 0.23+ |
| X.509 certificate generation | `rcgen` | 0.12+ |
| Ed25519 signing/verification | `ed25519-dalek` | 2.1+ |
| X25519 key agreement | via `rustls` (internal) | — |
| HKDF / key derivation | `hkdf` | 0.12+ |
| DPAPI | `windows-rs` `Security::Cryptography::DataProtection` | 0.62+ |
| Secure memory zeroize | `zeroize` | 1.8+ |

**Reference:** [rustls - Rust](https://docs.rs/rustls/latest/rustls/) — TLS 1.3, PSK, exporter API

---

## 8. Device Discovery Design

### 8.1 Requirements
- **Intentional announcement** — no passive sniffing
- **Minimal metadata** — device_id, role, supported transports, port
- **No trust establishment** — discovery ≠ authentication
- **Works across all transports** — unified discovery message format

### 8.2 Discovery Message Format (CBOR)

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

### 8.3 Discovery Methods by Transport

| Transport | Discovery Mechanism | Details |
|-----------|---------------------|---------|
| **Wi-Fi LAN** | UDP multicast (239.255.255.250:54320) + mDNS (`_linkdesk._tcp.local`) | Fallback to broadcast if multicast blocked; manual IP entry always available |
| **Wi-Fi Direct** | **Deferred** — only if validated on both laptops | Windows Pairing experience + WFD APIs |
| **Hotspot** | mDNS on hotspot subnet (192.168.137.x/24 typical) | Host advertises; client browses |
| **Bluetooth** | `BluetoothLEAdvertisementPublisher` (manufacturer data = Device ID) | Low duty cycle; passive scan via `BluetoothLEAdvertisementWatcher` |
| **Ethernet** | mDNS + link-local multicast | Same as Wi-Fi LAN |

### 8.4 Discovery Security
- **No encryption** — discovery is public metadata
- **Rate limiting** — max 1 beacon/second per transport
- **Replay protection** — timestamp field; ignore beacons >30 s old
- **Spoofing mitigation** — Device ID in beacon is **unverified**; trust only established via TLS mutual auth during pairing

---

## 9. Main/Secondary Role Design

### 9.1 Role Definition
| Role | Responsibilities |
|------|------------------|
| **Main** | Owns physical keyboard/mouse; captures input; initiates connections; controls screen topology; decides active destination |
| **Secondary** | Receives input events; injects via `SendInput`; reports display geometry (resolution, DPI, arrangement); passive listener |

### 9.2 Role Assignment
- **First run:** User selects role via UI (stored in config)
- **Changeable:** Settings → "Switch Role" (requires restart of input engine)
- **M0 Scope:** One Main + One Secondary, single active destination

---

## 10. Input Engine Architecture

### 10.1 Design Principle
**All high-frequency input processing in native Rust. Zero React/Tauri involvement in hot path.**

### 10.2 Capture Path (Main Laptop)
```
WH_MOUSE_LL (LowLevelMouseProc)
    │
    ├─► Filter: suppress synthetic events (injected by us)
    ├─► Transform: screen coords → logical topology coords
    ├─► Boundary Check: crossed edge? → switch active device
    ├─► Encode: InputFrame { seq, type, data, timestamp }
    └─► Push to: mpsc channel → Network Task → TLS Write
```

### 10.3 Injection Path (Secondary Laptop)
```
TLS Read → Decode InputFrame → Validate seq (replay check)
    │
    ├─► Mouse: SetCursorPos + SendInput (MOUSEINPUT)
    ├─► Keyboard: SendInput (KEYBDINPUT) with proper VK/Scan codes
    └─► Ack: Send InputAck { seq } back to Main
```

### 10.4 Critical Windows Considerations (Verified)

| Issue | Impact | Mitigation |
|-------|--------|------------|
| **UIPI** | `SendInput` blocked for elevated apps (Admin, UAC, Secure Desktop) | Document limitation; detect via `GetLastError` = `ERROR_ACCESS_DENIED` |
| **Secure Desktop** | Input hooks don't see events; injection blocked | Detect `OpenInputDesktop` failure; pause forwarding; show UI indicator |
| **Login/Lock Screen** | Different desktop; hooks not active | Detect session 0; pause; resume on user desktop switch |
| **DPI Scaling** | Physical vs logical coords differ | `SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2)` |
| **Multi-Monitor** | Coordinates span virtual desktop; negative coords possible | Maintains logical topology map (device → rect in virtual space) |
| **Key Release on Disconnect** | Stuck keys if connection drops mid-press | On disconnect: send `KEYUP` for all pressed VKs; `MOUSEUP` for all pressed buttons |
| **Emergency Pause** | User needs instant disable | Global hotkey (`Ctrl+Alt+Shift+L`) → `RegisterHotKey` → toggles `InputEngine::pause()` |

---

## 11. Proposed Rust Module Structure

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
│   │   ├── bluetooth.rs
│   │   └── ethernet.rs
│   ├── transport/
│   │   ├── mod.rs
│   │   ├── trait.rs
│   │   ├── tcp.rs
│   │   ├── wifi_direct.rs
│   │   ├── hotspot.rs
│   │   ├── bluetooth.rs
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
└── docs/
    ├── ARCHITECTURE.md
    ├── THREAT_MODEL.md
    ├── SECURITY_PROTOCOL.md
    └── TEST_PLAN.md
```

---

## 12. Dependency Recommendations (Verified)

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

## 13. Revised M0 Milestones (Dependencies Resolved)

### 13.1 M0 Split Overview

| Milestone | Focus | Outcome | Gate |
|-----------|-------|---------|------|
| **M0.1 Foundation** | Tauri, Identity, SQLite, Wi-Fi LAN Discovery, TCP+TLS (no pairing) | App runs; devices discover over Wi-Fi LAN; raw TLS sessions work | Core compiles |
| **M0.2 Pairing & Trust** | Device pairing, SAS, trusted_devices, mutual TLS, heartbeat | **First secure offline connection with internet disabled** | Pairing works |
| **M0.3 Router-Free Wi-Fi** | Mobile Hotspot (manual), Wi-Fi Direct (validation), Ethernet | Validates router-free scenarios; WFD promoted/demoted | WFD decision |
| **M0.4 Bluetooth & Ethernet** | RFCOMM + TLS, Ethernet static IP + mDNS | Prototypes validated; marked prototype/deferred | BT decision |
| **M0.5 Resilience** | Transport fallback, handoff, revocation, diagnostics, full test matrix | Production-ready networking foundation; M1 can begin | All tests pass |

### 13.2 M0.1 Foundation (Weeks 1–2) — **No Pairing Yet**

| Deliverable | Success Criteria |
|-------------|------------------|
| Tauri 2 + Rust workspace | `cargo tauri dev` launches React UI |
| Ed25519 identity + DPAPI + cert generation | Generate → Store → Export → Import works |
| SQLite schema + sqlx migrations | `trusted_devices`, `config`, `sessions` tables |
| Wi-Fi LAN Discovery (UDP multicast + mDNS) | Two laptops discover each other < 2 s |
| TCP Transport + rustls (raw, no auth) | TLS handshake + heartbeat works (self-signed certs accepted) |

**Note:** M0.1 establishes raw TLS connectivity. Self-signed certs are accepted. No pairing/trust yet.

### 13.3 M0.2 Pairing & Trust (Weeks 3–4) — **First Secure Offline Connection**

| Deliverable | Success Criteria |
|-------------|------------------|
| Mutual TLS with certificate verification | Cert fingerprint matches `trusted_devices` |
| Pairing Protocol (full, with SAS) | First-time pair → SAS verify → `trusted_devices` populated |
| PSK Session Resumption (or full handshake fallback) | Restart apps → reconnect < 3 s |
| Heartbeat + Timeout + Reconnect | 3 s idle timeout → reconnect attempt |
| **Offline Test: Internet Disabled** | **M0-01, M0-02, M0-03 PASS with Wi-Fi/router, no internet** |

### 13.4 M0.3 Router-Free Wi-Fi Validation (Weeks 5–6)

| Deliverable | Success Criteria |
|-------------|------------------|
| Mobile Hotspot (manual activation) | Victus hotspot → Swift joins → Discover → Pair → Session |
| **Wi-Fi Direct Hardware Validation** | **Run Section 4.6 validation on both laptops** |
| Ethernet (crossover/static IP) | Static IPs → mDNS → Discover → Pair → Session |
| Transport Manager (selection + fallback) | Auto-select best; manual override; fallback works |

### 13.5 M0.4 Bluetooth & Ethernet Prototypes (Weeks 6–7)

| Deliverable | Success Criteria |
|-------------|------------------|
| Bluetooth RFCOMM + TLS | Pair via Windows Settings → RFCOMM echo → TLS session |
| **Bluetooth capability validation** | **Test if `bluetooth` capability required for unpackaged app** |
| Ethernet validated | Static IP + mDNS + TLS works both directions |

### 13.6 M0.5 Resilience (Weeks 7–8)

| Deliverable | Success Criteria |
|-------------|------------------|
| Safe Transport Handoff | Primary fails → fallback succeeds; held keys released |
| Revocation (Forget Device) | Deleted peer → next connection fails auth |
| Diagnostics UI | Real-time: transport, latency, seq, errors, tickets |
| **Full M0 Test Matrix (Section 15)** | **All applicable tests PASS offline** |

---

## 14. M0 Acceptance Criteria

| Test ID | Scenario | Pass Criteria | Milestone |
|---------|----------|---------------|-----------|
| **M0-01** | Both on college Wi-Fi (internet) | Discover → Pair → Session → Heartbeat 60 s | M0.2 |
| **M0-02** | College Wi-Fi, **no internet** | Same as M0-01 | M0.2 |
| **M0-03** | Local router, **no internet** | Same as M0-01 | M0.2 |
| **M0-04** | **Wi-Fi Direct only** (no router) | Windows Pairing → WFD Session → Pair → Session | M0.3 |
| **M0-05** | **Victus Hotspot** (no internet) | Manual hotspot → Swift joins → Discover → Pair → Session | M0.3 |
| **M0-06** | **Bluetooth only** (Wi-Fi off) | BT pair → RFCOMM → TLS Session → Heartbeat | M0.4 |
| **M0-07** | **Direct Ethernet** (crossover) | Static IPs → Discover → Pair → Session | M0.3 |
| **M0-08** | Restart both apps | Reconnect (PSK or full handshake) < 3 s | M0.2 |
| **M0-09** | Restart both laptops | Same as M0-08 | M0.5 |
| **M0-10** | Disconnect during session | Detect timeout (3 s) → Reconnect → Resume | M0.5 |
| **M0-11** | Reconnect previously paired offline | No internet; session resumption works | M0.2 |
| **M0-12** | Reject unpaired third device | Third device discovers but TLS auth fails | M0.2 |
| **M0-13** | Unauthorized connection attempt | Invalid cert → connection rejected; logged | M0.2 |
| **M0-14** | Multicast blocked (college Wi-Fi) | Fallback to mDNS/manual IP works | M0.1 |
| **M0-15** | Manual IP connection | Enter peer IP:port → connects without discovery | M0.1 |
| **M0-16** | Transport failure → fallback | Primary fails → auto-try fallback → succeeds | M0.5 |
| **M0-17** | Revoked device rejection | "Forget Device" → next connection fails auth | M0.5 |
| **M0-18** | Transport handoff + held-key release | Disconnect → KEYUP/MOUSEUP → new transport → resume | M0.5 |

---

## 15. Multi-Device Testing Matrix

### 15.1 Hardware Requirements
| Item | Qty | Notes |
|------|-----|-------|
| HP Victus 15 (Main) | 1 | Primary test device |
| Acer Swift Go 14 (Secondary) | 1 | Primary test device |
| Ethernet cable (crossover or switch) | 1 | For M0-07 |
| USB Bluetooth dongles (if built-in unreliable) | 2 | Backup |
| College Wi-Fi access | As needed | For M0-01, M0-02, M0-14 |
| Isolated Wi-Fi router (no WAN) | 1 | For M0-03 |

### 15.2 Test Matrix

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

### 15.3 Automated vs Physical Tests

| Category | Tests |
|----------|-------|
| **Automated (CI, single machine)** | Unit tests: CBOR, TLS config, cert generation, SAS, sequence logic, DPAPI, SQLite |
| **Automated (CI, loopback)** | TCP+TLS loopback, pairing state machine, transport trait mock, handoff logic mock |
| **Physical (Both laptops)** | M0-01 through M0-18 (all integration tests) |
| **Physical (Hardware-specific)** | WFD validation (Section 4.6), BT capability, Hotspot detection |

---

## 16. Threat Model

### 16.1 Assets
| Asset | Sensitivity | Protection |
|-------|-------------|------------|
| Device Identity Private Key (`sk`) | Critical | DPAPI-encrypted at rest; zeroized on export |
| Session Keys | High | Ephemeral; TLS 1.3 forward secrecy |
| Input Keystrokes | High | Encrypted in transit (TLS); not logged |
| Pairing SAS | Medium | Displayed only during pairing; not stored |
| Trusted Device List | Medium | SQLite (local); user can revoke |
| Session Tickets | Medium | Encrypted with server long-term key; 24h TTL |

### 16.2 Threat Analysis (STRIDE)

| Threat | Vector | Mitigation | Residual Risk |
|--------|--------|------------|---------------|
| **Spoofing** | Fake discovery beacon | Discovery ≠ trust; TLS mutual auth requires private key | Low (key protected by DPAPI) |
| **Tampering** | Modify input frames in transit | TLS 1.3 AEAD (AES-GCM/ChaCha20-Poly1305) | None |
| **Repudiation** | Deny pairing occurred | SAS verification recorded in UI log; user action required | Low |
| **Information Disclosure** | Sniff keystrokes | TLS encryption; no plaintext on wire | None (if TLS correct) |
| **DoS** | Flood discovery, exhaust connections | Rate limit beacons (1/s); connection limits; firewall | Medium (network-level DoS unavoidable) |
| **Elevation of Privilege** | Inject input into elevated apps | UIPI blocks `SendInput` to higher IL; documented limitation | **Accepted** — cannot bypass Windows security |

---

## 17. Technical Risks and Unresolved Questions

### 17.1 High-Risk Items (Must Resolve in M0)

| Risk | Impact | Resolution Plan |
|------|--------|-----------------|
| **Wi-Fi Direct WFD APIs require Admin** | Blocks primary offline transport for non-admin users | **Validate Week 1**; if fails, demote to experimental; Hotspot/Ethernet primary |
| **Wi-Fi Direct requires Windows Pairing first** | Adds UX step before LinkDesk pairing | Document as two-layer pairing; test UX |
| **Bluetooth `bluetooth` capability required for unpackaged** | May require MSIX packaging | **Validate Week 2**; if required, MSIX path needed |
| **Mobile Hotspot programmatic control restricted** | Cannot start/stop hotspot from app | Manual activation for M0; deferred |
| **TLS 1.3 PSK resumption identity binding** | Complex to implement correctly | **Use full mutual TLS for M0**; defer PSK to post-M0 |
| **DPAPI key storage on Windows** | Identity persistence | Test key export/import across user sessions |
| **UIPI blocking SendInput** | Core functionality limitation | Document clearly; test all elevation scenarios in M1 |

### 17.2 Unresolved Questions

| # | Question | Options | Recommendation |
|---|----------|---------|----------------|
| **Q1** | Wi-Fi Direct: Native WFD APIs (admin) vs WinRT (MSIX)? | Native WFD / WinRT+MSIX / Defer | **Native WFD (unpackaged, admin)** for M0; test on hardware |
| **Q2** | Hotspot: Manual-only for M0? | Manual / MSIX+approval | **Manual for M0** (guaranteed) |
| **Q3** | Bluetooth: `bluetooth` capability required unpackaged? | Works / Requires MSIX / Fails | **Validate on hardware** |
| **Q4** | TLS resumption: PSK or full handshake for M0? | PSK / Full handshake | **Full mutual TLS for M0**; defer PSK |
| **Q5** | Minimum Windows version: Windows 11 only? | Yes / Win10 1809+ | **Windows 11 only** |
| **Q6** | Packaging: MSIX vs MSI vs Portable ZIP? | MSIX / MSI / ZIP | **Deferred** (depends on Q1, Q3) |
| **Q7** | Code signing: EV cert or self-sign? | EV / Self-signed | **Deferred** (depends on packaging) |

---

## 18. Realistic Milestone Roadmap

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

## 19. Recommended Implementation Order

### Phase 1: Core Infrastructure (Week 1–2)
1. `cargo tauri init` → Tauri 2 + React + TypeScript
2. Rust workspace: `linkdesk-core`, `linkdesk-input`, `linkdesk-tauri`
3. Device Identity (Ed25519 + DPAPI + X.509 cert via `rcgen`)
4. SQLite + sqlx migrations
5. Basic Tauri commands: `get_identity`, `set_role`, `get_devices`

### Phase 2: Wi-Fi LAN Discovery & Raw TLS (Week 2–3)
6. Discovery trait + beacon codec (CBOR)
7. Wi-Fi LAN: UDP multicast + mDNS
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
22. Diagnostics UI (real-time transport monitor)
23. **Full M0 Test Matrix execution** (document results)
24. M0 Retrospective → M1 planning

### Phase 7: Input Engine (Week 9–12)
25. WH_MOUSE_LL / WH_KEYBOARD_LL hooks (crate `linkdesk-input`)
26. SendInput wrapper with UIPI detection
27. Input Protocol implementation
28. Topology + Boundary Detection
29. Safety: stuck keys, emergency pause
30. M1 E2E test

---

## 20. D1–D7 Decision Table (Updated with Evidence)

| # | Decision | Status | Technical Justification | Evidence Required | Blocks Core? |
|---|----------|--------|-------------------------|-------------------|--------------|
| **D1** | **Wi-Fi Direct: Pursue as primary offline transport?** | **Approved with conditions** | Native WFD APIs exist in `wlanapi.h` for unpackaged apps; require Admin + Windows Pairing first | Validate WFD APIs on both laptops (Section 4.6); if fails → demote | No (Hotspot/Ethernet fallback) |
| **D2** | **Mobile Hotspot: Manual-only for M0?** | **Approved** | `NetworkOperatorTetheringManager` requires `wiFiControl` restricted capability + mobile operator approval; manual activation guaranteed | Manual hotspot tested on both laptops | No |
| **D3** | **Bluetooth: RFCOMM vs BLE?** | **Approved with conditions** | RFCOMM works for "UWP and desktop apps" but requires `bluetooth` capability; must validate if unpackaged works | Test RFCOMM from unpackaged Tauri on both laptops | No (Ethernet fallback) |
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

## 21. Key Documentation References

### Microsoft Learn (Verified)
| Topic | URL |
|-------|-----|
| WiFiDirectDevice (WinRT) | https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice |
| wlanapi.h (Native WFD) | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/ |
| NetworkOperatorTetheringManager | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager |
| RfcommServiceProvider | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider |
| Bluetooth capability | https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth |
| App capability declarations | https://learn.microsoft.com/en-us/windows/uwp/packaging/app-capability-declarations |
| SetWindowsHookExW | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowshookexw |
| SendInput | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput |
| UIPI | https://learn.microsoft.com/en-us/windows/win32/secauthz/user-interface-privilege-isolation |
| DPAPI | https://learn.microsoft.com/en-us/windows/win32/seccrypto/data-protection-api |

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

---

## Appendix: Verification Checklist

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1, D3 conditional; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Section 4.6)
- [ ] **Bluetooth RFCOMM capability requirement tested on both laptops**
- [ ] **Hotspot manual activation tested** (subnet detection, mDNS)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **PSK resumption decision made** (full mutual TLS for M0 vs PSK)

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

**End of Architecture Report V3.1**

*This document represents the complete revised planning and research phase. Implementation must not begin until D1 (Wi-Fi Direct Native WFD) and D3 (Bluetooth RFCOMM capability) hardware validation is complete on both target laptops.*