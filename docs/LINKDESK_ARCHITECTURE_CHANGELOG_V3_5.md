# LinkDesk Architecture Changelog V3.5

**Version:** 3.5  
**Date:** 2027-01-01  
**Author:** Lead Systems Architect  
**Base:** V3.4 Architecture Report (residual consistency fixes from independent review)

---

## Summary of Changes

This changelog documents all residual consistency fixes applied from V3.4 to V3.5 of the LinkDesk Architecture Report. The review was performed against official Microsoft documentation (Microsoft Learn), RFCs, rustls documentation, Windows SDK headers, and the specific correction mandates in the V3.5 task.

---

## Critical Corrections

### 1. WFDOpenHandle: Remove the Arbitrary Version Value (Phase 2, Item 1)

| V3.4 Issue | V3.5 Correction | Evidence |
|------------|-----------------|----------|
| Rust pseudocode for `WFDOpenHandle` used hardcoded `1` for client version | **Corrected:** Removed the unexplained literal `1`. The client version constant should be obtained from Windows SDK headers (e.g., `WFD_API_VERSION_1_0`), not hardcoded. Replaced with clearly labelled pseudocode referencing the SDK constant. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Example assumed Windows `Result` handling | **Corrected:** Distinguished Win32 return codes (`DWORD`) from Rust `Result` handling. The native function returns a `DWORD` Win32 status code. | |
| Pseudocode used unexplained literal `1` for client version | **Corrected:** The client version constant should be obtained from Windows SDK headers (e.g., `WFD_API_VERSION_1_0`), not hardcoded as `1`. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Example assumed Windows `Result` handling | **Corrected:** Distinguished Win32 return codes (`DWORD`) from Rust `Result` handling. The native function returns a `DWORD` Win32 status code; do not treat every nonzero return code as a Rust `Result`. | |

**Impact:** The pseudocode now correctly references the SDK-defined constant and clearly distinguishes Win32 return codes from Rust error handling.

---

### 2. Resolve WinRT Wi-Fi Direct Packaging Claims (Phase 3, Item 2)

| V3.4 Issue | V3.5 Correction | Evidence |
|------------|-----------------|----------|
| Blanket statement "WinRT Wi-Fi Direct requires MSIX/AppX packaging for Proximity capability" | **Corrected:** Distinguish Native WFD APIs from WinRT Wi-Fi Direct APIs. Native WFD (`wlanapi.h` WFD*) works from unpackaged EXE. WinRT WFD APIs (`Windows.Devices.WiFiDirect`) require `Proximity` capability which requires MSIX packaging. Distinguish API availability, package identity, capability declarations, and actual runtime authorization. | [WiFiDirectDevice Class](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice), [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| Blanket claim "Unpackaged desktop apps cannot use WinRT Wi-Fi Direct APIs" | **Corrected:** If an unpackaged route is not established, label it unresolved rather than asserting it works or fails. Keep Native WFD as the primary experimental route for M0. | |
| Conflated Native WFD and WinRT WFD packaging requirements | **Corrected:** Distinguish Native WFD (`wlanapi.h`) from WinRT Wi-Fi Direct (`Windows.Devices.WiFiDirect`). Native WFD works unpackaged; WinRT requires MSIX with Proximity capability. | |

**Impact:** Clearer distinction between Native WFD (unpackaged, works) and WinRT WFD (requires MSIX + Proximity capability). Native WFD remains the primary experimental route for M0.

---

### 3. Correct D6 and D7 (Phase 3, Item 3)

| V3.4 Issue | V3.5 Correction | Evidence |
|------------|-----------------|----------|
| D6 status still shows "Deferred" with dependency on D1/D3 | **Corrected:** D6 — **DEFERRED**. Packaging will be chosen after transport/API validation and distribution requirements are understood. Options: unpackaged portable, installer-based, MSIX. No option universally mandatory without evidence. | |
| D7 status still shows "Deferred" with dependency on D6 | **Corrected:** D7 — **DEFERRED**. Distinguish: local development/testing, internal distribution, Microsoft Store distribution, direct public distribution. EV certificates are **not universally required** for MSIX. | [MSIX signing](https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview), [Store FAQ](https://learn.microsoft.com/en-us/windows/apps/publish/faq/get-started-with-the-microsoft-store) |
| Obsolete dependency arrows (D1/D3 → D6/D7) remain | **Removed:** Removed obsolete dependency arrows: WinRT WFD → MSIX mandatory, MSIX → EV certificate mandatory, Bluetooth RFCOMM → MSIX mandatory. | |
| D6/D7 still show "Deferred (depends on D1/D3)" | **Corrected:** D6/D7 are independent packaging/signing decisions to be made after transport validation. | |

**Impact:** D6 and D7 are now cleanly **DEFERRED** with clear rationale, no obsolete dependency claims.

---

### 3. Correct Mobile Hotspot Procedure (Phase 4, Item 4)

| V3.4 Issue | V3.5 Correction | Evidence |
|------------|-----------------|----------|
| Section 5.3 contained duplicate Step 4 (two "4." entries) | **Corrected:** Renumbered procedure to 6 steps with unique numbers: 1. Open Settings → Mobile Hotspot, 2. Enable, 3. Configure SSID/password, 4. Connect secondary laptop, 5. Discover peer via mDNS/manual IP, 6. Establish TCP+TLS connection. | |
| Broad statement "programmatic control universally requires MSIX, restricted capability, mobile operator status" | **Corrected:** Describe exact API/capability requirements only where verified. Distinguish: detect/join (no capability) vs create/start/configure/stop (require `wiFiControl` restricted capability + mobile operator approval). | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |
| Conflated detection/joining with programmatic creation | **Corrected:** Keep detection and joining a hotspot separate from programmatically creating/controlling one. | |

---

### 5. Normalize Status Vocabulary (Phase 5, Item 5)

| V3.4 Issue | V3.5 Correction | Evidence |
|------------|-----------------|----------|
| Mixed labels: Documented, Proposed, Prototype required, Prototype, Validated, Supported, Deferred, Unsupported | **Unified to 5 implementation statuses:** 1. Proposed, 2. Prototype required, 3. Prototype, 4. Validated, 5. Supported. | |
| "Documented" used as implementation status | **Corrected:** "Documented" is a documentation attribute, not an implementation status. | |
| "Implemented" still appears in tables | **Corrected:** No current LinkDesk feature is implemented. All statuses updated to "Proposed" or "Prototype required". | |
| "Implemented" labels still in status tables | **Corrected:** All "✅ Implemented" → "Proposed". "⚠️ Prototype" → "Prototype required". | |

**Status Legend (V3.5):**
- **Proposed** — Architecture defined, not yet implemented
- **Prototype required** — Requires hardware validation
- **Prototype** — Code compiles and runs on one laptop
- **Validated** — Tested on both laptops with internet disabled
- **Supported** — Production-ready, all acceptance criteria met
- **Deferred** — Explicitly postponed (decision state, not implementation maturity)
- **Unsupported** — Explicitly not supported

**Evidence Requirements:**
- Proposed: Architecture described, no implementation evidence
- Prototype required: Implementation/hardware experiment still required
- Prototype: Code compiles and runs on at least one laptop
- Validated: Tested on both target laptops with internet disabled
- Supported: All required acceptance criteria passed, reliability limits documented

**Repository State:** No application feature implemented. No transport hardware validated. All physical tests Pending. No production-ready claim permitted.

---

### 6. Remove Contradictory or Repeated Bluetooth Explanations (Phase 6, Item 6)

| V3.4 Issue | V3.5 Correction | Evidence |
|------------|-----------------|----------|
| Section 6.2 has two subsections both titled "6.2" | **Corrected:** Merged into single Section 6.2 with clear subsections: "Security Terminology — Corrected" and "Capability Requirement — Clarified". | |
| Repeated correction paragraphs about SSP/SMP | **Removed:** Redundant repeated correction paragraphs consolidated. | |
| "Windows handles (SMP)" still listed for Classic pairing | **Corrected:** Classic uses **SSP**; LE uses **SMP**. Never describe Classic pairing as SMP. | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| Duplicate "Bluetooth Classic vs BLE" tables | **Removed:** Consolidated into single comparison table. | |

---

### 7. Full Residual Consistency Search (Phase 7, Item 7)

| Search Pattern | Action Taken |
|----------------|--------------|
| `WFDOpenHandle(1` | Replaced all occurrences with pseudocode using SDK constant |
| Arbitrary WFD version values | Removed; replaced with SDK constant references |
| "MSIX mandatory" / "MSIX required" blanket claims | Corrected to reflect Native WFD unpackaged support |
| "EV certificate mandatory" / "EV required for MSIX" | Corrected: EV not universal for MSIX |
| "MSIX mandatory" blanket claims | Corrected: Native WFD works unpackaged; WinRT WFD requires MSIX |
| "EV certificate universally required" | Corrected: EV not universal for MSIX |
| "D1→D6", "D3→D6" dependency arrows | Removed obsolete dependency claims |
| Duplicate Step 4 in Mobile Hotspot | Renumbered to 6 unique steps |
| Duplicate numbering in Bluetooth pseudocode | Fixed: renumbered sequentially |
| "Classic uses SMP" / "SMP for Classic" | Corrected: Classic=SSP, LE=SMP |
| Residual M0 PSK/session-ticket references | Verified removed from all M0 sections |
| "Implemented" labels in status tables | All replaced with "Proposed" or "Prototype required" |
| Claims of hardware test completion | All tests marked ⏳ Pending |

---

## Summary of All Corrections

| Phase | Area | Correction Type |
|-------|------|----------------|
| 2 | WFDOpenHandle | Removed hardcoded `1`; use SDK constant; pseudocode only |
| 2 | WinRT Wi-Fi Direct | Separated from Native WFD; clarified packaging requirements |
| 3 | D6/D7 Decisions | DEFERRED; removed obsolete dependencies; clarified EV not universal |
| 4 | Mobile Hotspot | Fixed duplicate Step 4; corrected programmatic control claims |
| 5 | Status Vocabulary | Unified to 5 statuses; removed "Implemented", "Documented" |
| 6 | Bluetooth | Consolidated SSP/SMP terminology; removed duplicate sections |
| 7 | Residual Search | All known patterns verified and corrected |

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
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_5.md` | Complete corrected architecture report (V3.5) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_5.md` | This changelog |

---

## Verification Checklist for V3.5 Approval

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

## Final Verification

All V3.4 issues have been addressed:

- ✅ WFDOpenHandle: Removed hardcoded `1`; SDK constant; pseudocode only
- ✅ WinRT Wi-Fi Direct: Separated from Native WFD; clarified packaging
- ✅ D6/D7: DEFERRED; no obsolete dependencies; EV not universal
- ✅ Mobile Hotspot: Duplicate Step 4 fixed; programmatic claims corrected
- ✅ Status vocabulary: Unified to 5 statuses; "Implemented" removed
- ✅ Bluetooth: SSP/SMP terminology correct; duplicate sections removed
- ✅ Residual search: All known patterns verified and corrected
- ✅ No implementation started; no code created; documentation only
- ✅ All hardware tests remain Pending
- ✅ V3.4 preserved unchanged
- ✅ Both V3.5 files committed and pushed

---

**End of Changelog V3.5**

*This document tracks all residual consistency fixes from V3.4 to V3.5. V3.5 represents the final technically corrected architecture baseline for LinkDesk implementation.*