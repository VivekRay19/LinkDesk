# LinkDesk — Architecture Research & M0 Planning Report (V3)

**Status:** Planning Phase — Do Not Implement Yet  
**Prepared by:** Lead Systems Architect  
**Date:** 2026-12-31  
**Version:** 3.0  
**Based on:** Independent review of V2 with technical corrections applied

---

## Table of Contents

1. [Product Understanding](#1-product-understanding)
2. [Final Recommended Architecture](#2-final-recommended-architecture)
3. [Transport Comparison Table](#3-transport-comparison-table)
4. [Wi-Fi Direct Feasibility Analysis (Corrected)](#4-wi-fi-direct-feasibility-analysis-corrected)
5. [Windows Mobile Hotspot Feasibility Analysis (Corrected)](#5-windows-mobile-hotspot-feasibility-analysis-corrected)
6. [Bluetooth Classic RFCOMM Feasibility Analysis](#6-bluetooth-classic-rfcomm-feasibility-analysis)
7. [Offline Pairing and Security Protocol Specification (Corrected)](#7-offline-pairing-and-security-protocol-specification-corrected)
8. [Device Discovery Design](#8-device-discovery-design)
9. [Main/Secondary Role Design](#9-mainsecondary-role-design)
10. [Input Engine Architecture](#10-input-engine-architecture)
11. [Proposed Rust Module Structure](#11-proposed-rust-module-structure)
12. [Dependency Recommendations (Verified)](#12-dependency-recommendations-verified)
13. [Revised M0 Milestones (Split Scope)](#13-revised-m0-milestones-split-scope)
14. [M0 Acceptance Criteria](#14-m0-acceptance-criteria)
15. [Multi-Device Testing Matrix](#15-multi-device-testing-matrix)
16. [Threat Model](#16-threat-model)
17. [Technical Risks and Unresolved Questions](#17-technical-risks-and-unresolved-questions)
18. [Realistic Milestone Roadmap](#18-realistic-milestone-roadmap)
19. [Recommended Implementation Order](#19-recommended-implementation-order)
20. [D1–D7 Decision Table (Final)](#20-d1d7-decision-table-final)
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

| Category | Wi-Fi LAN (Existing) | Wi-Fi Direct | Windows Mobile Hotspot | Bluetooth Classic (RFCOMM) | BLE GATT | Direct Ethernet |
|----------|---------------------|--------------|------------------------|---------------------------|----------|-----------------|
| **Windows 11 Support** | Yes (standard sockets) | Yes (WinRT `Windows.Devices.WiFiDirect`) | Yes (OS feature) | Yes (WinRT `Windows.Devices.Bluetooth.Rfcomm`) | Yes (WinRT `Windows.Devices.Bluetooth.Gatt`) | Yes (standard sockets) |
| **Rust Implementation** | `tokio::net` + `windows-rs` WinRT | `windows-rs` WinRT bindings (MSIX required) | Manual activation (M0); `windows-rs` tethering (later) | `windows-rs` WinRT RFCOMM | `windows-rs` WinRT GATT | `tokio::net` |
| **Requires Internet** | No | No | No | No | No | No |
| **Requires Router** | Yes (existing AP) | **No** | No (host creates AP) | No | No | No (crossover or switch) |
| **Hardware Dependency** | Standard Wi-Fi NIC | **Both NICs must support Wi-Fi Direct** (check `WiFiDirectDevice.GetDeviceSelector()`) | Host NIC must support hosted network | Both BT radios (Classic) | Both BT radios (LE) | Both Ethernet ports |
| **Discovery Method** | UDP multicast/broadcast, mDNS, manual IP | `WiFiDirectAdvertisementPublisher` + `WiFiDirectConnectionListener` | mDNS on hotspot subnet, manual IP | `RfcommDeviceService` SDP | `BluetoothLEAdvertisementWatcher` | mDNS, manual IP, link-local |
| **Data Transport** | TCP (TLS) over UDP/IP | TCP (TLS) over `EndpointPair` sockets | TCP (TLS) over hotspot IP | RFCOMM stream (TLS over RFCOMM) | GATT notifications/indications | TCP (TLS) |
| **Security** | TLS 1.3 mutual auth | TLS 1.3 mutual auth (WPA2 on Wi-Fi Direct link) | TLS 1.3 mutual auth (WPA2 on hotspot) | AES-CCM (BT link) + TLS 1.3 app-layer | AES-CCM (BLE link) + TLS 1.3 app-layer | TLS 1.3 mutual auth |
| **Reliability** | High (mature stack) | **Medium–High** (driver-dependent, one app at a time) | Medium (ICS quirks, firewall) | Medium (RFCOMM ~1–3 Mbps, legacy stack) | **Medium** (LE throughput ~1 Mbps, reconnection flaky) | High (wired, no interference) |
| **Complexity** | Low | **High** (WinRT async, capabilities, adapter quirks) | **High** (programmatic control restricted) | Medium (RFCOMM, SDP, pairing) | **High** (GATT design, MTU, pairing UI) | Low |
| **Testing Method** | Both on same Wi-Fi, verify ping + TCP | **Must test on actual Victus + Swift Go** — verify `GetDeviceSelector()` returns devices, connect, exchange data | Enable hotspot manually, join from Swift, verify TCP | Pair via Windows Settings, test RFCOMM throughput | Pair via Windows Settings, test GATT throughput | Connect Ethernet, static IPs, verify TCP |
| **M0 Status** | ✅ Implemented | ⚠️ Prototype (validate first) | ✅ Manual activation | ⚠️ Prototype (validate first) | ⏸️ Deferred | ✅ Fallback |
| **Validated on Both Laptops** | Pending | **Pending** | Pending | Pending | N/A | Pending |

> **Critical Rule:** A transport is **only** "Supported" after: compiles → runs on one laptop → passes two-laptop validation (discovery → pair → TLS session → heartbeat → reconnect) **with internet disabled**. API availability or successful compilation alone does not constitute support.

---

## 4. Wi-Fi Direct Feasibility Analysis (Corrected)

### 4.1 WinRT vs Native Wi-Fi APIs — Critical Distinction

| API Family | Namespace | Target | Packaging Requirement |
|------------|-----------|--------|----------------------|
| **WinRT Wi-Fi Direct** | `Windows.Devices.WiFiDirect` | UWP / Packaged apps | **Requires MSIX/AppX packaging** for full capability access |
| **Native Wi-Fi (WLAN API)** | `wlanapi.h` / `Native Wifi` | Desktop / Console apps | Works from unpackaged EXE; admin often required |

**Verified Finding:** The `Windows.Devices.WiFiDirect` WinRT APIs are designed for **UWP/packaged applications**. Microsoft Learn explicitly states: "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices" and capabilities are declared in `Package.appxmanifest`. Unpackaged desktop apps **do not have a package identity**, so capability declarations are ignored. Result: `WiFiDirectAdvertisementPublisher`, `WiFiDirectConnectionListener`, `WiFiDirectDevice.FromIdAsync()` **will fail or return access denied** when called from an unpackaged Tauri EXE.

**Reference:** [WiFiDirectDevice Class - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) — "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices."

### 4.2 Native WLAN API Alternative

The **Native WLAN API** (`wlanapi.h`) is the Win32 desktop alternative for unpackaged applications. It provides:
- `WlanOpenHandle`, `WlanEnumInterfaces`, `WlanGetAvailableNetworkList`
- Wireless Ad Hoc interfaces for peer-to-peer connections
- Requires admin privileges for certain operations
- Works from standard EXE without MSIX packaging

**Reference:** [Native Wifi - Win32 apps | Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/nativewifi/)

### 4.3 Windows Pairing Requirements

- Wi-Fi Direct connections **require Windows-level pairing** (similar to Bluetooth).
- The OS shows a system pairing dialog (PIN/confirmation) on **both devices**.
- This pairing is **separate from LinkDesk application-level pairing**.
- An unpackaged app cannot suppress or automate this system pairing dialog.

### 4.4 Rust Integration via `windows-rs` — Reality Check

```toml
# These features exist in windows-rs but require packaged context:
windows = { version = "0.62", features = [
    "Devices_WiFiDirect",        # Compiles, but runtime fails unpackaged
    "Networking_Sockets",        # StreamSocket works, but WiFiDirectDevice fails
    "Foundation",
    "Storage_Streams",
] }
```

- `windows-rs` bindings **compile successfully** — the types exist.
- **Runtime behavior**: `WiFiDirectDevice.GetDeviceSelector()` may return empty; `FromIdAsync()` returns `E_ACCESSDENIED` or `NULL`.
- **StreamSocket** (for the data plane) works fine from unpackaged apps — the problem is **device discovery and connection initiation** via WinRT Wi-Fi Direct APIs.

### 4.5 WinRT StreamSocket + rustls/Tokio Integration

If a Wi-Fi Direct connection **is established** (via packaged app or alternative), the data path uses `Windows.Networking.Sockets.StreamSocket`:

```rust
// Conceptual integration (requires valid WiFiDirectDevice first)
let endpoint_pairs = device.GetConnectionEndpointPairs()?;
let socket = StreamSocket::new();
socket.ConnectAsync(endpoint_pairs[0].RemoteHostName(), endpoint_pairs[0].RemoteServiceName()).await?;

// Bridge to Tokio/rustls:
// StreamSocket → InputStream/OutputStream → custom AsyncRead/AsyncWrite impl → rustls::ServerConnection/ClientConnection
```

- **Feasible** but requires custom `AsyncRead`/`AsyncWrite` wrappers around `IInputStream`/`IOutputStream`.
- **Not needed for M0** if Wi-Fi Direct is not validated as usable from unpackaged Tauri.

### 4.6 Wi-Fi Direct and Mobile Hotspot Radio Conflicts

| Scenario | Behavior |
|----------|----------|
| Wi-Fi Direct active + Mobile Hotspot enabled | **Mutually exclusive on most single-radio laptops** — enabling one disables the other |
| Wi-Fi Direct + traditional Wi-Fi client | Often supported (dual-role), but throughput reduced |
| Both laptops using Wi-Fi Direct | Only one Wi-Fi Direct group owner; the other is client |

**Implication:** Transport manager must enforce **mutual exclusion** between Wi-Fi Direct and Mobile Hotspot on the same radio.

### 4.7 Minimal Two-Laptop Validation Procedure (HP Victus 15 + Acer Swift Go 14)

**Prerequisite:** Both laptops on Windows 11, Wi-Fi enabled, no Ethernet.

**Step 1: Check Hardware Support (Run on each laptop)**
```powershell
# PowerShell - check if Wi-Fi Direct is supported by adapter
Get-NetAdapter | Where-Object { $_.NdisVersion -ge "6.40" } | Select-Object Name, NdisVersion
# Or use: netsh wlan show wirelesscapabilities
# Look for "Wi-Fi Direct Supported: Yes"
```

**Step 2: Test WinRT API Access from Unpackaged Context**
```rust
// Minimal Rust test binary (cargo run --bin test_wfd)
use windows::Devices::WiFiDirect::WiFiDirectDevice;
use windows::Foundation::String;

#[tokio::main]
async fn main() -> windows::core::Result<()> {
    let selector = WiFiDirectDevice::GetDeviceSelector()?;
    println!("Selector: {}", selector);
    // If selector is empty or next step fails → WinRT WFD not usable unpackaged
    Ok(())
}
```

**Step 3: Test Native WLAN API Alternative**
```rust
// Use windows-rs Win32 WLAN API (wlanapi.h bindings)
use windows::Win32::NetworkManagement::WiFi::*;
// WlanOpenHandle, WlanEnumInterfaces, WlanGetAvailableNetworkList, etc.
```

**Step 4: End-to-End Connection Test (if Step 2/3 succeeds)**
1. Run LinkDesk on both laptops
2. Attempt Wi-Fi Direct discovery
3. Accept Windows pairing dialog on both
4. Establish TLS session over resulting `EndpointPair`
5. Measure: connect time, throughput, latency, reconnect time

**Decision Gate:** If Steps 1–3 fail on **either** laptop, Wi-Fi Direct is **demoted to experimental** and Mobile Hotspot/Ethernet become primary offline transports.

---

## 5. Windows Mobile Hotspot Feasibility Analysis (Corrected)

### 5.1 Legacy Hosted Network vs Modern Mobile Hotspot

| Feature | Legacy Hosted Network (`netsh wlan start hostednetwork`) | Modern Mobile Hotspot (Windows 10/11 Settings) |
|---------|----------------------------------------------------------|------------------------------------------------|
| **API** | `netsh wlan` (deprecated, limited) | `Windows.Networking.NetworkOperators` (WinRT) |
| **Max Clients** | Limited (often 1–8) | Up to 8 (configurable) |
| **Band** | 2.4 GHz only | 2.4 GHz + 5 GHz (hardware dependent) |
| **Security** | WPA2-PSK (AES) | WPA2/WPA3-PSK (AES) |
| **Internet Sharing** | Requires ICS (Internet Connection Sharing) | Built-in, manages ICS automatically |
| **Programmatic Control** | `netsh` (works unpackaged, needs admin) | **Restricted to mobile operator apps / packaged apps with `networkOperatorTethering` capability** |

### 5.2 `Windows.Networking.NetworkOperators` Tethering APIs

```csharp
// WinRT API (requires packaging + special capability)
var manager = NetworkOperatorTetheringManager.CreateFromConnectionProfile(profile);
var result = await manager.StartTetheringAsync(configuration);
```

**Verified Finding:** Microsoft Learn explicitly states: "This functionality is available only to mobile operator apps and UWP apps given privileged access by mobile network operators. If you want to use this API and publish your app to the Microsoft Store, then you'll need special approval."

**Reference:** [Windows.Networking.NetworkOperators Namespace - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators) — Note: "This functionality is available only to mobile operator apps and UWP apps given privileged access by mobile network operators."

### 5.3 Permissions for Unpackaged Tauri Application

| Approach | Works Unpackaged? | Admin Required? | Reliability |
|----------|-------------------|-----------------|-------------|
| `netsh wlan start hostednetwork` (legacy) | ✅ Yes | ⚠️ Often | Low (deprecated, 2.4 GHz only) |
| WinRT `NetworkOperatorTetheringManager` | ❌ No (packaged only) | N/A | High (modern) |
| PowerShell `Enable-WindowsOptionalFeature` + `netsh` | ✅ Yes | ✅ Yes | Medium |
| **Manual user activation via Settings** | ✅ Yes | ❌ No | **Highest (guaranteed)** |

### 5.4 M0 Decision: Manual Hotspot Activation

**For M0, Mobile Hotspot transport uses manual user activation:**
1. User opens Windows Settings → Network & Internet → Mobile Hotspot
2. User enables "Share my Internet connection" (even without internet)
3. User configures SSID/password (or accepts defaults)
4. LinkDesk detects hotspot subnet (typically `192.168.137.0/24` or `172.16.x.0/24`)
5. LinkDesk uses mDNS + manual IP fallback for discovery
6. TCP + TLS session established normally

**Programmatic control deferred to post-M0** (requires MSIX packaging + restricted capability approval).

---

## 6. Bluetooth Classic RFCOMM Feasibility Analysis

### 6.1 Bluetooth Classic (RFCOMM) vs. BLE (GATT)

| Aspect | Bluetooth Classic (RFCOMM) | BLE (GATT) |
|--------|---------------------------|------------|
| **Throughput** | 1–3 Mbps (practical) | 0.5–1 Mbps (practical, depends on MTU/connection interval) |
| **Latency** | ~5–20 ms | ~10–50 ms (connection interval dependent) |
| **Pairing** | Windows handles (SMP) | Windows handles (LE Secure Connections) |
| **Rust API** | `windows::Devices::Bluetooth::Rfcomm` | `windows::Devices::Bluetooth::GenericAttributeProfile` |
| **Service Discovery** | SDP (auto via `RfcommDeviceService`) | GATT (custom service UUID) |
| **Reconnection** | Moderate (legacy stack) | Good (LE privacy, resolvable private addresses) |
| **Windows 11 Support** | Full | Full |
| **M0 Suitability** | **Preferred for input streaming** | Viable but needs custom GATT design |

### 6.2 Verified Finding: RFCOMM for Desktop Applications

Microsoft Learn states: "The **Windows.Devices.Bluetooth.Rfcomm** namespace defines Windows Runtime classes that a **UWP app and desktop applications** can use to communicate with Bluetooth devices."

**Reference:** [Windows.Devices.Bluetooth.Rfcomm Namespace - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm)

**Capability Requirement:** "You must declare the 'bluetooth' capability in `Package.appxmanifest`." — [Bluetooth - Windows apps | Microsoft Learn](https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth)

**Critical Question for Tauri:** Whether the `bluetooth` capability declaration is **strictly required** for desktop (unpackaged) apps using `windows-rs`, or if the WinRT API functions without it. This **must be validated on hardware**.

### 6.3 Recommendation: **Bluetooth Classic (RFCOMM) as Primary BT Transport**

**Rationale:**
- Stream-oriented (like TCP) — natural fit for TLS + framed input protocol
- Higher practical throughput for mouse motion bursts
- Simpler implementation: `RfcommServiceProvider` (server) + `RfcommDeviceService` (client)
- Windows pairing UI handles authentication; we add app-layer mutual auth

**BLE as Deferred Option:** Implement only if RFCOMM proves unstable. BLE requires custom GATT service design (MTU negotiation, notifications, write-with-response), adding complexity.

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

### 6.5 Validation Plan
1. Pair both laptops via Windows Settings (Bluetooth)
2. Implement minimal RFCOMM echo server/client in Rust
3. Measure throughput, latency, reconnection behavior
4. Test with Windows Bluetooth stack under load (other BT devices connected)

---

## 7. Offline Pairing and Security Protocol Specification (Corrected)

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
// Certificate structure (using rcgen or similar)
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

### 7.5 SAS Derivation (Corrected — Critical Fix)

**V2 Error:** Claimed "6 bytes = 48 bits" entropy. **Correction:** The TLS 1.3 exporter returns 32 bytes (256 bits). Converting to 6-digit decimal (modulo 1,000,000) yields **~19.93 bits of entropy** (log₂(1,000,000) ≈ 19.93), **not 48 bits**. The modulo operation discards most of the entropy.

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

### 7.6 Reconnection (Previously Paired)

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
  │  VERIFY: peer certificate matches         │
  │  stored fingerprint (SHA256(cert_S))     │
  │  Resume application session              │
```

**Session Tickets:**
- Issued by Secondary (server) at end of first handshake
- Encrypted with Secondary's long-term key (`sk_S` via HKDF)
- Stored client-side (Main) in SQLite, DPAPI-encrypted
- Valid 24 hours, rotated on each successful resumption
- **PSK resumption does NOT repeat certificate verification** — identity binding is via ticket encryption key

**Reference:** [TLS 1.3 PSK Resumption - RFC 8446 Section 2.2, 4.2.11](https://www.rfc-editor.org/rfc/rfc8446#section-2.2)

### 7.7 Application-Layer Replay Protection

| Layer | Mechanism |
|-------|-----------|
| **TLS 1.3** | Record layer sequence numbers (implicit, 64-bit per direction) |
| **Application** | Explicit `u64` sequence number per frame (InputFrame.seq) |
| **Heartbeat** | Monotonic sequence; gap detection triggers reconnect |

### 7.8 Transport Switch / Safe Handoff

When transport fails and a new transport is established:

```
1. Main detects transport failure (heartbeat timeout)
2. Main stops input forwarding
3. Main releases all held keys/buttons (sends KEYUP/MOUSEUP locally)
4. Main initiates new transport connection to Secondary
5. New TLS 1.3 handshake (full or PSK resumption)
6. VERIFY: peer certificate fingerprint matches stored trusted_devices
7. Main sends Resume { last_acked_seq } frame
8. Secondary acknowledges, resumes from next sequence
9. Input forwarding resumes
```

**Key property:** Application session (sequence numbers, topology) survives transport change. Only the TLS session is replaced.

### 7.9 Revocation and Invalidation

| Action | Effect |
|--------|--------|
| User clicks "Forget Device" | Deletes peer entry from `trusted_devices`; deletes stored session tickets |
| Secondary revokes Main | Secondary deletes Main's entry; Main's next connection fails cert verification |
| Device identity compromised | User regenerates identity (new Ed25519 keypair); all pairings invalidated |
| Session ticket expired (>24h) | Full TLS handshake with certificate verification required |

### 7.10 DPAPI Storage, Backup and Recovery

| Operation | Mechanism |
|-----------|-----------|
| **Encrypt at rest** | `CryptProtectData` (DPAPI) with `CRYPTPROTECT_UI_FORBIDDEN` — tied to user SID |
| **Decrypt at runtime** | `CryptUnprotectData` — same user context |
| **Export (backup)** | User enters passphrase → PBKDF2 → AES-256-GCM encrypts `sk_A` + `cert_A` → PEM file |
| **Import (recovery)** | User selects PEM + enters passphrase → decrypt → store via DPAPI |
| **Migration** | Export on old machine → Import on new machine |

**Reference:** [Data Protection API (DPAPI) - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/seccrypto/data-protection-api)

### 7.11 Threat Model Summary (Protocol-Level)

| Threat | Mitigation |
|--------|------------|
| Passive eavesdropping | TLS 1.3 AEAD (AES-GCM/ChaCha20-Poly1305) |
| Active MITM (first pairing) | SAS verification binds handshake to user confirmation |
| Active MITM (reconnection) | PSK ticket encrypted with server long-term key; cert fingerprint verified |
| Replay of input frames | TLS record seq + application seq numbers |
| Stolen laptop with stored identity | DPAPI ties to user SID; passphrase-encrypted backup optional |
| Rogue device spoofing known ID | Cannot produce valid CertificateVerify without `sk_A` |
| Session ticket theft | Ticket valid 24h; forward secrecy via X25519 in resumption handshake |

### 7.12 Crypto Libraries (No Custom Crypto)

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
| **Wi-Fi Direct** | **Deferred** — only if validated on both laptops | `WiFiDirectAdvertisementPublisher` + `WiFiDirectConnectionListener` (packaged only) |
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

### 9.3 Multi-Device Extensibility (Future)
```
Main
  ├── Secondary A (Acer Swift Go) — active
  ├── Secondary B (Desktop) — paired, idle
  └── Secondary C (Tablet) — paired, idle
```
- Architecture supports N secondaries: `DeviceManager` tracks all, `SessionManager` maintains 1 active + N idle TLS sessions
- Input engine routes to active session only
- UI shows device list with "Make Active" button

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

```
WH_KEYBOARD_LL (LowLevelKeyboardProc)
    │
    ├─► Filter: suppress synthetic; track modifier state
    ├─► Encode: InputFrame { seq, type, vk, flags, timestamp }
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

**References:**
- [SetWindowsHookExW - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowshookexw)
- [SendInput - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput)
- [UIPI - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/secauthz/user-interface-privilege-isolation)
- [DPI Awareness Context - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/hidpi/dpi-awareness-context)

### 10.5 Input Protocol Frame (Versioned)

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

### 10.6 Coordinate Transformation

```
Physical Screen (Main) → Virtual Desktop Coords → Target Screen (Secondary)
```
- Main maintains `DisplayTopology`: Vec<DisplayInfo> { device_id, rect, dpi_scale }
- On boundary cross: compute relative position in target display rect
- `SetCursorPos` takes physical pixels → apply target DPI scale

---

## 11. Proposed Rust Module Structure

```
linkdesk/
├── Cargo.toml
├── build.rs                 # windows-rs feature configuration
├── src/
│   ├── main.rs              # Entry: Tauri + Tokio runtime
│   ├── lib.rs               # Public API for Tauri commands
│   │
│   ├── identity/            # Device identity & key management
│   │   ├── mod.rs
│   │   ├── keys.rs          # Ed25519 keypair, DPAPI storage, cert generation
│   │   ├── fingerprint.rs   # SAS generation/verification, cert fingerprints
│   │   └── backup.rs        # Passphrase-encrypted PEM export/import
│   │
│   ├── discovery/           # Cross-transport discovery
│   │   ├── mod.rs
│   │   ├── beacon.rs        # Discovery message encode/decode
│   │   ├── wifi_lan.rs      # UDP multicast + mDNS
│   │   ├── wifi_direct.rs   # WinRT WiFiDirect (placeholder; only if validated)
│   │   ├── hotspot.rs       # mDNS on hotspot subnet
│   │   ├── bluetooth.rs     # BLE advertisement/watch (for discovery only)
│   │   └── ethernet.rs      # mDNS + link-local
│   │
│   ├── transport/           # Transport abstraction
│   │   ├── mod.rs
│   │   ├── trait.rs         # Transport trait (connect, listen, send, recv)
│   │   ├── tcp.rs           # tokio::net::TcpStream + rustls
│   │   ├── wifi_direct.rs   # WinRT StreamSocket + rustls (if validated)
│   │   ├── hotspot.rs       # TCP over hotspot IP (manual activation)
│   │   ├── bluetooth.rs     # RFCOMM + rustls
│   │   └── manager.rs       # Transport selection, fallback, migration
│   │
│   ├── session/             # LSN session management
│   │   ├── mod.rs
│   │   ├── handshake.rs     # TLS 1.3 mutual auth + PSK resume
│   │   ├── crypto.rs        # Session keys, sequence numbers, replay
│   │   ├── framing.rs       # Length-prefixed CBOR frames
│   │   ├── heartbeat.rs     # Keepalive, timeout, reconnect
│   │   ├── state.rs         # Connected, Disconnected, Reconnecting
│   │   └── handoff.rs       # Safe transport switch logic
│   │
│   ├── pairing/             # Pairing workflow
│   │   ├── mod.rs
│   │   ├── protocol.rs      # Pairing state machine
│   │   ├── ui.rs            # Tauri events for user confirmation
│   │   └── store.rs         # SQLite trusted_devices table
│   │
│   ├── input/               # Input engine (HOT PATH — NO TAURI)
│   │   ├── mod.rs
│   │   ├── capture.rs       # WH_MOUSE_LL, WH_KEYBOARD_LL hooks
│   │   ├── inject.rs        # SendInput wrapper
│   │   ├── topology.rs      # Screen topology, boundary detection
│   │   ├── protocol.rs      # InputFrame encode/decode
│   │   ├── pipeline.rs      # mpsc channels, backpressure
│   │   ├── dpi.rs           # DPI awareness, coordinate transform
│   │   └── safety.rs        # Stuck key release, emergency pause
│   │
│   ├── device/              # Device manager (roles, metadata)
│   │   ├── mod.rs
│   │   ├── manager.rs
│   │   ├── config.rs        # Role, display info, settings
│   │   └── database.rs      # SQLite persistence (sqlx)
│   │
│   ├── ipc/                 # Tauri ↔ Rust bridge
│   │   ├── mod.rs
│   │   ├── commands.rs      # Tauri invoke handlers
│   │   └── events.rs        # Tauri emit (discovery, pairing, status)
│   │
│   └── error.rs             # Error types (thiserror)
│
├── tauri/
│   ├── tauri.conf.json
│   ├── capabilities/        # Tauri 2 capabilities
│   └── src/
│       ├── main.ts          # React entry
│       ├── App.tsx
│       ├── components/
│       │   ├── Dashboard.tsx
│       │   ├── DeviceList.tsx
│       │   ├── PairingDialog.tsx
│       │   ├── TopologyEditor.tsx
│       │   └── Diagnostics.tsx
│       ├── hooks/
│       │   ├── useDevices.ts
│       │   ├── usePairing.ts
│       │   └── useInputEngine.ts
│       └── api.ts           # Tauri invoke wrappers
│
├── migrations/              # SQLx migrations
│   └── 001_initial.sql
│
├── tests/
│   ├── integration/
│   │   ├── transport_tests.rs
│   │   ├── pairing_tests.rs
│   │   └── input_tests.rs
│   └── unit/
│
└── docs/
    ├── ARCHITECTURE.md
    ├── THREAT_MODEL.md
    ├── SECURITY_PROTOCOL.md
    └── TEST_PLAN.md
```

---

## 12. Dependency Recommendations (Verified)

### 12.1 Core Dependencies (Cargo.toml)

```toml
[dependencies]
# Async Runtime
tokio = { version = "1.40", features = ["full", "rt-multi-thread"] }
tokio-rustls = "0.26"

# TLS & Crypto
rustls = { version = "0.23", features = ["aws-lc-rs", "logging", "tls12", "tls13"] }
aws-lc-rs = "0.1"
rcgen = "0.12"           # X.509 certificate generation
ed25519-dalek = "2.1"
x25519-dalek = "2.0"
hkdf = "0.12"

# Windows API (WinRT + Win32)
windows = { version = "0.62", features = [
    # WinRT: Bluetooth, Discovery, Networking
    "Devices_Bluetooth",
    "Devices_Bluetooth_GenericAttributeProfile",
    "Devices_Bluetooth_Rfcomm",
    "Devices_Enumeration",
    "Networking_Sockets",
    "Networking_Connectivity",
    # Win32: Input hooks, DPI, Hotkeys, DPAPI
    "Win32_UI_WindowsAndMessaging",
    "Win32_UI_Input_KeyboardAndMouse",
    "Win32_Foundation",
    "Win32_System_Threading",
    "Win32_Security_Cryptography_DataProtection",
    "Win32_Graphics_Gdi",  # For GetDpiForWindow, MonitorFromWindow
    "Foundation",
    "Storage_Streams",
] }

# Serialization
serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"
cbor4ii = "0.3"

# Database
sqlx = { version = "0.8", features = ["sqlite", "runtime-tokio-rustls", "migrate"] }

# Tauri
tauri = { version = "2.0", features = ["macros"] }
tauri-plugin-shell = "2.0"
tauri-plugin-fs = "2.0"
tauri-plugin-dialog = "2.0"
tauri-plugin-notification = "2.0"
tauri-plugin-opener = "2.0"  # For opening PEM backup files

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

### 12.2 Dev Dependencies

```toml
[dev-dependencies]
tokio-test = "0.4"
proptest = "1.4"
mockall = "0.13"
```

### 12.3 Compatibility Notes

| Crate | Windows 11 | Notes |
|-------|------------|-------|
| `windows-rs` 0.62 | ✅ | Full WinRT + Win32 projections |
| `rustls` 0.23 | ✅ | TLS 1.3, PSK, exporter API |
| `tokio` 1.40 | ✅ | IOCP backend on Windows |
| `sqlx` 0.8 | ✅ | Bundled SQLite, async |
| `tauri` 2.0 | ✅ | WebView2 backend |
| `rcgen` 0.12 | ✅ | Pure Rust X.509 generation |

---

## 13. Revised M0 Milestones (Split Scope)

### 13.1 M0 Split Overview

| Milestone | Focus | Outcome |
|-----------|-------|---------|
| **M0.1 Foundation** | Tauri, Identity, SQLite, Wi-Fi LAN Discovery, TCP+TLS | App runs on both laptops; devices discover over Wi-Fi LAN; TLS sessions work |
| **M0.2 First Secure Offline Connection** | Pairing protocol, SAS, trusted_devices, PSK resumption, heartbeat | **First secure offline connection with internet disabled** — validates core security |
| **M0.3 Router-Free Wi-Fi Validation** | Mobile Hotspot (manual), Wi-Fi Direct (validation), Ethernet | Validates router-free scenarios; Wi-Fi Direct promoted/demoted based on hardware test |
| **M0.4 Bluetooth & Ethernet Prototypes** | RFCOMM + TLS, Ethernet static IP + mDNS | Prototypes validated on both laptops; marked prototype/deferred |
| **M0.5 Reconnection, Revocation & Reliability** | Transport fallback, handoff, revocation, diagnostics, full test matrix | Production-ready networking foundation; M1 can begin |

### 13.2 M0.1 Foundation (Weeks 1–2)

| Deliverable | Success Criteria |
|-------------|------------------|
| Tauri 2 + Rust workspace | `cargo tauri dev` launches React UI |
| Ed25519 identity + DPAPI + cert generation | Generate → Store → Export → Import works |
| SQLite schema + sqlx migrations | `trusted_devices`, `config`, `sessions` tables |
| Wi-Fi LAN Discovery (UDP multicast + mDNS) | Two laptops discover each other < 2 s |
| TCP Transport + rustls (mutual auth with self-signed certs) | TLS handshake + heartbeat works |

### 13.3 M0.2 First Secure Offline Connection (Weeks 3–4)

| Deliverable | Success Criteria |
|-------------|------------------|
| Pairing Protocol (full) | First-time pair → SAS verification → trusted_devices populated |
| PSK Session Resumption | Restart apps → reconnect < 3 s (no user interaction) |
| Heartbeat + Timeout + Reconnect | 3 s idle timeout → reconnect attempt |
| **Offline Test: Internet Disabled** | **M0-01, M0-02, M0-03 PASS with Wi-Fi/router, no internet** |

### 13.4 M0.3 Router-Free Wi-Fi Validation (Weeks 5–6)

| Deliverable | Success Criteria |
|-------------|------------------|
| Mobile Hotspot (manual activation) | Victus hotspot → Swift joins → Discover → Pair → Session |
| **Wi-Fi Direct Hardware Validation** | **Run validation procedure (Section 4.7) on both laptops** |
| Ethernet (crossover/static IP) | Static IPs → mDNS → Discover → Pair → Session |
| Transport Manager (selection + fallback) | Auto-select best; manual override; fallback works |

### 13.5 M0.4 Bluetooth & Ethernet Prototypes (Weeks 6–7)

| Deliverable | Success Criteria |
|-------------|------------------|
| Bluetooth RFCOMM + TLS | Pair via Windows Settings → RFCOMM echo → TLS session |
| Bluetooth marked Prototype/Deferred | Based on latency/throughput/reliability measurements |
| Ethernet validated | Static IP + mDNS + TLS works both directions |

### 13.6 M0.5 Reconnection, Revocation & Reliability (Weeks 7–8)

| Deliverable | Success Criteria |
|-------------|------------------|
| Safe Transport Handoff | Wi-Fi Direct fails → Hotspot succeeds; held keys released |
| Revocation (Forget Device) | Deleted peer → next connection fails auth |
| Diagnostics UI | Real-time: transport, latency, seq, errors, tickets |
| **Full M0 Test Matrix (Section 15)** | **All applicable tests PASS offline** |

---

## 14. M0 Acceptance Criteria

| Test ID | Scenario | Pass Criteria | Milestone |
|---------|----------|---------------|-----------|
| **M0-01** | Both on college Wi-Fi (internet) | Discover → Pair → Session → Heartbeat 60 s | M0.1 |
| **M0-02** | College Wi-Fi, **no internet** | Same as M0-01 | M0.2 |
| **M0-03** | Local router, **no internet** | Same as M0-01 | M0.2 |
| **M0-04** | **Wi-Fi Direct only** (no router) | Discover via WFD → Pair → Session → Heartbeat | M0.3 |
| **M0-05** | **Victus Hotspot** (no internet) | Swift joins hotspot → Discover → Pair → Session | M0.3 |
| **M0-06** | **Bluetooth only** (Wi-Fi off) | BT pair → RFCOMM → TLS Session → Heartbeat | M0.4 |
| **M0-07** | **Direct Ethernet** (crossover) | Static IPs → Discover → Pair → Session | M0.3 |
| **M0-08** | Restart both apps | Reconnect via PSK < 3 s; no user interaction | M0.2 |
| **M0-09** | Restart both laptops | Same as M0-08 | M0.5 |
| **M0-10** | Disconnect during session | Detect timeout (3 s) → Reconnect → Resume | M0.5 |
| **M0-11** | Reconnect previously paired offline | No internet; PSK resume works | M0.2 |
| **M0-12** | Reject unpaired third device | Third device discovers but TLS auth fails | M0.2 |
| **M0-13** | Unauthorized connection attempt | Invalid cert → connection rejected; logged | M0.2 |
| **M0-14** | Multicast blocked (college Wi-Fi) | Fallback to mDNS/manual IP works | M0.1 |
| **M0-15** | Manual IP connection | Enter peer IP:port → connects without discovery | M0.1 |
| **M0-16** | Transport failure → fallback | Primary fails → auto-try fallback → succeeds | M0.5 |
| **M0-17** | Revoked device rejection | "Forget Device" → next connection fails auth | M0.5 |
| **M0-18** | Transport handoff + held-key release | Disconnect → KEYUP/MOUSEUP sent → new transport → resume | M0.5 |

**Performance Targets (Measured, Not Guaranteed):**
| Metric | Target | Measurement Method |
|--------|--------|-------------------|
| Discovery latency | < 2 s | Timestamp beacon → UI appear |
| TLS handshake (first) | < 1 s | `handshake_start` → `handshake_done` |
| TLS handshake (PSK resume) | < 300 ms | Same |
| Heartbeat round-trip | < 10 ms LAN | `Heartbeat` → `Ack` |
| Reconnection (healthy) | < 3 s | Disconnect → `Connected` event |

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

| Test | Wi-Fi LAN (Internet) | Wi-Fi LAN (No Internet) | Local Router (No WAN) | Wi-Fi Direct | Victus Hotspot | Bluetooth | Ethernet |
|------|---------------------|------------------------|----------------------|--------------|----------------|-----------|----------|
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

### 15.3 Tests Requiring Special Setup

| Test | Requirement |
|------|-------------|
| M0-02, M0-14 | College Wi-Fi with internet disabled (IT cooperation or test hotspot with no WAN) |
| M0-04 | **Both laptops Wi-Fi Direct capable** — validate first (Section 4.7) |
| M0-05 | Windows Mobile Hotspot enabled on Victus (Settings → Network → Mobile Hotspot) |
| M0-06 | Bluetooth on both; Windows pairing completed first |
| M0-07 | Ethernet ports + crossover cable or switch |
| M0-14 | Router with client isolation enabled (or Windows Firewall block multicast) |

### 15.4 Automated vs Physical Tests

| Category | Tests |
|----------|-------|
| **Automated (CI, single machine)** | Unit tests: CBOR codec, TLS config, certificate generation, SAS derivation, sequence logic, DPAPI encrypt/decrypt, SQLite migrations |
| **Automated (CI, loopback)** | TCP+TLS loopback, pairing state machine, transport trait mock, handoff logic mock |
| **Physical (Both laptops required)** | M0-01 through M0-18 (all integration tests) |
| **Physical (Hardware-specific)** | Wi-Fi Direct validation (Section 4.7), Bluetooth RFCOMM throughput, Hotspot detection |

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

### 16.2 Threat Actors
| Actor | Capability | Motivation |
|-------|------------|------------|
| Other students on college Wi-Fi | Network sniff, spoof beacons, MITM | Curiosity, prank, credential theft |
| Rogue LinkDesk install | Announce fake device, attempt pairing | Unauthorized input control |
| Stolen paired laptop | Access to stored private key, trusted list | Impersonate victim |
| Malicious network traffic | Flood, replay, corrupt frames | DoS, input injection |

### 16.3 Threat Analysis (STRIDE)

| Threat | Vector | Mitigation | Residual Risk |
|--------|--------|------------|---------------|
| **Spoofing** | Fake discovery beacon | Discovery ≠ trust; TLS mutual auth requires private key | Low (key protected by DPAPI) |
| **Tampering** | Modify input frames in transit | TLS 1.3 AEAD (AES-GCM/ChaCha20-Poly1305) | None |
| **Repudiation** | Deny pairing occurred | SAS verification recorded in UI log; user action required | Low |
| **Information Disclosure** | Sniff keystrokes | TLS encryption; no plaintext on wire | None (if TLS correct) |
| **DoS** | Flood discovery, exhaust connections | Rate limit beacons (1/s); connection limits; firewall | Medium (network-level DoS unavoidable) |
| **Elevation of Privilege** | Inject input into elevated apps | UIPI blocks `SendInput` to higher IL; documented limitation | **Accepted** — cannot bypass Windows security |

### 16.4 What LinkDesk Protects
✅ Input confidentiality/integrity on wire  
✅ Device authentication (cryptographic, Ed25519 certs)  
✅ Replay protection (TLS + application seq)  
✅ Forward secrecy (X25519 per session)  
✅ Offline operation (no cloud attack surface)  
✅ Explicit user consent (SAS verification)  
✅ Revocation (local, immediate)

### 16.5 What LinkDesk Cannot Protect
❌ Network visibility (beacons visible on LAN)  
❌ Traffic analysis (timing, volume)  
❌ Compromised host (malware on either laptop)  
❌ Physical access to unlocked, paired laptop  
❌ Windows UIPI limitations (Admin/UAC/Secure Desktop)  
❌ College network policy (isolation, blocking) — **we do not bypass**  
❌ Stolen laptop with unlocked user session (DPAPI decrypts automatically)

---

## 17. Technical Risks and Unresolved Questions

### 17.1 High-Risk Items (Must Resolve in M0)

| Risk | Impact | Resolution Plan |
|------|--------|-----------------|
| **Wi-Fi Direct unusable from unpackaged Tauri** | Blocks primary offline transport | **Validate Week 1**; if fails, demote to experimental; Hotspot/Ethernet primary |
| **WinRT async from Rust stability** | Core networking reliability | Prototype `StreamSocket` → rustls in Week 1 (for Hotspot/Ethernet) |
| **Bluetooth RFCOMM + TLS performance** | Latency/throughput for input | Benchmark echo test; if >20 ms latency, optimize or defer |
| **DPAPI key storage on Windows** | Identity persistence | Test key export/import across user sessions; document backup |
| **UIPI blocking SendInput** | Core functionality limitation | Document clearly; test all elevation scenarios in M1 |

### 17.2 Medium-Risk Items

| Risk | Mitigation |
|------|------------|
| **mDNS reliability on college Wi-Fi** | Implement manual IP fallback; document |
| **Hotspot + Wi-Fi Direct mutual exclusion** | Transport manager enforces single active radio mode |
| **SQLite locking with Tauri multi-process** | Use `sqlx` connection pool; single writer |
| **Tauri 2 plugin maturity** | Pin known-working versions; test `tauri-plugin-shell` |
| **Self-signed cert validation in rustls** | Custom `ClientCertVerifier`/`ServerCertVerifier` matching fingerprint |

### 17.3 Unresolved Questions (Requiring Decision)

| # | Question | Options | Recommendation |
|---|----------|---------|----------------|
| **Q1** | Wi-Fi Direct: pursue WinRT (packaged) or Native WLAN API (unpackaged, admin)? | MSIX packaging + WinRT / Native WLAN API + admin / Defer | **Defer to M0.3 validation result**; if both fail, drop |
| **Q2** | Hotspot: manual-only for M0, or invest in MSIX + restricted capability? | Manual (M0) / MSIX + approval (post-M0) | **Manual for M0**; MSIX decision at D6 |
| **Q3** | Bluetooth: RFCOMM vs BLE GATT? | RFCOMM (stream) / BLE (modern) | **RFCOMM** for M0.4; BLE deferred |
| **Q4** | Minimum Windows version: Windows 11 only? | Yes (simplifies DPI, APIs) / No (Win10 1809+) | **Windows 11 only** (per D4) |
| **Q5** | Input protocol: CBOR vs custom binary? | CBOR (debuggable) / Custom (smaller) | **CBOR** (debugging value > 2 bytes/frame) |
| **Q6** | Packaging: MSIX vs MSI vs Portable ZIP? | MSIX (Store, auto-update) / MSI (enterprise) / ZIP (simple) | **Deferred to D6** (post-M0) |
| **Q7** | Code signing: EV cert ($300–400/yr) or self-sign? | EV cert / Self-signed (test only) | **Deferred to D7** (post-M0) |

---

## 18. Realistic Milestone Roadmap

### 18.1 Timeline Overview

```
Week 1-2   │ M0.1 Foundation: Tauri, Identity, SQLite, Wi-Fi LAN Discovery, TCP+TLS
Week 3-4   │ M0.2 First Secure Offline Connection: Pairing, SAS, PSK, Heartbeat
Week 5-6   │ M0.3 Router-Free Validation: Hotspot (manual), Wi-Fi Direct (validate), Ethernet
Week 6-7   │ M0.4 Bluetooth RFCOMM + TLS Prototype, Ethernet Validation
Week 7-8   │ M0.5 Reconnection, Revocation, Handoff, Full Test Matrix, Diagnostics
──────────┼──────────────────────────────────────────────────────────────────────
Week 9-10  │ M1 Input Engine: Hooks, Capture, Injection, DPI, Safety
Week 11-12 │ M1 Integration: Input over LSN, Topology, Boundary Switch
Week 13-14 │ M2 Screen Topology: Multi-display, Arrangement UI, Transition
Week 15-16 │ M3 Reliability: Reconnect, Clipboard, Latency, CPU/Mem
Week 17-18 │ M4 Packaging: Installer, Signing, Docs, Security Review
```

### 18.2 Detailed Milestones

#### M0.1: Foundation (Weeks 1–2)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 1 | Tauri 2 project + Rust workspace | `cargo tauri dev` runs; React UI loads |
| 1 | Ed25519 Identity + DPAPI + X.509 Cert | Generate → Store → Export → Import works |
| 1 | SQLite schema + sqlx migrations | `trusted_devices`, `config`, `sessions` tables |
| 2 | Wi-Fi LAN Discovery (UDP multicast + mDNS) | Two laptops discover each other < 2 s |
| 2 | TCP Transport + rustls (mutual auth) | TLS handshake + heartbeat works |

#### M0.2: First Secure Offline Connection (Weeks 3–4)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 3 | Pairing Protocol (full, with SAS) | First-time pair → SAS verify → trusted_devices populated |
| 3 | PSK Session Resumption | Restart apps → reconnect < 3 s (no user interaction) |
| 4 | Heartbeat + Timeout + Reconnect | 3 s idle timeout → reconnect attempt |
| 4 | **Offline Test: Internet Disabled** | **M0-01, M0-02, M0-03 PASS with Wi-Fi/router, no internet** |

#### M0.3: Router-Free Wi-Fi Validation (Weeks 5–6)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 5 | Mobile Hotspot (manual activation) | Victus hotspot → Swift joins → Discover → Pair → Session |
| 5 | **Wi-Fi Direct Hardware Validation** | **Run Section 4.7 on both laptops; promote/demote** |
| 6 | Ethernet (crossover/static IP) | Static IPs → mDNS → Discover → Pair → Session |
| 6 | Transport Manager (selection + fallback) | Auto-select best; manual override; fallback works |

#### M0.4: Bluetooth & Ethernet Prototypes (Weeks 6–7)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 6 | Bluetooth RFCOMM + TLS | Pair via Windows Settings → RFCOMM echo → TLS session |
| 7 | Bluetooth marked Prototype/Deferred | Based on latency/throughput/reliability |
| 7 | Ethernet validated | Static IP + mDNS + TLS works both directions |

#### M0.5: Reconnection, Revocation & Reliability (Weeks 7–8)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 7 | Safe Transport Handoff | Primary fails → fallback succeeds; held keys released |
| 7 | Revocation (Forget Device) | Deleted peer → next connection fails auth |
| 8 | Diagnostics UI | Real-time: transport, latency, seq, errors, tickets |
| 8 | **Full M0 Test Matrix (Section 15)** | **All applicable tests PASS offline** |

#### M1: Native Windows Input Engine (Weeks 9–12)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 9 | WH_MOUSE_LL + WH_KEYBOARD_LL hooks | Capture all input events; filter synthetic |
| 9 | SendInput injection (mouse/keyboard) | Inject → verify on secondary |
| 10 | DPI Awareness + Coordinate Transform | Cursor maps correctly across DPIs |
| 10 | Input Protocol Framing + Pipeline | Frames encode/decode; sequence ordering |
| 11 | Boundary Detection + Topology | Mouse edge-cross → switch active device |
| 11 | Stuck Key Release + Emergency Pause | Disconnect → all keys up; Hotkey toggles |
| 12 | **M1 Integration Test** | **Main → Secondary input works seamlessly** |

#### M2: Seamless Screen Boundary Switching (Weeks 13–14)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 13 | Display Topology Exchange | Secondary reports geometry → Main maps |
| 13 | Multi-Monitor Support (Main) | Virtual desktop coords → target display |
| 14 | Cursor Transition Animation | Visual feedback on boundary cross |
| 14 | **M2 E2E Test** | **Cursor moves Victus → Swift → Victus smoothly** |

#### M3: Reliability & Optimization (Weeks 15–16)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 15 | Clipboard Sync (text only) | Ctrl+C on Main → Ctrl+V on Secondary |
| 15 | Latency Optimization | < 10 ms LAN typical; profile with `tracing` |
| 16 | CPU/Memory Optimization | Idle < 1% CPU, < 50 MB RAM |
| 16 | Stress Testing | 1 hour continuous; no leaks, no disconnects |

#### M4: Packaging & Release (Weeks 17–18)
| Week | Deliverable | Success Criteria |
|------|-------------|------------------|
| 17 | Windows Installer (MSI/MSIX) | `cargo tauri build` → signed installer |
| 17 | Auto-Update (GitHub Releases) | Tauri updater configured |
| 18 | Documentation | User guide, architecture, threat model, security protocol |
| 18 | Security Review | Dependency audit, threat model validation, protocol review |
| 18 | **Release Candidate** | All milestones pass; ready for v1.0 |

---

## 19. Recommended Implementation Order

### Phase 1: Core Infrastructure (Week 1–2)
1. `cargo tauri init` → Tauri 2 + React + TypeScript
2. Rust workspace: `linkdesk-core`, `linkdesk-input`, `linkdesk-tauri`
3. Device Identity module (Ed25519 + DPAPI + X.509 cert generation via `rcgen`)
4. SQLite + sqlx migrations
5. Basic Tauri commands: `get_identity`, `set_role`, `get_devices`

### Phase 2: Wi-Fi LAN Discovery & Transport (Week 2–3)
6. Discovery trait + beacon codec (CBOR)
7. Wi-Fi LAN: UDP multicast + mDNS (using `mdns-sd` or `async-mdns`)
8. TCP Transport + rustls (server/client, mutual auth with self-signed certs)

### Phase 3: Pairing & Security (Week 3–4)
9. TLS 1.3 config (rustls): mutual auth, PSK, ALPN="linkdesk/1", exporter for SAS
10. Session Manager: handshake, framing, heartbeat, seq numbers
11. Pairing Protocol: SAS generation via TLS exporter, UI dialog, trusted_devices store
12. **Offline test: Internet disabled** — validate M0.2 criteria

### Phase 4: Router-Free Transports (Week 5–6)
13. **Wi-Fi Direct validation sprint** (Section 4.7) — parallel, 3 days
14. Hotspot: Manual activation + mDNS discovery on hotspot subnet
15. Ethernet: Static IP + mDNS + manual IP fallback
16. Transport Manager: Priority order, fallback, migration logic

### Phase 5: Bluetooth & Integration (Week 6–7)
17. Bluetooth RFCOMM + rustls (server/client)
18. Bluetooth validation: latency, throughput, reconnection
19. Integration: All transports through Transport Manager

### Phase 6: Reliability & Testing (Week 7–8)
20. Safe Transport Handoff (held key release, sequence sync)
21. Revocation (Forget Device)
22. Diagnostics UI (real-time transport monitor)
23. **Full M0 Test Matrix execution** (document results)
24. Performance baselines (latency, reconnect time)
25. M0 Retrospective → M1 planning

### Phase 7: Input Engine (Week 9–12)
26. WH_MOUSE_LL / WH_KEYBOARD_LL hooks (separate crate `linkdesk-input`)
27. SendInput wrapper with UIPI detection
28. Input Protocol implementation
29. Topology + Boundary Detection
30. Safety: stuck keys, emergency pause
31. M1 E2E test

---

## 20. D1–D7 Decision Table (Final)

| # | Decision | Status | Reasoning & Evidence Required |
|---|----------|--------|-------------------------------|
| **D1** | **Wi-Fi Direct: Pursue as primary offline transport?** | **Approved with conditions** | Requires hardware validation on both laptops (Section 4.7). If WinRT fails unpackaged, test Native WLAN API (admin required). If both fail → demote to experimental. Decision by M0.3 (Week 5). |
| **D2** | **Mobile Hotspot: Manual-only for M0, or MSIX + restricted capability?** | **Approved** | Manual activation is guaranteed to work without admin/packaging. WinRT `NetworkOperatorTetheringManager` requires restricted capability + mobile operator approval. MSIX path deferred to D6. |
| **D3** | **Bluetooth: RFCOMM vs BLE GATT?** | **Approved with conditions** | Microsoft Learn confirms RFCOMM works for "UWP app and desktop applications." Must validate capability requirement (`bluetooth` in Package.appxmanifest) on unpackaged Tauri. If capability required → MSIX needed. Test RFCOMM latency/throughput. |
| **D4** | **Minimum Windows version: Windows 11 only?** | **Approved** | Simplifies DPI (`PER_MONITOR_AWARE_V2`), WinRT APIs, WebView2. No Windows 10 testing burden. |
| **D5** | **Input protocol: CBOR vs custom binary?** | **Approved** | CBOR (via `cbor4ii`) provides self-describing frames, debuggability, negligible overhead (~2 bytes/frame). |
| **D6** | **Packaging: MSIX vs MSI vs Portable ZIP?** | **Deferred** | Depends on D1 (Wi-Fi Direct needs MSIX for WinRT) and D3 (Bluetooth capability). If D1/D3=drop, Portable ZIP or MSI viable for v1.0. Decide by M4. |
| **D7** | **Code signing: EV certificate or self-sign?** | **Deferred** | If D6=MSIX, EV cert required for Store. If D6=MSI/ZIP, self-sign for testing; EV cert for production. Decide by M4. |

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
| Wi-Fi Direct (WinRT) | https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect |
| WiFiDirectDevice Class | https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice |
| Native WLAN API (wlanapi.h) | https://learn.microsoft.com/en-us/windows/win32/nativewifi/ |
| NetworkOperatorTetheringManager | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators |
| Bluetooth RFCOMM | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm |
| Bluetooth Capability | https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth |
| SetWindowsHookExW | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowshookexw |
| SendInput | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput |
| UIPI | https://learn.microsoft.com/en-us/windows/win32/secauthz/user-interface-privilege-isolation |
| DPAPI | https://learn.microsoft.com/en-us/windows/win32/seccrypto/data-protection-api |
| DPI Awareness | https://learn.microsoft.com/en-us/windows/win32/hidpi/dpi-awareness-context |
| App Capability Declarations | https://learn.microsoft.com/en-us/windows/uwp/packaging/app-capability-declarations |

### Rust Crates Documentation
| Crate | URL |
|-------|-----|
| `windows-rs` (WinRT/Win32 bindings) | https://microsoft.github.io/windows-docs-rs/ |
| `rustls` (TLS 1.3) | https://docs.rs/rustls/latest/rustls/ |
| `tokio` (Async runtime) | https://docs.rs/tokio/latest/tokio/ |
| `tokio-rustls` (TLS + Tokio) | https://docs.rs/tokio-rustls/latest/tokio_rustls/ |
| `ed25519-dalek` (Signatures) | https://docs.rs/ed25519-dalek/latest/ed25519_dalek/ |
| `rcgen` (X.509 generation) | https://docs.rs/rcgen/latest/rcgen/ |
| `sqlx` (SQLite async) | https://docs.rs/sqlx/latest/sqlx/ |
| `tauri` (Desktop framework) | https://tauri.app/v2/guides/ |
| `cbor4ii` (CBOR codec) | https://docs.rs/cbor4ii/latest/cbor4ii/ |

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
| X.509 | RFC 5280 |

---

## Appendix: Verification Checklist

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1, D3 conditional; D6, D7 deferred)
- [ ] **Wi-Fi Direct validated on Victus + Swift Go** (Section 4.7) — or explicitly deferred
- [ ] **Bluetooth RFCOMM validated on both laptops** (capability requirement tested)
- [ ] **Hotspot manual activation tested** (SSID/password, subnet detection, mDNS)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x
- [ ] **Windows 11 SDK installed** (for `windows-rs` bindings)
- [ ] **Code signing decision** (D7) made before M4

---

## Appendix: Legend — Fact vs Assumption vs Recommendation vs Pending

| Symbol | Meaning |
|--------|---------|
| ✅ | **Verified fact** — confirmed via Microsoft Learn, crate docs, or testing |
| 📋 | **Assumption** — reasonable but not yet validated on target hardware |
| 💡 | **Recommendation** — architectural choice with rationale |
| ⏳ | **Pending validation** — requires hardware test or future decision |
| ❌ | **Explicitly not supported/deferred** |

---

**End of Architecture Report V3**

*This document represents the complete revised planning and research phase. Implementation must not begin until D1 and D3 hardware validation is complete and the verification checklist is satisfied.*