# LinkDesk Architecture Changelog

**Version:** 3.0  
**Date:** 2026-12-31  
**Author:** Lead Systems Architect  
**Base:** V2 Architecture Report (independent review corrections)

---

## Summary of Changes

This changelog documents all technical corrections, clarifications, and improvements made from V2 to V3 of the LinkDesk Architecture Report. The review was performed independently against official Microsoft documentation and Rust crate specifications.

---

## Critical Corrections

### 1. SAS Entropy Calculation (Section 7.5) — **CRITICAL FIX**

| V2 Claim | V3 Correction | Impact |
|----------|---------------|--------|
| "6 bytes = 48 bits entropy" | TLS exporter returns 32 bytes (256 bits); modulo 1,000,000 yields **~19.93 bits** (log₂(1,000,000)) | The security margin is lower than claimed but still acceptable for SAS with user verification (1:1,000,000 guess probability). Updated code example to use 32 bytes from exporter. |

**Reference:** [TLS 1.3 Exporter - RFC 8446 Section 7.5](https://www.rfc-editor.org/rfc/rfc8446#section-7.5)

---

### 2. Wi-Fi Direct WinRT API Availability for Unpackaged Apps (Section 4) — **VERIFIED**

| V2 Claim | V3 Correction | Evidence |
|----------|---------------|----------|
| "Unpackaged Tauri EXE cannot reliably access WinRT Wi-Fi Direct APIs" | **Confirmed** — Microsoft Learn explicitly states: "You must enable the **Proximity** capability to communicate with Wi-Fi Direct devices" and capabilities require `Package.appxmanifest`. Unpackaged apps have no package identity. | [WiFiDirectDevice Class - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) |

**Additional Finding:** Native WLAN API (`wlanapi.h`) is the unpackaged alternative but requires admin privileges. Added validation procedure (Section 4.7) to test both paths on target hardware.

---

### 3. Windows Mobile Hotspot API Restrictions (Section 5) — **VERIFIED**

| V2 Claim | V3 Correction | Evidence |
|----------|---------------|----------|
| "WinRT NetworkOperatorTetheringManager requires restricted capability" | **Confirmed** — Microsoft Learn: "This functionality is available only to mobile operator apps and UWP apps given privileged access by mobile network operators. If you want to use this API... you'll need special approval." | [Windows.Networking.NetworkOperators Namespace - Microsoft Learn](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators) |

**Decision:** M0 uses manual hotspot activation only. Programmatic control deferred to post-M0.

---

### 4. Bluetooth RFCOMM for Desktop Applications (Section 6) — **CONDITIONAL**

| V2 Claim | V3 Correction | Evidence |
|----------|---------------|----------|
| "RFCOMM works for unpackaged desktop apps" | **Conditional** — Microsoft Learn states: "Windows.Devices.Bluetooth.Rfcomm namespace defines Windows Runtime classes that a **UWP app and desktop applications** can use." However, "You must declare the 'bluetooth' capability in Package.appxmanifest." | [Windows.Devices.Bluetooth.Rfcomm Namespace](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm) and [Bluetooth - Windows apps](https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth) |

**Open Question:** Whether the `bluetooth` capability declaration is strictly enforced for unpackaged Tauri apps using `windows-rs`. **Must validate on hardware.**

---

## Technical Clarifications

### 5. TLS 1.3 Mutual Authentication with Self-Signed Certificates (Section 7.3)

- **rustls** supports custom certificate verification via `ClientCertVerifier` / `ServerCertVerifier` traits
- Self-signed Ed25519 certificates generated via `rcgen` are sent during handshake
- Trust established by verifying peer certificate fingerprint matches stored `trusted_devices` entry
- No CA required — fully offline

**Reference:** [rustls - Rust](https://docs.rs/rustls/latest/rustls/) — "Certificate verification cannot be turned off or disabled in the main API" (custom verifier required for self-signed)

---

### 6. PSK Resumption with Identity Binding (Section 7.6)

- Session ticket encrypted with server's long-term key (`sk_S` via HKDF)
- Client presents ticket on resumption; server decrypts and verifies identity
- **Certificate verification is NOT repeated** on PSK resumption — identity bound via ticket encryption key
- Forward secrecy maintained via new X25519 key share in resumption handshake

**Reference:** [TLS 1.3 PSK Resumption - RFC 8446 Section 2.2, 4.2.11](https://www.rfc-editor.org/rfc/rfc8446#section-2.2)

---

### 7. Input Engine Windows Limitations (Section 10.4) — **VERIFIED**

| Limitation | Verified | Reference |
|------------|----------|-----------|
| UIPI blocks `SendInput` to elevated apps | ✅ | [UIPI - Microsoft Learn](https://learn.microsoft.com/en-us/windows/win32/secauthz/user-interface-privilege-isolation) |
| Secure Desktop (UAC/Ctrl+Alt+Del) blocks hooks | ✅ | [SetWindowsHookExW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowshookexw) |
| Login/Lock screen different desktop | ✅ | Windows session isolation |
| DPI awareness required for coordinate accuracy | ✅ | [DPI Awareness Context](https://learn.microsoft.com/en-us/windows/win32/hidpi/dpi-awareness-context) |

---

## Decision Table Updates (Section 20)

| Decision | V2 Status | V3 Status | Change |
|----------|-----------|-----------|--------|
| D1: Wi-Fi Direct | ⏳ Pending validation | **Approved with conditions** | Must validate both WinRT (MSIX) and Native WLAN (admin) paths on target hardware |
| D2: Hotspot Management | ✅ Decided: Manual | **Approved** | Manual activation confirmed as only viable M0 path |
| D3: Bluetooth RFCOMM | ✅ Decided: RFCOMM | **Approved with conditions** | Desktop app support confirmed, but capability requirement must be validated on hardware |
| D4: Windows 11 Only | ✅ Decided | **Approved** | No change |
| D5: CBOR vs Binary | ✅ Decided: CBOR | **Approved** | No change |
| D6: Packaging | ⏳ Deferred | **Deferred** | Depends on D1/D3 outcomes |
| D7: Code Signing | ⏳ Deferred | **Deferred** | Depends on D6 |

---

## Transport Status Updates (Section 3)

| Transport | V2 M0 Status | V3 M0 Status | Change |
|-----------|--------------|--------------|--------|
| Wi-Fi LAN | ✅ Implemented | ✅ Implemented | No change |
| Wi-Fi Direct | ⚠️ Prototype | ⚠️ Prototype (validate first) | Added explicit validation procedure |
| Windows Mobile Hotspot | ✅ Manual activation | ✅ Manual activation | Clarified programmatic control impossible without MSIX |
| Bluetooth Classic (RFCOMM) | ⚠️ Prototype | ⚠️ Prototype (validate first) | Added capability requirement validation |
| BLE GATT | ⏸️ Deferred | ⏸️ Deferred | No change |
| Direct Ethernet | ✅ Fallback | ✅ Fallback | No change |

**Critical Rule Reinforced:** A transport is **only** "Supported" after: compiles → runs on one laptop → passes two-laptop validation (discovery → pair → TLS session → heartbeat → reconnect) **with internet disabled**.

---

## Security Protocol Updates (Section 7)

### SAS Derivation Code (Corrected)

```rust
// V2 (incorrect entropy claim):
let sas_bytes = tls_connection.export_keying_material(
    b"EXPORTER-Keying-Material",
    b"linkdesk-sas-v1",
    6  // 6 bytes = 48 bits ❌
)?;

// V3 (correct):
let sas_bytes = tls_connection.export_keying_material(
    b"EXPORTER-Keying-Material",
    b"linkdesk-sas-v1",
    32  // 32 bytes = 256 bits from exporter ✅
)?;
// Convert to 6-digit decimal:
let sas_value = u64::from_le_bytes(sas_bytes[0..8].try_into()?) % 1_000_000;
let sas_display = format!("{:06}", sas_value);  // ~19.93 bits entropy
```

---

## M0 Milestone Clarifications (Section 13)

### M0.2 Acceptance Criteria — Explicit Offline Test

| Test | Requirement |
|------|-------------|
| M0-01, M0-02, M0-03 | **Must PASS with internet disabled** on college Wi-Fi / local router |

### M0.3 — Hardware Validation Gate

- Wi-Fi Direct: **Must run Section 4.7 validation on both laptops**
- If validation fails → demote to experimental
- Hotspot/Ethernet become primary offline transports

---

## Removed / Deferred Items

| Item | V2 Status | V3 Status | Reason |
|------|-----------|-----------|--------|
| BLE GATT implementation | ⏸️ Deferred | ⏸️ Deferred | Complexity; RFCOMM preferred |
| Wi-Fi Direct programmatic control (M0) | ⚠️ Prototype | ❌ Not in M0 | Requires MSIX + capability |
| Hotspot programmatic control (M0) | ⚠️ Prototype | ❌ Not in M0 | Restricted capability |
| MSIX packaging decision | ⏳ Deferred | ⏳ Deferred | Depends on D1/D3 |
| EV code signing | ⏳ Deferred | ⏳ Deferred | Depends on packaging |

---

## Documentation References Added

| Topic | URL |
|-------|-----|
| TLS 1.3 Exporter | https://www.rfc-editor.org/rfc/rfc8446#section-7.5 |
| TLS 1.3 PSK Resumption | https://www.rfc-editor.org/rfc/rfc8446#section-2.2 |
| Native WLAN API | https://learn.microsoft.com/en-us/windows/win32/nativewifi/ |
| DPAPI | https://learn.microsoft.com/en-us/windows/win32/seccrypto/data-protection-api |
| UIPI | https://learn.microsoft.com/en-us/windows/win32/secauthz/user-interface-privilege-isolation |
| SetWindowsHookExW | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowshookexw |
| SendInput | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput |

---

## Files Changed

| File | Description |
|------|-------------|
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3.md` | Complete corrected architecture report |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG.md` | This changelog |

---

## Verification Checklist for V3 Approval

Before development begins, the following must be confirmed:

- [ ] D1 Wi-Fi Direct validation completed on both HP Victus 15 and Acer Swift Go 14
- [ ] D3 Bluetooth RFCOMM capability requirement tested on both laptops
- [ ] Hotspot manual activation tested (subnet detection, mDNS)
- [ ] Development environment ready (Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK)
- [ ] All D1–D7 decisions acknowledged by stakeholders

---

**End of Changelog**

*This document tracks all changes from V2 to V3. V3 represents the technically verified architecture baseline for LinkDesk implementation.*