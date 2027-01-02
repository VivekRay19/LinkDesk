# LinkDesk Architecture Changelog V3.7

**Version:** 3.7  
**Date:** 2027-01-02  
**Author:** Lead Systems Architect  
**Base:** V3.6 Architecture Report (final documentation audit and validation-readiness corrections)

---

## Summary of Changes

This changelog documents all final consistency fixes and corrections applied from V3.6 to V3.7 of the LinkDesk Architecture Report. The review was performed against official Microsoft documentation (Microsoft Learn), RFCs, rustls documentation, Windows SDK headers, and the specific correction mandates in the V3.7 task.

---

## Critical Corrections

### 1. Document Structure and Numbering — Fixed (Phase 3)

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Duplicate Section 3 (Transport Comparison Table appears twice) | **Corrected:** Removed duplicate Section 3. Single Transport Comparison Table at Section 2. | |
| Duplicate TOC entries numbered 11, 12, 13, 14, 15 | **Corrected:** Renumbered TOC sequentially: 1-17 for report sections, 16-17 for appendices. | |
| Duplicate TOC Section 17 | **Corrected:** Removed duplicate; Physical Hardware Validation Plan is Section 16, Implementation Status Audit is Section 16 (renumbered). | |
| Incorrect implementation-status section reference | **Corrected:** Implementation Status Audit is Section 17 (renumbered). | |
| Repeated numbering in Bluetooth pseudocode (steps 1-4 repeated) | **Corrected:** Renumbered pseudocode steps sequentially in Section 5.5. | |
| Repeated numbering in hardware test procedures | **Corrected:** Test A (1-6), Test B (1-4), Test C (1-3), Test D (1-3), Test E (1-3). | |

---

### 2. Status Vocabulary — Corrected (Phase 4)

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Mixed labels: Proposed, Prototype required, Validated, Supported, Deferred, Unsupported | **Unified to 5 implementation-maturity statuses:** 1. Implemented, 2. Validated, 3. Pending, 4. Blocked, 5. Not Started. | |
| "Proposed" used as implementation status | **Corrected:** "Proposed" is an architectural decision, not implementation maturity. | |
| "Prototype required" used as implementation status | **Corrected:** "Prototype required" is a validation requirement, not a maturity level. | |
| "Documented" used as implementation status | **Corrected:** "Documented" is a documentation attribute, not a maturity level. | |
| "Implemented" and "Validated" still appear in tables | **Corrected:** All features marked "Not Started" (no implementation exists). | |
| Decision statuses mixed with implementation statuses | **Corrected:** Separated into Implementation Maturity (5 levels) and Decision Status (4 levels). | |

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

**Evidence Requirements:**
- **Implemented** — Code compiles, runs, passes all tests
- **Validated** — Integration tests pass on both target laptops with internet disabled
- **Pending** — Architecture defined, implementation or hardware validation pending
- **Blocked** — Cannot proceed due to external dependency or validation failure
- **Not Started** — No implementation work has begun

**Repository State:** No application feature is implemented. No transport has been hardware validated. All physical tests remain **Pending**. No production-ready claim is permitted.

---

### 3. Wi-Fi Direct — Contradictions Resolved (Phase 5)

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Contradiction between Section 4.1 and comparison table | **Corrected:** Section 3.1 and 3.3 now consistently separate Native WFD (unpackaged, `wlanapi.h`) from WinRT WFD (requires MSIX + Proximity capability). | [WiFiDirectDevice Class](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice), [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| Contradiction between report and changelog | **Corrected:** Report and changelog now consistently distinguish Native WFD (unpackaged, `wlanapi.h`) from WinRT WFD (requires MSIX + Proximity). | |
| Claim: "All Wi-Fi Direct APIs require MSIX" | **Removed:** Native WFD (`wlanapi.h`) works from unpackaged EXE. | [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| Claim: "Native WFD works without restrictions" | **Corrected:** Privilege requirements UNVERIFIED — must be tested on both laptops. | |
| Claim: "Unpackaged WinRT WFD universally fails" | **Corrected:** Marked UNVERIFIED — exact runtime behavior depends on exact API and deployment. | |

---

### 4. WFDOpenHandle — Corrected Pseudocode and SDK Constant

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Pseudocode used hardcoded `1` for client version | **Corrected:** Removed hardcoded literal. Pseudocode now uses `WFD_API_VERSION_1_0` placeholder with note that exact SDK constant must be verified from Windows SDK headers. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Pseudocode used `?` operator on `WFDOpenHandle` return | **Corrected:** Removed `?` operator. Clarified that `WFDOpenHandle` returns `DWORD` Win32 status code, not Rust `Result`. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Pseudocode used hardcoded literal `1` | **Corrected:** Replaced with `WFD_API_VERSION_1_0` placeholder. Added note that exact SDK constant must be verified against Windows SDK headers. | |
| Example assumed `WFDOpenHandle` returns `Result` | **Corrected:** Clarified native function returns `DWORD` Win32 status code; do not treat nonzero as Rust `Result`. | |

---

### 5. Native Wi-Fi Direct vs WinRT Wi-Fi Direct — Clear Separation

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Conflated Native WFD and WinRT WFD in transport table | **Corrected:** Added explicit "Native Wi-Fi Direct vs WinRT Wi-Fi Direct — Clear Separation" subsection (3.3) with comparison table. | [WiFiDirectDevice Class](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice), [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| Ambiguous claims about WinRT WFD requiring MSIX | **Corrected:** Explicitly stated: Native WFD (`wlanapi.h`) works from unpackaged EXE; WinRT WFD (`Windows.Devices.WiFiDirect`) requires MSIX + `Proximity` capability. | [WiFiDirectDevice Class](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) |
| "Unpackaged WinRT WFD universally fails" | **Corrected:** Marked as UNVERIFIED — exact behavior depends on exact API and deployment. | |
| Conflated Native WFD and WinRT WFD in transport table | **Corrected:** Transport table shows "Native `wlanapi.h` WFD APIs" for Wi-Fi Direct; WinRT WFD analyzed separately in Section 3. | |

---

### 6. Windows Mobile Hotspot — Six Distinct Operations

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Duplicate Step 4 in Section 5.3 (two "4." entries) | **Corrected:** Renumbered to 6 unique steps: 1. Open Settings → Mobile Hotspot, 2. Enable, 3. Configure SSID/password, 4. Connect secondary laptop, 5. Discover peer via mDNS/manual IP, 6. Establish TCP+TLS connection. | |
| "Programmatic control universally requires MSIX, restricted capability, mobile operator status" | **Corrected:** Distinguished six distinct operations with exact API, capability, packaging, restricted status, mobile operator approval, and unpackaged access. | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |
| Conflated detection/joining with programmatic creation | **Corrected:** Distinguished detect/join (no capability) from create/start/configure/stop (require `wiFiControl` restricted capability + mobile operator approval). | |
| "Programmatic control universally requires MSIX" | **Corrected:** "Any app can create the manager using this method. The call requires the `wiFiControl` device capability..." — not universally requiring MSIX, but requiring capability which implies packaged app. | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |

---

### 7. Bluetooth RFCOMM — Corrected Terminology and Pseudocode

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| "Windows handles (SMP)" listed for Classic pairing | **Corrected:** Classic uses **SSP**; LE uses **SMP**. | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| Duplicate Section 6.2 (two subsections both titled "6.2") | **Corrected:** Merged into single Section 5.2 with subsections: "Security Terminology — Corrected" and "Capability Requirement — Clarified". | |
| Repeated correction paragraphs about SSP/SMP | **Removed:** Redundant repeated correction paragraphs consolidated. | |
| Duplicate "Bluetooth Classic vs BLE" tables | **Removed:** Consolidated into single comparison table. | |
| Repeated numbered steps in RFCOMM pseudocode (steps 1-4 repeated) | **Corrected:** Renumbered pseudocode steps sequentially (1-5 for server, 1-5 for client). | |
| Repeated numbered steps in hardware test procedure | **Corrected:** Test B renumbered to steps 1-4. | |
| "Windows handles (SMP)" listed for Classic pairing | **Corrected:** Classic = SSP; LE = SMP. Never describe Classic pairing as SMP. | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |

---

### 8. Windows Mobile Hotspot — Duplicate Step Fixed

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Section 5.3 contained duplicate Step 4 (two "4." entries) | **Corrected:** Renumbered to 6 unique steps: 1. Open Settings → Mobile Hotspot, 2. Enable, 3. Configure SSID/password, 4. Connect secondary laptop, 5. Discover peer via mDNS/manual IP, 6. Establish TCP+TLS connection. | |

---

### 9. Status Vocabulary — Normalized

| V3.6 Issue | V3.7 Correction | Evidence |
|------------|-----------------|----------|
| Mixed labels: Proposed, Prototype required, Validated, Supported, Deferred, Unsupported | **Unified to 5 implementation-maturity statuses:** 1. Implemented, 2. Validated, 3. Pending, 4. Blocked, 5. Not Started. | |
| "Proposed" used as implementation status | **Corrected:** "Proposed" is an architectural decision, not implementation maturity. | |
| "Prototype required" used as implementation status | **Corrected:** "Prototype required" is a validation requirement, not a maturity level. | |
| "Documented" used as implementation status | **Corrected:** "Documented" is a documentation attribute, not a maturity level. | |
| "Implemented" and "Validated" still appear in tables | **Corrected:** All features marked "Not Started" (no implementation exists). | |
| Decision statuses mixed with implementation statuses | **Corrected:** Separated into Implementation Maturity (5 levels) and Decision Status (4 levels). | |

---

### 10. Document Structure and Numbering — Fixed

| V3.6 Issue | V3.7 Correction |
|------------|-----------------|
| Duplicate Section 3 | Removed duplicate Section 3 |
| Duplicate TOC entries 11, 12, 13, 14, 15 | Renumbered sequentially |
| Duplicate TOC Section 17 | Removed duplicate |
| Incorrect implementation-status section reference | Fixed: Implementation Status Audit is Section 17 |
| Repeated numbering in Bluetooth pseudocode | Renumbered sequentially |
| Repeated numbering in hardware test procedures | Renumbered Test A (1-6), Test B (1-4), Test C (1-3), Test D (1-3), Test E (1-3) |
| Duplicate TOC entries 11, 12, 13, 14, 15 | Renumbered sequentially |
| Duplicate TOC Section 17 | Removed duplicate |
| Duplicate section numbers | Fixed |
| Duplicate subsection headings | Fixed |
| Repeated test identifiers | Fixed |
| Incorrect cross-references | Fixed |
| Broken Markdown tables | Fixed |

---

### 10. Validation Harness vs Product Implementation

| V3.6 Issue | V3.7 Correction |
|------------|-----------------|
| Blurred line between validation probes and product implementation | **Clarified:** Added explicit Section 17.7 distinguishing hardware validation probes (small, isolated experiments requiring separate user approval) from production LinkDesk implementation. |

---

### 11. Full Residual Consistency Search

| Search Pattern | Action Taken |
|----------------|--------------|
| `WFDOpenHandle(1` | Replaced all occurrences with pseudocode using SDK constant |
| Arbitrary WFD version values | Replaced with `WFD_API_VERSION_1_0` placeholder |
| "MSIX mandatory" / "MSIX required" blanket claims | Corrected: Native WFD works unpackaged; WinRT WFD requires MSIX |
| "EV certificate mandatory" / "EV required for MSIX" | Corrected: EV not universal for MSIX |
| "MSIX mandatory" blanket claims | Corrected: Native WFD works unpackaged; WinRT WFD requires MSIX |
| "EV certificate universally required" | Corrected: EV not universal for MSIX |
| "D1→D6", "D3→D6" dependency arrows | Removed obsolete dependency claims |
| Duplicate Step 4 in Mobile Hotspot | Renumbered to 6 unique steps |
| Duplicate numbering in Bluetooth pseudocode | Fixed: renumbered sequentially |
| "Classic uses SMP" / "SMP for Classic" | Corrected: Classic=SSP, LE=SMP |
| Residual M0 PSK/session-ticket references | Verified removed from all M0 sections |
| "Implemented" labels in status tables | All replaced with "Not Started" |
| Claims of hardware test completion | All tests marked ⏳ Pending |

---

## Summary of All Corrections

| Phase | Area | Correction Type |
|-------|------|----------------|
| 3 | Document Structure | Fixed duplicate sections, TOC entries, section numbers, test numbering |
| 4 | Status Vocabulary | Unified to 5 implementation + 4 decision statuses; removed "Implemented" |
| 5 | Wi-Fi Direct | Resolved contradictions; separated Native WFD from WinRT WFD |
| 4 | WFDOpenHandle | Fixed pseudocode; removed hardcoded 1; clarified DWORD return |
| 5 | Mobile Hotspot | Fixed duplicate Step 4; corrected API/capability claims |
| 6 | Bluetooth RFCOMM | Corrected SSP/SMP terminology; fixed pseudocode numbering |
| 7 | Mobile Hotspot Procedure | Fixed duplicate Step 4 |
| 8 | Status Vocabulary | Unified to 5 implementation + 4 decision statuses |
| 9 | Document Structure | Fixed all duplicate numbering, cross-references |
| 10 | Validation vs Product | Clarified distinction |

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
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_7.md` | Complete corrected architecture report (V3.7) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_7.md` | This changelog |

---

## Verification Checklist for V3.7 Approval

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

## Final Verification

All V3.6 issues have been addressed:

- ✅ Document structure: Fixed duplicate sections, TOC entries, numbering
- ✅ Status vocabulary: Unified to 5 implementation + 4 decision statuses; "Implemented" removed
- ✅ Wi-Fi Direct: Contradictions resolved; Native WFD vs WinRT WFD separated
- ✅ WFDOpenHandle: Fixed pseudocode; removed hardcoded 1; clarified DWORD return
- ✅ WinRT Wi-Fi Direct: Separated from Native WFD; clarified packaging
- ✅ Mobile Hotspot: Duplicate Step 4 fixed; programmatic claims corrected
- ✅ Status vocabulary: Unified to 5 implementation + 4 decision statuses; "Implemented" removed
- ✅ Bluetooth: SSP/SMP terminology correct; duplicate sections removed
- ✅ Discovery: Corrected RFC references (RFC 6762 mDNS, RFC 6763 DNS-SD)
- ✅ Status vocabulary: Unified to 5 implementation + 4 decision statuses; "Implemented" removed
- ✅ Document structure: Fixed duplicate sections, numbering, cross-references
- ✅ Validation vs Product: Clarified distinction
- ✅ No implementation started; no code created; documentation only
- ✅ All hardware tests remain Pending
- ✅ V3.6 preserved unchanged
- ✅ Both V3.7 files committed and pushed

---

**End of Changelog V3.7**

*This document tracks all final consistency fixes from V3.6 to V3.7. V3.7 represents the final technically corrected and validation-ready architecture baseline for LinkDesk implementation.*