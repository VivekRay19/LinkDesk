# LinkDesk Architecture Changelog V3.1

**Version:** 3.1  
**Date:** 2026-12-31  
**Author:** Lead Systems Architect  
**Base:** V3 Architecture Report (independent review corrections applied)

---

## Summary of Changes

This changelog documents all technical corrections, clarifications, and improvements made from V3 to V3.1 of the LinkDesk Architecture Report. The review was performed independently against official Microsoft documentation (Microsoft Learn), RFCs, and Rust crate specifications.

---

## Critical Corrections

### 1. Wi-Fi Direct Native APIs — **FUNDAMENTAL CORRECTION**

| V3 Claim | V3.1 Correction | Evidence |
|----------|-----------------|----------|
| "Native WLAN API alternative: `WlanEnumInterfaces`, `WlanGetAvailableNetworkList`" | **Incorrect** — These are general WLAN management functions, **not Wi-Fi Direct** | [wlanapi.h header](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) lists separate WFD* functions |
| | **Actual Native Wi-Fi Direct APIs:** `WFDOpenHandle`, `WFDStartOpenSession`, `WFDCloseSession`, `WFDCloseHandle`, `WFDCancelOpenSession`, `WFDOpenLegacySession`, `WFDUpdateDeviceVisibility`, `WFD_OPEN_SESSION_COMPLETE_CALLBACK` | [wlanapi.h Functions](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) — "WFDCancelOpenSession... WFDCloseHandle... WFDCloseSession... WFDOpenHandle... WFDOpenLegacySession... WFDStartOpenSession... WFDUpdateDeviceVisibility" |
| | **Key Requirement:** `WFDStartOpenSession` connects to device **"previously paired through the Windows Pairing experience"** | [WFDStartOpenSession](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdstartopensession) — "Starts an on-demand connection to a specific Wi-Fi Direct device, which has been previously paired through the Windows Pairing experience" |

**Impact:** V3 incorrectly conflated general WLAN management with Wi-Fi Direct. The actual Native Wi-Fi Direct APIs are the `WFD*` family in `wlanapi.h`, not `WlanEnumInterfaces`/`WlanGetAvailableNetworkList`. Windows Pairing is a **mandatory prerequisite** before `WFDStartOpenSession` can be called.

---

### 2. Bluetooth RFCOMM Capability — **VERIFIED REQUIREMENT**

| V3 Claim | V3.1 Correction | Evidence |
|----------|-----------------|----------|
| "Critical Question: Whether `bluetooth` capability is strictly required for unpackaged apps" | **Verified Requirement:** RfcommServiceProvider page explicitly lists "App capabilities: bluetooth" | [RfcommServiceProvider](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider) — Windows requirements → App capabilities: `bluetooth` |
| | **Bluetooth capability page:** "You must declare the 'bluetooth' capability in Package.appxmanifest" | [Bluetooth - Windows apps](https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth) — "You must declare the 'bluetooth' capability in Package.appxmanifest" |
| | **Critical Unknown:** Whether WinRT enforces this for unpackaged desktop apps using `windows-rs` | **Must validate on hardware** — unpackaged apps have no Package.appxmanifest |

**Impact:** D3 decision now "Approved with conditions" — must validate on hardware whether unpackaged Tauri can use RFCOMM without MSIX packaging.

---

### 3. Mobile Hotspot — **Four Distinct Operations Clarified**

| V3 Claim | V3.1 Correction | Evidence |
|----------|-----------------|----------|
| "WinRT NetworkOperatorTetheringManager requires restricted capability" | **Confirmed** — but now distinguished four separate operations | [NetworkOperatorTetheringManager](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager) — "This functionality is available only to mobile operator apps and UWP apps given privileged access by mobile network operators" |
| | **Four operations with different requirements:** | |
| | 1. Detect hotspot → NetworkInformation/mDNS → No capability | |
| | 2. Connect to hotspot → Standard TCP/mDNS → No capability | |
| | 3. Start hotspot programmatically → StartTetheringAsync → `wiFiControl` (restricted) | |
| | 4. Configure/stop hotspot → NetworkOperatorTetheringManager → `wiFiControl` (restricted) | |
| | **Legacy `netsh hostednetwork` deprecated** — not a replacement for modern Mobile Hotspot | [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) — WlanHostedNetwork* functions marked as legacy |

**Impact:** D2 confirmed "Approved" — manual activation only for M0. Programmatic control requires MSIX + restricted capability + mobile operator approval.

---

### 4. TLS 1.3 Resumption — **CONTRADICTION RESOLVED**

| V3 Contradiction | V3.1 Resolution | Evidence |
|------------------|-----------------|----------|
| "PSK resumption does NOT repeat certificate verification" AND "VERIFY: peer certificate matches stored fingerprint after resumption" | **Fixed:** TLS 1.3 PSK resumption **does not exchange certificates**. Identity binding via ticket encryption key. Application-layer verifies ticket contents. | [RFC 8446 Section 2.2](https://www.rfc-editor.org/rfc/rfc8446#section-2.2) — PSK resumption: ClientHello with `psk_identity`, ServerHello with `pre_shared_key`, no Certificate/CertificateVerify messages |
| | **New Design:** Identity binding via ticket encryption key (derived from `sk_S`). Application-layer verifies ticket contents (peer_id, expiry, rotation counter). | [RFC 8446 Section 4.2.11](https://www.rfc-editor.org/rfc/rfc8446#section-4.2.11) — Pre-Shared Key Extension |
| | **Fallback:** If safe resumption uncertain → **Full mutual TLS for M0, defer PSK to post-M0** | Pragmatic approach for v1.0 |

**Impact:** Security protocol section completely redesigned. V3's contradictory "check certificate after resumption" removed. Clear fallback path defined.

---

### 5. M0 Milestone Dependencies — **RESOLVED**

| V3 Issue | V3.1 Resolution |
|----------|-----------------|
| M0.1 expects TLS sessions; M0.2 introduces pairing/trust | **M0.1:** Raw TLS (self-signed certs accepted, no auth) — establishes connectivity only<br>**M0.2:** Mutual TLS with cert verification + pairing + SAS → `trusted_devices` populated<br>**M0.3+:** Router-free, Bluetooth, resilience |
| Wi-Fi Direct/Bluetooth blocking core development | **Optional transports** — core Wi-Fi LAN development proceeds independently. Separate gates for each transport. |

---

## Technical Clarifications

### 6. Wi-Fi Direct Two-Layer Pairing Model

| Layer | Mechanism | Purpose |
|-------|-----------|---------|
| **OS Layer** | Windows Pairing dialog (PIN/confirmation) | Authorizes WFD session via `WFDStartOpenSession` |
| **App Layer** | TLS 1.3 mutual auth + SAS | Establishes cryptographic trust for input forwarding |

**Both layers mandatory.** Windows Pairing enables the radio link; LinkDesk pairing authorizes input forwarding.

---

### 7. PSK Resumption Identity Binding — Corrected Design

| Component | Mechanism |
|-----------|-----------|
| Device Identity | Ed25519 keypair → self-signed X.509 cert |
| Initial Handshake | Full mutual TLS with certs + CertificateVerify |
| Session Ticket | Encrypted with `HKDF(sk_S, "ticket-key")` |
| PSK Resumption | Ticket presented → PSK derived → **no cert exchange** |
| Identity Binding | Ticket encryption key derived from `sk_S` |
| Re-verification | Application-layer: decrypt ticket, verify `peer_id`, expiry, rotation counter |

**No certificate exchanged during PSK resumption.** Identity bound via ticket encryption key.

---

## Decision Table Updates (Section 20)

| Decision | V3 Status | V3.1 Status | Change |
|----------|-----------|-------------|--------|
| D1: Wi-Fi Direct | ⏳ Pending validation | **Approved with conditions** | Native WFD APIs exist; must validate on hardware with Admin + Windows Pairing |
| D2: Hotspot manual | ✅ Decided | **Approved** | Confirmed: programmatic control requires restricted capability + mobile operator approval |
| D3: Bluetooth RFCOMM | ✅ Decided | **Approved with conditions** | Capability requirement verified; must test unpackaged |
| D4: Windows 11 only | ✅ Decided | **Approved** | No change |
| D5: CBOR | ✅ Decided | **Approved** | No change |
| D6: Packaging | ⏳ Deferred | **Deferred** | Depends on D1 (WinRT) and D3 (capability) |
| D7: Code signing | ⏳ Deferred | **Deferred** | Depends on D6 |

---

## Removed / Deferred Items

| Item | V3 Status | V3.1 Status | Reason |
|------|-----------|-------------|--------|
| PSK resumption for M0 | ⚠️ Proposed | **Deferred** | Contradiction in V3; full mutual TLS for M0; PSK post-M0 |
| Wi-Fi Direct programmatic (WinRT) | ⚠️ Prototype | ❌ Not in M0 | Requires MSIX + Proximity capability |
| Hotspot programmatic control | ⚠️ Prototype | ❌ Not in M0 | Restricted capability + mobile operator approval |
| BLE GATT implementation | ⏸️ Deferred | ⏸️ Deferred | RFCOMM preferred |
| MSIX packaging decision | ⏳ Deferred | ⏳ Deferred | Depends on D1/D3 hardware validation |

---

## Documentation References Added/Updated

| Topic | URL |
|-----|-----|
| WFDStartOpenSession | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdstartopensession |
| wlanapi.h Functions | https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/ |
| NetworkOperatorTetheringManager | https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager |
| RfcommServiceProvider capability | https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth.rfcomm.rfcommserviceprovider |
| Bluetooth capability | https://learn.microsoft.com/en-us/windows/uwp/devices-sensors/bluetooth |
| RFC 8446 TLS 1.3 | https://www.rfc-editor.org/rfc/rfc8446 |
| RFC 8446 Section 2.2 (PSK) | https://www.rfc-editor.org/rfc/rfc8446#section-2.2 |
| RFC 8446 Section 4.2.11 (PSK Extension) | https://www.rfc-editor.org/rfc/rfc8446#section-4.2.11 |
| RFC 8446 Section 7.5 (Exporter) | https://www.rfc-editor.org/rfc/rfc8446#section-7.5 |

---

## Files Changed

| File | Description |
|------|-------------|
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_1.md` | Complete corrected architecture report (V3.1) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_1.md` | This changelog |

---

## Verification Checklist for V3.1 Approval

Before development begins, the following must be confirmed:

- [ ] **D1 Wi-Fi Direct Native WFD validation** on both HP Victus 15 and Acer Swift Go 14 (Section 4.6)
- [ ] **D3 Bluetooth RFCOMM capability test** on both laptops (unpackaged Tauri)
- [ ] **Hotspot manual activation tested** (subnet detection, mDNS discovery)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **PSK resumption decision**: Full mutual TLS for M0 confirmed

---

**End of Changelog V3.1**

*This document tracks all changes from V3 to V3.1. V3.1 represents the technically verified architecture baseline for LinkDesk implementation.*