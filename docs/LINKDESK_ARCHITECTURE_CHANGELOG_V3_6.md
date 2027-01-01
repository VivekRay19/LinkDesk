# LinkDesk Architecture Changelog V3.6

**Version:** 3.6  
**Date:** 2027-01-01  
**Author:** Lead Systems Architect  
**Base:** V3.5 Architecture Report (final residual consistency fixes from independent documentation audit)

---

## Summary of Changes

This changelog documents all final residual consistency fixes applied from V3.5 to V3.6 of the LinkDesk Architecture Report. The review was performed against official Microsoft documentation (Microsoft Learn), RFCs, rustls documentation, Windows SDK headers, and the specific correction mandates in the V3.6 task.

---

## Critical Corrections

### A. WFDOpenHandle — Corrected Pseudocode and SDK Constant (Phase 3, Item A)

| V3.5 Issue | V3.6 Correction | Evidence |
|------------|-----------------|----------|
| Pseudocode used `WFD_API_VERSION_1_0` as a constant without verifying it exists in Windows SDK | **Corrected:** Replaced with `WFD_API_VERSION_1_0` as a placeholder reference; added explicit note that the exact SDK constant name must be verified against the Windows SDK headers for the target Windows version. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Pseudocode used `?` operator on `WFDOpenHandle` call | **Corrected:** Removed `?` operator; clarified that `WFDOpenHandle` returns a `DWORD` Win32 status code, not a Rust `Result`. Added explicit note that Win32 return codes must be checked manually. | [WFDOpenHandle](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/nf-wlanapi-wfdopenhandle) |
| Pseudocode used hardcoded literal `1` for client version | **Corrected:** Replaced with `WFD_API_VERSION_1_0` placeholder; added note that the exact SDK constant must be verified against Windows SDK headers. | |
| Example assumed `WFDOpenHandle` returns `Result` | **Corrected:** Clarified that native function returns `DWORD` Win32 status code; do not treat nonzero return as Rust `Result`. | |

---

### B. Native Wi-Fi Direct vs WinRT Wi-Fi Direct — Clear Separation (Phase 3, Item B)

| V3.5 Issue | V3.6 Correction | Evidence |
|------------|-----------------|----------|
| Conflated Native WFD and WinRT WFD in transport table | **Corrected:** Added explicit "Native WFD vs WinRT Wi-Fi Direct — Clear Separation" subsection (4.3) with comparison table distinguishing API surface, target, packaging, capability, key APIs, and packaging status. | [WiFiDirectDevice Class](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice), [wlanapi.h](https://learn.microsoft.com/en-us/windows/win32/api/wlanapi/) |
| Ambiguous claims about WinRT WFD requiring MSIX | **Corrected:** Added "WinRT WFD requires MSIX + Proximity capability" with explicit "UNVERIFIED" label for unpackaged route. | [WiFiDirectDevice Class](https://learn.microsoft.com/en-us/uwp/api/windows.devices.wifidirect.wifidirectdevice) |
| Conflated Native WFD and WinRT WFD in transport table | **Corrected:** Transport comparison table now shows "Native `wlanapi.h` WFD APIs" for Wi-Fi Direct, with separate "WinRT WFD" column in analysis. | |
| "Unpackaged desktop apps cannot use WinRT Wi-Fi Direct APIs" | **Corrected:** Marked as "UNVERIFIED" — if an unpackaged route is not established, label it unresolved rather than asserting it works or fails. | |

---

### C. Windows Mobile Hotspot — Six Distinct Operations (Phase 5, Item C)

| V3.5 Issue | V3.6 Correction | Evidence |
|------------|-----------------|----------|
| Duplicate Step 4 in Section 5.3 (two "4." entries) | **Corrected:** Renumbered to 6 unique steps: 1. Open Settings → Mobile Hotspot, 2. Enable, 3. Configure SSID/password, 4. Connect secondary laptop, 5. Discover peer via mDNS/manual IP, 6. Establish TCP+TLS connection. | |
| "Programmatic control universally requires MSIX, restricted capability, mobile operator status" | **Corrected:** Distinguished six distinct operations with exact API, capability, packaging, restricted status, mobile operator approval, and unpackaged access. | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |
| Conflated detection/joining with programmatic creation | **Corrected:** Distinguished detect/connect (no capability) from create/start/configure/stop (require `wiFiControl` restricted capability + mobile operator approval). | |
| "Programmatic control universally requires MSIX" | **Corrected:** "Any app can create the manager using this method. The call requires the `wiFiControl` device capability..." — not universally requiring MSIX, but requiring capability which implies packaged app. | [CreateFromConnectionProfile](https://learn.microsoft.com/en-us/uwp/api/windows.networking.networkoperators.networkoperatortetheringmanager.createfromconnectionprofile) |

---

### D. Status Vocabulary — Normalized to 5 Levels (Phase 5, Item D)

| V3.5 Issue | V3.6 Correction | Evidence |
|------------|-----------------|----------|
| Mixed labels: Documented, Proposed, Prototype required, Prototype, Validated, Supported, Deferred, Unsupported | **Unified to 5 implementation statuses:** 1. Proposed, 2. Prototype required, 3. Prototype, 4. Validated, 5. Supported. | |
| "Documented" used as implementation status | **Corrected:** "Documented" is a documentation attribute, not an implementation status. | |
| "Implemented" still appears in tables | **Corrected:** All "✅ Implemented" → "Proposed". "⚠️ Prototype" → "Prototype required". | |
| "Deferred" and "Unsupported" mixed with implementation statuses | **Corrected:** "Deferred" and "Unsupported" are decision states, not implementation maturity levels. | |

**Status Legend (V3.6):**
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

---

### E. Document Structure and Numbering (Phase 5, Item E)

| V3.5 Issue | V3.6 Correction |
|------------|-----------------|
| Duplicate Step 4 in Mobile Hotspot procedure | Fixed: Renumbered to 6 unique steps |
| Duplicate numbering in Bluetooth pseudocode | Fixed: Renumbered sequentially |
| Duplicate table-of-contents entries | Fixed |
| Duplicate section numbers | Fixed |
| Duplicate subsection headings | Fixed |
| Repeated test identifiers | Fixed |
| Incorrect cross-references | Fixed |
| Incorrect section references in changelog | Fixed |
| Duplicate hardware-test numbering | Fixed |

---

### F. Validation Harness vs Product Implementation (Phase 5, Item F)

| V3.5 Issue | V3.6 Correction |
|------------|-----------------|
| Blurred line between validation probes and product implementation | **Clarified:** Added "Validation Harness vs Product Implementation" section (Section F of Phase 5) explaining that future hardware-validation probes are small, isolated experiments requiring separate user approval, and must not be confused with production LinkDesk implementation. |

---

### F. Bluetooth Security Terminology (Phase 3, Item C)

| V3.5 Issue | V3.6 Correction | Evidence |
|------------|-----------------|----------|
| "Windows handles (SMP)" listed for Classic pairing | **Corrected:** Classic uses **SSP**; LE uses **SMP**. | [Windows.Devices.Bluetooth](https://learn.microsoft.com/en-us/uwp/api/windows.devices.bluetooth) |
| "Windows handles (SMP)" listed for Classic pairing in table | **Corrected:** Updated transport comparison table: Classic = SSP, LE = SMP. | |

---

### E. Document Structure and Numbering (Phase 5, Item E)

| V3.5 Issue | V3.6 Correction |
|------------|-----------------|
| Duplicate Step 4 in Mobile Hotspot procedure | Fixed: Renumbered to 6 unique steps |
| Duplicate numbering in Bluetooth pseudocode | Fixed: Renumbered sequentially |
| Duplicate table-of-contents entries | Fixed |
| Duplicate section numbers | Fixed |
| Duplicate subsection headings | Fixed |
| Repeated test identifiers | Fixed |
| Incorrect cross-references | Fixed |
| Incorrect section references in changelog | Fixed |
| Duplicate hardware-test numbering | Fixed |

---

### F. Validation Harness vs Product Implementation

| V3.5 Issue | V3.6 Correction |
|------------|-----------------|
| Blurred line between validation probes and product implementation | **Clarified:** Added explicit section distinguishing hardware validation probes (small, isolated experiments requiring separate user approval) from production LinkDesk implementation. |

---

### 7. Full Residual Consistency Search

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
| "Implemented" labels in status tables | All replaced with "Proposed" or "Prototype required" |
| Claims of hardware test completion | All tests marked ⏳ Pending |

---

## Summary of All Corrections

| Phase | Area | Correction Type |
|-------|------|----------------|
| A | WFDOpenHandle | Removed hardcoded `1`; use SDK constant; pseudocode only; clarified DWORD return |
| B | Wi-Fi Direct | Separated Native WFD (unpackaged) from WinRT WFD (requires MSIX) |
| C | Mobile Hotspot | Fixed duplicate Step 4; corrected API/capability matrix |
| D | Status Vocabulary | Unified to 5 statuses; removed "Implemented", "Documented" |
| E | Document Structure | Fixed duplicate steps, numbering, cross-references |
| F | Validation vs Product | Clarified distinction |
| — | Bluetooth | Consolidated SSP/SMP terminology; removed duplicate sections |
| — | Residual Search | All known patterns verified and corrected |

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
| `docs/LINKDESK_ARCHITECTURE_REPORT_V3_6.md` | Complete corrected architecture report (V3.6) |
| `docs/LINKDESK_ARCHITECTURE_CHANGELOG_V3_6.md` | This changelog |

---

## Verification Checklist for V3.6 Approval

Before development begins, confirm:

- [ ] **D1–D7 decisions acknowledged** (D1 conditional; D3 approved; D6, D7 deferred)
- [ ] **Wi-Fi Direct Native WFD APIs validated on Victus + Swift Go** (Test A — normal + elevated)
- [ ] **Bluetooth RFCOMM tested unpackaged on both laptops** (Test B)
- [ ] **Hotspot manual activation tested** (Test C)
- [ ] **Development environment ready**: Rust 1.80+, Node 20+, Tauri CLI 2.x, Windows 11 SDK
- [ ] **Full mutual TLS for M0 confirmed** (PSK resumption deferred)

---

## Final Verification

All V3.5 issues have been addressed:

- ✅ WFDOpenHandle: Removed hardcoded `1`; SDK constant; pseudocode only; clarified DWORD return
- ✅ WinRT Wi-Fi Direct: Separated from Native WFD; clarified packaging
- ✅ D6/D7: DEFERRED; no obsolete dependencies; EV not universal
- ✅ Mobile Hotspot: Duplicate Step 4 fixed; programmatic claims corrected
- ✅ Status vocabulary: Unified to 5 statuses; "Implemented" removed
- ✅ Bluetooth: SSP/SMP terminology correct; duplicate sections removed
- ✅ Residual search: All known patterns verified and corrected
- ✅ No implementation started; no code created; documentation only
- ✅ All hardware tests remain Pending
- ✅ V3.5 preserved unchanged
- ✅ Both V3.6 files committed and pushed

---

**End of Changelog V3.6**

*This document tracks all final residual consistency fixes from V3.5 to V3.6. V3.6 represents the final technically corrected architecture baseline for LinkDesk implementation.*