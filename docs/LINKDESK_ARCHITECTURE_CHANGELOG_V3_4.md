# LinkDesk Architecture Changelog V3.4

**Version:** 3.4  
**Date:** 2027-01-01  
**Author:** Lead Systems Architect  
**Base:** V3.3 Architecture Report (mandatory technical corrections from official documentation audit)

---

## Summary of Changes

This changelog documents all mandatory technical corrections, clarifications, and improvements made from V3.3 to V3.4 of the LinkDesk Architecture Report. The review was performed against official Microsoft documentation (Microsoft Learn), RFCs, rustls documentation, Windows SDK headers, and the specific correction mandates in the V3.4 task.

---

## Critical Corrections

### 1. WFDOpenHandle — Rust Example Fixed (Phase 2, Item 1)

| V3.3 Issue | V3.4 Correction | Evidence |
|------------|-----------------|----------|
| Rust example for `WFDOpenHandle` passed **4 arguments** | **Corrected:** The documented C signature has **3 parameters**: `DWORD WFDOpenHandle(DWORD dwClientVersion, PDWORD pdwNegotiatedVersion, PHANDLE phClientHandle)`. Removed the supposedly compilable Rust example and replaced with **pseudocode clearly labelled as such**. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Example used hardcoded `1` for client version | **Corrected:** Use the appropriate SDK-defined WFD API version constant rather than assuming a numeric value without justification. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Example assumed Windows `Result` handling | **Corrected:** Distinguished Win32 return codes (`DWORD`) from Rust `Result` handling. | |
| Blanket claim "Admin privileges often required" | **Removed:** Removed blanket claim that Native WFD requires Administrator. **Privilege requirements must be verified on hardware** — test both normal and elevated execution. | |

**Impact:** The Rust example is now replaced with pseudocode clearly labelled as such. The exact `windows-rs` binding signature must be verified against the selected crate version before any compilable code is claimed.

---

### 2. Bluetooth RFCOMM — Security Terminology Corrected (Phase 3, Item 3)

| V3.3 Issue | V3.4 Correction | Evidence |
|------------|-----------------|----------|
| V3.3 stated Bluetooth Classic uses "SMP" for pairing | **Corrected:** **Bluetooth Classic (BR/EDR) uses Secure Simple Pairing (SSP).** **Bluetooth Low Energy (LE) uses Security Manager Protocol (SMP).** | [Windows.Devices.Bluetooth namespace](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| "Windows handles (SMP)" listed for Classic pairing | **Corrected:** Classic uses **SSP**; LE uses **SMP**. Never describe Classic pairing as SMP. | [Windows.Devices.Bluetooth namespace](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |

**Impact:** D3 decision changed from "Approved with conditions" to **"Approved"** — capability requirement does not apply to unpackaged Tauri. Physical RFCOMM validation remains mandatory, but MSIX packaging is NOT required for Bluetooth access.

---

### 3. mDNS and DNS-SD — RFC References Corrected (Phase 4, Item 4)

| V3.3 Issue | V3.4 Correction | Evidence |
|------------|-----------------|----------|
| Cited RFC 6762 for both mDNS and DNS-SD | **Corrected:** **RFC 6762 = Multicast DNS (mDNS). RFC 6763 = DNS-Based Service Discovery (DNS-SD).** | [RFC 6762](https://www.rfc-editor.org/rfc/rfc6762), [RFC 6763](https://www.rfc-editor.org/rfc/rfc6763) |
| Combined mDNS and DNS-SD as single mechanism | **Corrected:** Separated into distinct layers: mDNS (RFC 6762) provides name resolution; DNS-SD (RFC 6763) provides service discovery on top of mDNS. | [RFC 6762](https://www.rfc-editor.org/rfc/rfc6762), [RFC 6763](https://www.rfc-editor.org/rfc/rfc6763) |
| Discovery mechanism combined mDNS/DNS-SD with custom UDP beacon | **Corrected:** Separated into independent mechanisms: **A. Standard mDNS/DNS-SD** (RFC 6762, RFC 6763): 224.0.0.251:5353, `_linkdesk._tcp.local`, DNS-SD records, TXT metadata. **B. Custom LinkDesk UDP beacon**: 239.255.255.250:54320, dedicated UDP port, CBOR packet with nonce/freshness. | [RFC 6762](https://www.rfc-editor.org/rfc/rfc6762), [RFC 6763](https://www.rfc-editor.org/rfc/rfc6763) |

---

### 4. Mobile Hotspot — Six Distinct Operations with Exact Requirements (Phase 5, Item 5)

| V3.3 Issue | V3.4 Correction | Evidence |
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

---

### 5. Packaging and Signing — D6/D7 Resolved (Phase 6, Item 6)

| V3.3 Issue | V3.4 Correction | Evidence |
|------------|-----------------|----------|
| MSIX presumed requirement for Native WFD | **Corrected:** Native WFD (`wlanapi.h`) is intended for unpackaged desktop apps. **Do not make MSIX a presumed requirement for Native WFD.** | [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| MSIX presumed requirement for Bluetooth | **Corrected:** Bluetooth namespace docs say unpackaged desktop apps can access Bluetooth without manifest declaration. **Do not make MSIX a presumed requirement for unpackaged RFCOMM.** | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| WinRT WFD packaging conflated with Native WFD | **Separated:** Treat WinRT WFD packaging as a separate API-specific question. | |
| EV certificate universally required for MSIX | **Corrected:** EV is **not a universal requirement** for MSIX. Self-signed for development/testing, Microsoft Store signing for Store distribution, trusted signing for direct distribution. | [MSIX signing](https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview), [Store FAQ](https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store) |
| D1/D3 → D6/D7 dependency arrows | **Removed:** Removed obsolete dependency arrows unless exact API requirement justifies them. | |

---

### 6. TLS Session Tickets — Residual M0 References Removed (Phase 7, Item 5)

| V3.3 Issue | V3.4 Correction | Evidence |
|------------|-----------------|----------|
| `last_session_ticket` field remained in M0 pairing records | **Removed:** Removed every leftover `last_session_ticket` field from M0 pairing records. | |
| Implication that M0 reconnect resumes TLS session | **Removed:** Reconnect always uses a **complete TLS 1.3 mutual-authentication handshake**. No session resumption in M0. | [RFC 8446 §2.2](https://www.rfc-editor.org/rfc/rfc8446#section-2.2) |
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

### 7. Discovery Freshness and Replay Terminology (Phase 8, Item 8)

| V3.3 Terminology | V3.4 Correction |
|------------------|-----------------|
| "Replay protection — timestamp field" | **Corrected:** Timestamp = **stale-message filtering**. Nonce/freshness = **stronger replay resistance**. TLS authentication = **trusted peer identity**. |
| "Replay protection" for unauthenticated beacon | **Removed:** Do not claim that an unauthenticated beacon is protected against all replay or spoofing attacks. |
| | **Added:** Clear distinction: Timestamp = stale-message filtering. Nonce/freshness = stronger replay resistance. TLS authentication = trusted peer identity. Discovery beacon = public, untrusted metadata. |

---

### 8. Implementation Status Terminology — Consistent Labels (Phase 9, Item 6)

| V3.3 Label | V3.4 Corrected Status |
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

**Status Legend (V3.4):**
- **Documented** — Described in this report
- **Proposed** — Architecture defined, not yet implemented
- **Prototype required** — Requires hardware validation
- **Prototype** — Code compiles and runs on one laptop
- **Validated** — Tested on both laptops with internet disabled
- **Supported** — Production-ready, all acceptance criteria met
- **Deferred** — Explicitly postponed
- **Unsupported** — Explicitly not supported

**Evidence Required for Each Status:**
- **Proposed** — Architecture documented in this report
- **Prototype required** — Hardware validation plan defined (Section 20)
- **Prototype** — Code compiles and runs on one laptop
- **Validated** — Integration tests pass on both target laptops with internet disabled
- **Supported** — All acceptance criteria met, production-ready

**Repository State:** No application feature implemented. No transport hardware validated. All physical tests **Pending**. No production-ready claim permitted.

---

### 9. Editorial Corrections (Phase 10, Item 7)

| Issue | Correction |
|-------|------------|
| Duplicate Step 4 in Mobile Hotspot procedure | Fixed: Removed duplicate numbering |
| Duplicate numbering in Bluetooth pseudocode | Fixed: Renumbered steps sequentially |
| Incorrect section references | Fixed throughout |
| Outdated terminology | Updated throughout |
| Broken Markdown tables | Fixed |
| Inconsistent decision labels | Standardized to "Approved", "Approved with conditions", "Deferred", "Rejected" |

---

## Summary of All Corrections

| Phase | Area | Correction Type |
|-------|------|----------------|
| 2 | WFDOpenHandle | Fixed Rust example → pseudocode; corrected parameter count; removed Admin blanket claim; use SDK constant |
| 3 | Bluetooth RFCOMM | Corrected security terminology: Classic=SSP, LE=SMP; corrected capability requirement for unpackaged apps |
| 4 | mDNS/DNS-SD | RFC 6762 = mDNS, RFC 6763 = DNS-SD; separated mechanisms |
| 5 | Mobile Hotspot | Six operations with exact API/capability matrix; corrected "any app" claim |
| 6 | Packaging & Signing | D6/D7 corrected; MSIX not presumed for Native WFD/RFCOMM; EV not universal |
| 5/7 | TLS Session Tickets | Removed all residual M0 ticket references; PSK fully deferred |
| 8 | Discovery Terminology | Timestamp=stale filter, nonce=freshness, TLS=trusted identity |
| 9 | Status Terminology | Consistent labels; defined evidence per status |
| 10 | Editorial | Fixed duplicates, references, tables, labels |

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
| RFC 6762 (mDNS) | https://www.rfc-editor.org/rfc/rfc6762 |
| RFC 6763 (DNS-SD) | https://www.rfc-editor.org/rfc/rfc6763 |
| RfcommServiceProvider.StartAdvertising | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider.startadvertising |
| RfcommDeviceService.FromIdAsync | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommdeviceservice.fromidasync |
| Send/receive files with RFCOMM | https://learn.microsoft.com/en-us/windows/apps/develop/devices-sensors/send-or-receive-files-with-rfcomm |
| MSIX signing overview | https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview |
| Microsoft Store publishing FAQ | https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store |
| RFC 6762 (mDNS) | https://www.rfc-editor.org/rfc/rfc6762 |
| RFC 6763 (DNS-SD) | https://www.rfc-editor.org/rfc/rfc6763 |

---

## Files Changed

| File | Description |
|------|-------------|
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_4.md` | Complete corrected architecture report (V3.4) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_4.md` | This changelog |

---

## Verification Checklist for V3.4 Approval

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

**End of Changelog V3.4**

*This document tracks all mandatory corrections from V3.3 to V3.4. V3.4 represents the final technically corrected architecture baseline for LinkDesk implementation.*