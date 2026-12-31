# LinkDesk Architecture Changelog V3.2

**Version:** 3.2  
**Date:** 2026-12-31  
**Author:** Lead Systems Architect  
**Base:** V3.1 Architecture Report (mandatory technical corrections from official documentation audit)

---

## Summary of Changes

This changelog documents all mandatory technical corrections, clarifications, and improvements made from V3.1 to V3.2 of the LinkDesk Architecture Report. The review was performed against official Microsoft documentation (Microsoft Learn), RFCs, rustls documentation, and Windows SDK headers.

---

## Critical Corrections

### A. Bluetooth Classic RFCOMM — Capability Requirement Corrected

| V3.1 Claim | V3.2 Correction | Evidence |
|------------|-----------------|----------|
| "Critical Question: Whether `bluetooth` capability is strictly required for unpackaged apps" | **Corrected:** Microsoft's `Windows.Devices.Bluetooth` namespace documentation explicitly states: **"Packaged applications must declare the `bluetooth` capability. Unpackaged desktop applications can access Bluetooth without a manifest declaration."** | [Windows.Devices.Bluetooth namespace](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| "RfcommServiceProvider page shows 'App capabilities: bluetooth' — must validate if unpackaged works" | **Corrected:** The `bluetooth` capability in `Package.appxmanifest` is **only required for packaged applications (MSIX)**. Unpackaged desktop applications (standard EXE) can access Bluetooth WinRT APIs without a manifest declaration. | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) — explicitly distinguishes packaged vs. unpackaged |
| D3 status: "Approved with conditions" (capability validation) | **D3 Updated:** "Approved" — capability requirement does not apply to unpackaged Tauri. Physical RFCOMM validation remains mandatory. | |

**Impact:** D3 decision changed from "Approved with conditions" to **"Approved"**. Physical RFCOMM validation remains mandatory, but MSIX packaging is NOT required for Bluetooth access.

---

### B. Bluetooth Discovery — Classic vs BLE Separated

| V3.1 Issue | V3.2 Correction |
|------------|-----------------|
| Transport table: Classic RFCOMM discovery via SDP (`RfcommDeviceService`) | **Confirmed** — Classic RFCOMM uses Windows device enumeration + SDP via `RfcommDeviceService` |
| Discovery section: Used `BluetoothLEAdvertisementPublisher`/`Watcher` for Bluetooth | **Corrected:** Separated into two distinct mechanisms: |
| | **Classic Bluetooth (RFCOMM):** Windows device enumeration + SDP via `RfcommDeviceService`/`RfcommServiceProvider`/`StreamSocket` |
| | **Bluetooth Low Energy (GATT):** `BluetoothLEAdvertisementPublisher` / `BluetoothLEAdvertisementWatcher` / GATT services |
| | **Rule:** Do not combine the two mechanisms or imply BLE advertising discovers a Classic RFCOMM service. |

---

### C. Native Wi-Fi Direct — Function Signatures and Privileges Corrected

| V3.1 Issue | V3.2 Correction | Evidence |
|------------|-----------------|----------|
| `WFDOpenHandle` shown with 4 parameters in Rust example | **Corrected:** Documented C signature has **3 parameters**: `DWORD WFDOpenHandle(DWORD dwClientVersion, PDWORD pdwNegotiatedVersion, PHANDLE phClientHandle)` | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| "Admin privileges often required" stated as fact | **Corrected:** "Privilege requirements must be verified on hardware — do not assume Administrator is mandatory without testing" | Must test both normal and elevated execution |
| General WLAN functions (`WlanEnumInterfaces`) previously conflated with WFD | **Already corrected in V3.1** — WFD* family is separate from general WLAN functions |
| `windows-rs` bindings assumed to map C signatures directly | **Added:** Must verify exact generated `windows-rs` bindings against selected crate version |

---

### D. WinRT Wi-Fi Direct Packaging Claims — Reassessed

| V3.1 Claim | V3.2 Correction |
|------------|-----------------|
| "WinRT Wi-Fi Direct requires MSIX" stated broadly | **Reassessed:** Distinguish: UWP / Packaged Win32 (requires MSIX + Proximity capability) vs Unpackaged Win32/Tauri (WinRT APIs may or may not work — unverified). |
| | **Rule:** Do not generalize from one WinRT API's capability requirements to all Wi-Fi Direct APIs. If evidence is ambiguous, mark the specific API as unverified rather than declaring all WinRT WFD APIs fail in unpackaged applications. |
| | Native WFD (`wlanapi.h` WFD*) and WinRT WFD remain separate implementation options. |

---

### E. Mobile Hotspot — Six Distinct Operations with Different Requirements

| V3.1 Issue | V3.2 Correction | Evidence |
|------------|-----------------|----------|
| "All tethering APIs restricted to mobile operator apps" | **Corrected:** `CreateFromConnectionProfile` docs state: "Any app can create the manager using this method. The call requires the `wiFiControl` device capability..." | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |
| Four operations previously listed | **Expanded to six distinct operations** with separate requirements: |
| | 1. Detect hotspot — NetworkInformation/mDNS — No capability ✅ |
| | 2. Connect to hotspot — Standard TCP/mDNS — No capability ✅ |
| | 3. Create tethering manager — `CreateFromConnectionProfile` — `wiFiControl` ❌ |
| | 4. Start tethering — `StartTetheringAsync` — `wiFiControl` (restricted) ❌ |
| | 5. Configure access point — `ConfigureAccessPointAsync` — `wiFiControl` (restricted) ❌ |
| | 6. Stop tethering — `StopTetheringAsync` — `wiFiControl` (restricted) ❌ |
| | **Manual activation remains M0 approach.** |

---

### F. TLS 1.3 Resumption — Custom Ticket Design Removed, PSK Deferred

| V3.1 Issue | V3.2 Correction |
|------------|-----------------|
| PSK resumption proposed with custom ticket encryption `HKDF(sk_S, "linkdesk-ticket-key-v1")` | **Removed:** Custom ticket encryption design removed from M0 architecture. |
| PSK resumption proposed with fallback to full TLS | **Decision:** **Full mutual TLS for M0. PSK resumption deferred entirely.** |
| Application-layer ticket verification proposed as substitute | **Removed:** No custom ticket design, no application-layer ticket verification in M0. |
| | **M0 Design:** Full mutual TLS handshakes only. Session establishment < 1s on LAN. PSK resumption deferred to post-M0 using rustls built-in APIs. |
| | **Removed:** `HKDF(sk_S, "linkdesk-ticket-key-v1")` custom ticket encryption design. |

---

### G. rustls 0.23 Exporter API — SAS Example Corrected

| V3.1 Code | V3.2 Correction | Evidence |
|-----------|-----------------|----------|
| `export_keying_material(label, context, length)` | **Corrected:** rustls 0.23+ API is `export_keying_material(output, label, context)` — output buffer first, context is `Option<&[u8]>` | [rustls ConnectionCommon](https://docs.rs/rustls/latest/rustls/struct.ConnectionCommon.html) |
| ```rust<br>let sas_bytes = tls_connection.export_keying_material(<br>    b"EXPORTER-Keying-Material",<br>    b"linkdesk-sas-v1",<br>    32<br>);``` | **Corrected:** ```rust<br>let mut sas_bytes = [0u8; 32];<br>tls_connection.export_keying_material(<br>    &mut sas_bytes,                    // output buffer (first)<br>    b"EXPORTER-Keying-Material",       // label<br>    Some(b"linkdesk-sas-v1"),          // context: Option<&[u8]><br>);``` | [rustls docs](https://docs.rs/rustls/latest/rustls/struct.ConnectionCommon.html) |
| | **Requirements met:** Valid exporter label, explicit versioned context, invoked after handshake, output buffer handled correctly, ~19.93 bits entropy retained. |

---

### H. SendInput and UIPI — False Detection Claims Removed

| V3.1 Claim | V3.2 Correction | Evidence |
|------------|-----------------|----------|
| "`GetLastError() == ERROR_ACCESS_DENIED` reliably detects UIPI" | **Removed:** Microsoft explicitly states: **neither the `SendInput` return value nor `GetLastError` identifies UIPI as the cause of failure.** | [SendInput](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput) |
| | **Replacement:** Document that `SendInput` can fail because of UIPI. Do not claim definitive UIPI-specific runtime detection. Treat incomplete delivery as failure requiring safe recovery. Keep elevated apps, UAC, Secure Desktop outside supported initial scope. |

---

### I. Disconnect Safety — Receiver-Side Cleanup Mandatory

| V3.1 Design | V3.2 Correction |
|-------------|-----------------|
| Sender sends KEYUP/MOUSEUP after disconnect | **Corrected:** Cannot be relied upon when network connection has already failed. |
| | **New Design:** |
| | 1. Receiver tracks all remotely held keys and mouse buttons. |
| | 2. On socket closure, heartbeat timeout, session invalidation, or process shutdown, receiver **locally releases all tracked remote inputs**. |
| | 3. Receiver has an **independent watchdog**. |
| | 3. Sender also stops capture and clears local session state. |
| | 4. Input state must never leak into a subsequent peer session. |
| | 5. Test abrupt Wi-Fi loss, application termination, laptop sleep, process crash. |

---

### J. Input Hooks and Cursor Handoff — Explicit Specification

| V3.1 | V3.2 Additions |
|------|----------------|
| Basic hook structure | **Explicitly specified:** |
| | - Dedicated hook thread with Windows message loop (`GetMessage`/`DispatchMessage`) |
| | - Minimal, non-blocking low-level hook callbacks |
| | - Immediate handoff from callback to worker queue (lock-free mpsc) |
| | - Hook health monitoring and recovery |
| | - Filtering injected events to avoid recapture loops |
| | - Preservation of keyboard and mouse button transitions |
| | - Coalescing only safe mouse movement events |
| | - Boundary detection and cursor clamping |
| | - Correct mapping across different screen resolutions and DPI |
| | - Return transition from secondary to main |
| | - Emergency local hotkey (`Ctrl+Alt+Shift+L`) |
| | - Receiver-side release of held inputs (independent watchdog) |
| | **Do not overstate reliability or latency of low-level hooks.** |

---

## Milestone Architecture Corrections

| V3.1 | V3.2 Correction |
|------|-----------------|
| M0.1: Raw TLS accepts arbitrary self-signed certs | **Clarified:** M0.1 raw TLS accepts self-signed certs only for isolated connectivity experiments. No input forwarding. |
| M0.2: PSK Session Resumption | **Removed:** M0.2 uses **full mutual TLS with cert verification**. Reconnect uses **full handshake**. PSK removed from M0 acceptance criteria. |
| M0.3: Wi-Fi Direct validation | **Independent:** Validates manual hotspot, Native WFD, Ethernet independently. |
| M0.4: Bluetooth validation | **Updated:** Test unpackaged RFCOMM works (no MSIX required). |
| Optional transports | **Explicit:** Optional transports must not be falsely described as implemented or supported. Core Wi-Fi LAN and optional transport gates separate. |
| M0.5: Must include | Revocation, receiver-side held-input release, safe reconnect, transport handoff. |

---

## Decision Table Updates (D1–D7)

| Decision | V3.1 Status | V3.2 Status | Change |
|----------|-------------|-------------|--------|
| **D1**: Wi-Fi Direct | Approved with conditions | **Approved with conditions** | Native WFD APIs exist; privilege validation required |
| **D2**: Hotspot manual | Approved | **Approved** | Programmatic control requires restricted capability + mobile operator approval |
| **D3**: Bluetooth RFCOMM | Approved with conditions | **Approved** | Unpackaged desktop apps do not require manifest capability per Microsoft docs; physical validation remains |
| **D4**: Windows 11 only | Approved | **Approved** | No change |
| **D5**: CBOR | Approved | **Approved** | No change |
| **D6**: Packaging | Deferred | **Deferred** | Depends on D1/D3 validation |
| **D7**: Code signing | Deferred | **Deferred** | EV not universally required for MSIX |

---

## Removed / Deferred Items (Updated)

| Item | V3.1 Status | V3.2 Status | Reason |
|------|-------------|-------------|--------|
| PSK resumption for M0 | Deferred | **Removed from M0** | Full mutual TLS for M0; PSK deferred to post-M0 |
| Custom ticket encryption (`HKDF(sk_S, "linkdesk-ticket-key-v1")`) | Proposed | **Removed** | Not part of M0 architecture |
| Wi-Fi Direct programmatic (WinRT) | Not in M0 | **Not in M0** | Requires MSIX + Proximity capability |
| Hotspot programmatic control | Not in M0 | **Not in M0** | Restricted capability + mobile operator approval |
| BLE GATT implementation | Deferred | **Deferred** | RFCOMM preferred |
| MSIX packaging decision | Deferred | **Deferred** | Depends on D1/D3 hardware validation |
| Custom ticket encryption design | Proposed | **Removed** | Not part of M0 |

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

---

## Files Changed

| File | Description |
|------|-------------|
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_2.md` | Complete corrected architecture report (V3.2) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_2.md` | This changelog |

---

## Verification Checklist for V3.2 Approval

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

**End of Changelog V3.2**

*This document tracks all mandatory corrections from V3.1 to V3.2. V3.2 represents the technically corrected architecture baseline for LinkDesk implementation.*