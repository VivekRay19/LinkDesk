# LinkDesk Architecture Changelog V3.3

**Version:** 3.3  
**Date:** 2026-12-31  
**Author:** Lead Systems Architect  
**Base:** V3.2 Architecture Report (mandatory technical corrections from official documentation audit)

---

## Summary of Changes

This changelog documents all mandatory technical corrections, clarifications, and improvements made from V3.2 to V3.3 of the LinkDesk Architecture Report. The review was performed against official Microsoft documentation (Microsoft Learn), RFCs, rustls documentation, Windows SDK headers, and the specific correction mandates in the V3.3 task.

---

## Critical Corrections

### 1. Native Wi-Fi Direct — WFDOpenHandle Rust Example Fixed (Phase 2)

| V3.2 Issue | V3.3 Correction | Evidence |
|------------|-----------------|----------|
| Rust example for `WFDOpenHandle` passed **4 arguments** | **Corrected:** The documented C signature has **3 parameters**: `DWORD WFDOpenHandle(DWORD dwClientVersion, PDWORD pdwNegotiatedVersion, PHANDLE phClientHandle)`. Removed the supposedly compilable Rust example and replaced with **pseudocode clearly labelled as such**. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Example used hardcoded `1` for client version | **Corrected:** Use the appropriate SDK-defined WFD API version constant rather than assuming a numeric value. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Example assumed Windows `Result` handling | **Corrected:** Distinguished Win32 return codes (`DWORD`) from Rust `Result` handling. | |
| Blanket claim "Admin privileges often required" | **Removed:** Removed blanket claim that Native WFD requires Administrator. **Privilege requirements must be verified on hardware** — test both normal and elevated execution. | |

**Impact:** The Rust example is now replaced with pseudocode clearly labelled as such. The exact `windows-rs` binding signature must be verified against the selected crate version before any compilable code is claimed.

---

### 2. Bluetooth RFCOMM — Implementation Sketch Corrected (Phase 3)

| V3.2 Issue | V3.3 Correction | Evidence |
|------------|-----------------|----------|
| Used nonexistent `AdvertiseAsync()` | **Corrected:** Replaced with documented `StartAdvertising(StreamSocketListener)` API. | [RfcommServiceProvider.StartAdvertising](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider.startadvertising) |
| Listener created after advertising | **Corrected:** Create and bind the `StreamSocketListener` **before** starting advertising. | |
| Connection handler registered after advertising | **Corrected:** Register the connection-received handler **before** advertising. | |
| SDP attributes and LinkDesk service UUID not explained | **Added:** Explain how SDP attributes and the LinkDesk service UUID are configured. | |
| Client discovery used incorrect pattern | **Corrected:** Client discovery: `GetDeviceSelector` → `FindAllAsync` → select entry → `FromIdAsync` (returns **single** `RfcommDeviceService`, not array). | [RfcommDeviceService.FromIdAsync](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommdeviceservice.fromidasync) |
| `FromIdAsync` treated as returning array | **Corrected:** `FromIdAsync` returns a **single** `RfcommDeviceService` object. | |
| Used `AdvertiseAsync()` | **Removed:** Replaced with documented `StartAdvertising(StreamSocketListener)`. | |
| Rust sketch claimed to compile | **Corrected:** Clearly separated official API pseudocode from verified Rust code. **Do not claim the sketch compiles unless the exact windows-rs binding has been verified.** | |

**Impact:** The RFCOMM implementation sketch is now corrected pseudocode with explicit API sequence and clear separation between official API documentation and unverified Rust bindings.

---

### 3. Discovery Protocol — Fundamental Repair (Phase 4)

| V3.2 Issue | V3.3 Correction | Evidence |
|------------|-----------------|----------|
| Combined UDP multicast (239.255.255.250:54320), mDNS, and DNS-SD as one mechanism | **Corrected:** Separated into two independent discovery mechanisms: | [RFC 6762](https://www.rfc-editor.org/rfc/rfc6762) |
| Described 239.255.255.250:54320 as mDNS | **Corrected:** **mDNS uses 224.0.0.251:5353 (IPv4) / FF02::FB:5353 (IPv6)**. The custom UDP beacon uses 239.255.255.250:54320 as a separate mechanism. | [RFC 6762](https://www.rfc-editor.org/rfc/rfc6762) |
| Combined mDNS, DNS-SD, and custom beacon as single mechanism | **Corrected:** Designed **two independent discovery mechanisms**:<br>**A. Standard mDNS / DNS-SD** (RFC 6762): 224.0.0.251:5353 / FF02::FB:5353, `_linkdesk._tcp.local`, DNS-SD records, TXT metadata<br>**B. LinkDesk Custom UDP Beacon**: 239.255.255.250:54320, dedicated UDP port, CBOR packet with nonce/freshness | [RFC 6762](https://www.rfc-editor.org/rfc/rfc6762) |
| Manual IP as fallback only | **Corrected:** Manual IP entry **must always remain available** and work even when multicast/mDNS/DNS-SD are blocked. Distinguish discovery failure from actual network connectivity failure. | |

**Impact:** Discovery architecture now correctly separates standard mDNS/DNS-SD (RFC 6762) from LinkDesk's custom UDP beacon, with manual IP as always-available fallback.

---

### 4. Mobile Hotspot — Six Distinct Operations with Exact Requirements (Phase 5)

| V3.2 Issue | V3.3 Correction | Evidence |
|------------|-----------------|----------|
| Generalized all tethering APIs as "restricted to mobile operators" | **Corrected:** `CreateFromConnectionProfile` docs state: **"Any app can create the manager using this method. The call requires the `wiFiControl` device capability..."** | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |
| Four operations previously listed | **Expanded to six distinct operations** with individual matrix: | |
| | 1. Detect hotspot — `NetworkInformation`/mDNS — No capability ✅ | |
| | 2. Connect to hotspot — Standard TCP/mDNS — No capability ✅ | |
| | 3. Create tethering manager — `CreateFromConnectionProfile` — `wiFiControl` ❌ | |
| | 4. Start tethering — `StartTetheringAsync` — `wiFiControl` (restricted) ❌ | |
| | 5. Configure access point — `ConfigureAccessPointAsync` — `wiFiControl` (restricted) ❌ | |
| | 6. Stop tethering — `StopTetheringAsync` — `wiFiControl` (restricted) ❌ | |
| | For each operation: exact API, capability, packaging, restricted status, mobile operator approval, unpackaged access | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |
| Generalized from manager creation to all methods | **Corrected:** Do not generalize from manager creation API to all other methods. | |

**Impact:** Each Hotspot operation now documented individually with exact API, capability, packaging requirement, restricted status, mobile operator approval requirement, and unpackaged desktop access verification.

---

### 5. Packaging and Signing Decisions — D6/D7 Corrected (Phase 6)

| V3.2 Issue | V3.3 Correction | Evidence |
|------------|-----------------|----------|
| MSIX presumed requirement for Native WFD | **Corrected:** Native WFD (`wlanapi.h`) is intended for unpackaged desktop apps. **Do not make MSIX a presumed requirement for Native WFD.** | [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| MSIX presumed requirement for Bluetooth | **Corrected:** Bluetooth namespace docs say unpackaged desktop apps can access Bluetooth without manifest declaration. **Do not make MSIX a presumed requirement for unpackaged RFCOMM.** | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| WinRT WFD packaging conflated with Native WFD | **Separated:** Treat WinRT WFD packaging as a separate API-specific question. | |
| EV certificate universally required for MSIX | **Corrected:** EV is **not a universal requirement** for MSIX. Self-signed for development/testing, Microsoft Store signing for Store distribution, trusted signing for direct distribution. | [MSIX signing](https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview), [Store FAQ](https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store) |
| D1/D3 → D6/D7 dependency arrows | **Removed:** Removed obsolete dependency arrows unless exact API requirement justifies them. | |

**Impact:** Packaging is now a distribution/installation decision, not a presumed requirement for Native WFD or unpackaged RFCOMM.

---

### 6. TLS Pairing Consistency — Full Mutual TLS for M0 (Phase 7)

| V3.2 Issue | V3.3 Correction | Evidence |
|------------|-----------------|----------|
| `last_session_ticket` field remained in M0 pairing records | **Removed:** Removed every leftover `last_session_ticket` field from M0 pairing records. | |
| Implication that M0 reconnect resumes TLS session | **Removed:** Reconnect always uses a **complete TLS 1.3 mutual-authentication handshake**. No session resumption in M0. | |
| PSK resumption implied for M0 reconnect | **Removed:** Reconnect always uses a **complete TLS 1.3 mutual-authentication handshake**. PSK resumption **deferred entirely** (removed from M0 acceptance criteria). | [RFC 8446 §2.2](https://www.rfc-editor.org/rfc/rfc8446#section-2.2) |
| Custom ticket encryption `HKDF(sk_S, "linkdesk-ticket-key-v1")` | **Removed:** Custom ticket encryption design removed from M0 architecture. | |
| Self-signed peer certificate verification unspecified | **Added:** Specify exactly how self-signed peer certificates are verified: fingerprint match against `trusted_devices` record. | |
| Identity component relationships unclear | **Added:** Document relationship between advertised Device ID, Ed25519 public key, self-signed X.509 certificate, certificate fingerprint, and trusted-device record. | |
| First-time provisional certificate handling missing | **Added:** Explain first-time provisional certificate handling. | |
| SAS binding to TLS handshake | **Added:** Bind SAS verification to the current TLS handshake via exporter. | [RFC 8446 §7.5](https://www.rfc-editor.org/rfc/rfc8446#section-7.5) |
| Trusted device save before explicit confirmation | **Corrected:** Only save device as trusted **after explicit confirmation on both devices**. | |
| Reconnect certificate matching | **Added:** On reconnect, reject certificate that does not match the pinned identity. Require server-side and client-side verification. | |
| Accept-all verifier for normal sessions | **Removed:** Do not introduce an accept-all verifier for normal sessions. | |
| rustls verifier configuration unverified | **Marked:** Explicitly mark rustls verifier configuration as design item requiring prototype verification. | |

---

### 8. Discovery Freshness and Replay Terminology (Phase 8)

| V3.2 Terminology | V3.3 Correction |
|------------------|-----------------|
| "Replay protection — timestamp field" | **Corrected:** Timestamp = **stale-message filtering**. Nonce/freshness = **stronger replay resistance**. TLS authentication = **trusted peer identity**. |
| "Replay protection" for unauthenticated beacon | **Removed:** Do not claim that an unauthenticated beacon is protected against all replay or spoofing attacks. |
| | **Added:** Clear distinction: Timestamp = stale-message filtering. Nonce/freshness = stronger replay resistance. TLS authentication = trusted peer identity. Discovery beacon = public, untrusted metadata. |

---

### 9. Implementation Status Audit — All Labels Corrected (Phase 9)

| V3.2 Label | V3.3 Corrected Status |
|------------|----------------------|
| Wi-Fi LAN ✅ Implemented | **Proposed** |
| Wi-Fi Direct ⚠️ Prototype | **Prototype required** |
| Mobile Hotspot ✅ Manual activation | **Proposed** |
| Bluetooth RFCOMM ⚠️ Prototype | **Prototype required** |
| BLE GATT ⏸️ Deferred | **Deferred** |
| Direct Ethernet ✅ Fallback | **Proposed** |
| TLS 1.3 Mutual Auth ✅ Implemented | **Proposed** |
| Device Identity/DPAPI ✅ Implemented | **Proposed** |
| Pairing Protocol ✅ Implemented | **Proposed** |
| Input Engine ✅ Implemented | **Proposed** |
| M0.1–M0.5 ✅ Implemented | **Proposed** |

**Status Legend (V3.3):**
- **Documented** — Described in this report
- **Proposed** — Architecture defined, not yet implemented
- **Prototype required** — Requires hardware validation
- **Compiles** — Code compiles (no code exists yet)
- **Tested on one laptop** — Unit/integration tests pass on single machine
- **Tested on both laptops** — Integration tests pass on both target devices
- **Validated with internet disabled** — Offline tests pass
- **Production-ready** — All acceptance criteria met

**Repository State:** No application feature implemented. No transport hardware validated. All physical tests **Pending**. No production-ready claim permitted.

---

### 10. Additional Consistency Checks (Phase 10)

| V3.2 Issue | V3.3 Correction |
|------------|-----------------|
| Stale PSK/session-ticket references in M0 sections | **Removed:** All PSK/session-ticket references removed from M0 sections. |
| M0.1 raw TLS implied input forwarding | **Clarified:** M0.1 raw TLS is explicitly unauthenticated and **cannot carry real input**. |
| M0.2 PSK resumption in acceptance criteria | **Removed:** M0.2 uses full mutual TLS. Reconnect uses full handshake. PSK removed from M0 acceptance criteria. |
| M0.3 optional transport dependencies | **Clarified:** M0.3 tests Hotspot, WFD, and Ethernet **independently**. Core Wi-Fi LAN and optional transport gates separate. |
| Performance targets as guarantees | **Clarified:** Performance targets are **measured results**, not guarantees. |

---

## Summary of All Corrections

| Phase | Area | Correction Type |
|-------|------|----------------|
| 2 | Native Wi-Fi Direct WFDOpenHandle | Fixed Rust example → pseudocode; corrected parameter count; removed Admin blanket claim |
| 3 | Bluetooth RFCOMM | Replaced `AdvertiseAsync` with `StartAdvertising`; fixed listener binding order; corrected client discovery; separated pseudocode |
| 4 | Discovery Protocol | Separated mDNS/DNS-SD (RFC 6762) from custom UDP beacon; manual IP always available |
| 5 | Mobile Hotspot | Six operations with exact API/capability/packaging matrix; corrected "any app" claim |
| 6 | Packaging & Signing | D6/D7 corrected; MSIX not presumed for Native WFD/RFCOMM; EV not universal |
| 7 | TLS Pairing | Removed `last_session_ticket`; full mutual TLS only; PSK deferred; verifier config marked as design item |
| 8 | Discovery Terminology | Timestamp=stale filter, nonce=freshness, TLS=trusted identity |
| 9 | Status Audit | All "Implemented" → "Proposed"; "Prototype" → "Prototype required" |
| 10 | Consistency | PSK removed; M0.1 unauthenticated; M0.2 full mutual TLS; independent transport validation |

---

## Documentation References Added/Updated

| Topic | URL |
|-----|-----|
| Windows.Devices.Bluetooth (packaged vs unpackaged) | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth |
| WFDOpenHandle | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle |
| WFDStartOpenSession | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdstartopensession |
| NetworkOperatorTetheringManager.CreateFromConnectionProfile | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile |
| rustls export_keying_material | https://docs.rs/rustls/latest/rustls/struct.ConnectionCommon.html |
| SendInput (UIPI note) | https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput |
| MSIX signing overview | https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview |
| Microsoft Store publishing FAQ | https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store |
| RFC 6762 (mDNS/DNS-SD) | https://www.rfc-editor.org/rfc/rfc6762 |
| RfcommServiceProvider.StartAdvertising | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider.startadvertising |
| RfcommDeviceService.FromIdAsync | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommdeviceservice.fromidasync |
| Send/receive files with RFCOMM | https://learn.microsoft.com/en-us/windows/apps/develop/devices-sensors/send-or-receive-files-with-rfcomm |

---

## Files Changed

| File | Description |
|------|-------------|
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_3.md` | Complete corrected architecture report (V3.3) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_3.md` | This changelog |

---

## Verification Checklist for V3.3 Approval

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

**End of Changelog V3.3**

*This document tracks all mandatory corrections from V3.2 to V3.3. V3.3 represents the final technically corrected architecture baseline for LinkDesk implementation.*