
# UPP ONE — Phase 2 Closure

## 1. Phase Information

- System: UPP ONE
- System Name: Sistem Pengurusan Bersepadu UPP
- Phase: Phase 2 — Correspondence Management
- Final Module: 2.4J — Final Integration
- Closure Date: 2026-12-16
- Master Roadmap: V2.0
- Smart Development Protocol: V1.1
- Status: Development Complete — Pending Pre-Release Verification

## 2. Phase Objective

Provide a structured internal correspondence
management module for the Unit Pembangunan
dan Penyelenggaraan, JAINJ.

The module supports incoming correspondence,
outgoing correspondence, file references,
minutes, PIC assignments, action workflows,
search and correspondence monitoring.

The current application operates using
synthetic correspondence data.

## 3. Completed Development Modules

| Module | Description | Status |
| --- | --- | --- |
| 2.1 | Database Foundation | Complete |
| 2.2 | Backend RPC and Security Foundation | Conditional Closure |
| 2.3 | Application Architecture | Conditional Closure |
| 2.4A | UI Architecture | Complete |
| 2.4B | Correspondence Dashboard | Complete |
| 2.4C | List, Search and Filters | Complete |
| 2.4D | Incoming Correspondence | Complete |
| 2.4E | Outgoing Correspondence | Complete |
| 2.4F | File Reference Management | Complete |
| 2.4G | Correspondence Details and History | Complete |
| 2.4H | Minutes and PIC Assignment | Conditional Closure |
| 2.4I | Correspondence Workflow | Conditional Closure |
| 2.4J | Final Integration | Conditional Closure |

Completion refers to the approved development
scope and does not constitute operational
release approval.

## 4. Backend Foundation

The backend foundation includes:

- Private correspondence database tables.
- Restricted database privileges.
- Row Level Security controls.
- Permission-controlled RPC functions.
- Correspondence registration.
- File reference management.
- Minutes and assignment operations.
- Status and version enforcement.
- Workflow transactions.
- Notification integration foundation.

Existing database security controls remain
unchanged.

Live application integration and outstanding
verification remain mandatory before release.

## 5. Application Functionality

### 5.1 Correspondence Dashboard

- Incoming correspondence statistics.
- Outgoing correspondence statistics.
- My Actions statistics.
- Completed correspondence statistics.
- Recent correspondence records.
- Quick navigation.

### 5.2 Correspondence Records

- Incoming correspondence registration.
- Outgoing correspondence registration.
- Search and filtering.
- Correspondence details.
- Status and priority presentation.
- Simulated record history.

### 5.3 File Reference Management

- File catalogue.
- File reference search.
- File registration and title editing.
- Activation and deactivation.
- Duplicate file reference prevention.
- Outgoing correspondence reference selection.
- Manual reference entry.

### 5.4 Minutes and PIC Assignment

- Minutes and instruction entry.
- Multiple PIC selection.
- Optional target date.
- Input validation.
- Simulated assignment persistence.
- Duplicate active PIC prevention.
- Permission-controlled presentation.

### 5.5 Incoming Correspondence Workflow

- Assigned instruction presentation.
- Start action.
- Resolution notes.
- PIC assignment completion.
- Unit Head completion interface.
- Simulated status and version transitions.

### 5.6 Outgoing Correspondence Workflow

- Draft submission.
- Review and return interfaces.
- Resubmission.
- Approval for signature interface.
- Signed status recording.
- Sent status recording.
- Simulated workflow history.

Signature and delivery recording do not
constitute actual digital signatures or
actual correspondence delivery.

### 5.7 Session and Access Controls

- Session-scoped synthetic records.
- Selected temporary draft recovery.
- Navigation recovery.
- Permission-controlled interfaces.
- Existing authentication restrictions.
- Existing account access protections.

## 6. Final Integration Verification

| Test ID | Verification | Result |
| --- | --- | --- |
| J1-01 | Dashboard and record list integration | PASS |
| J1-02 | Registration and search integration | PASS |
| J1-03 | File reference and outgoing correspondence integration | PASS |
| J1-04 | Workflow, history and dashboard integration | PASS |
| J1-05 | Session isolation and access controls | PASS |

Final Integration: 5/5 PASS.

Reported issues: None.

Results confirmed by the project operator.

## 7. Supporting Verification Records

Previous module verification records remain
the supporting evidence for Phase 2.

Key closure records include:

- docs/MODULE_2_2_CLOSURE.md
- docs/MODULE_2_3_CLOSURE.md
- docs/MODULE_2_4D_CLOSURE.md
- docs/MODULE_2_4E_CLOSURE.md
- docs/MODULE_2_4F_CLOSURE.md
- docs/MODULE_2_4G_CLOSURE.md
- docs/MODULE_2_4H_CLOSURE.md
- docs/MODULE_2_4I_CLOSURE.md

Selected final verification results:

- Module 2.2: 96/98 verification checks completed.
- Module 2.4H: 6/6 automated widget tests passed.
- Module 2.4I: 6/6 selected manual tests passed.
- Module 2.4J: 5/5 final integration tests passed.

These results cover different verification scopes
and must not be interpreted as complete operational
or security certification.

## 8. Mandatory Pre-Release Gate Register

### RG-01 — Live Backend Integration

Status: OPEN

- Connect correspondence interfaces to authorized RPCs.
- Replace synthetic correspondence persistence.
- Verify authenticated read and mutation operations.
- Verify backend validation and error handling.

### RG-02 — Authentication and Role Enforcement

Status: OPEN

- Verify actual Unit Head access.
- Verify Management, Technical Officer and
  Administration permissions.
- Verify protected role enforcement.
- Verify actual authenticated session revocation.
- Verify access and permission change handling.

### RG-03 — Incoming Workflow Verification

Status: OPEN

- Verify real PIC identity and eligibility.
- Verify assignment persistence.
- Verify multiple PIC workflows.
- Verify duplicate assignment restrictions.
- Verify assignment completion.
- Verify Unit Head final completion.
- Verify cross-account visibility.

### RG-04 — Outgoing Workflow Verification

Status: OPEN

- Verify authenticated review and approval.
- Enforce author and approver separation.
- Complete returned draft content editing.
- Verify resubmission.
- Confirm Administration responsibilities.
- Verify signed and sent status recording.

### RG-05 — Transaction and Concurrency Integrity

Status: OPEN

- Complete deferred CT02 concurrency verification.
- Complete deferred CT03 version conflict verification.
- Verify duplicate request prevention.
- Verify transaction rollback.
- Verify conflicting record updates.
- Verify uncertain mutation outcome handling.

### RG-06 — Session and Recovery Verification

Status: OPEN

- Verify session isolation.
- Verify essential draft recovery.
- Verify assignment recovery.
- Verify unsaved action note handling.
- Verify runtime recovery after restored access.
- Verify session termination and data cleanup.

### RG-07 — Notification Integration

Status: OPEN

- Verify backend notification creation.
- Verify PIC assignment notifications.
- Verify workflow status notifications.
- Verify recipient authorization.
- Verify notification display and access restrictions.

### RG-08 — Document Integration

Status: OPEN

- Integrate Phase 3 document management.
- Verify authorized PDF upload.
- Verify PDF preview and download.
- Verify document-to-correspondence association.
- Verify private storage access restrictions.

### RG-09 — Operational File Reference Data

Status: OPEN

- Review and validate actual file reference data.
- Resolve duplicate and incomplete records.
- Obtain approval for data import.
- Verify authorized catalogue management.

### RG-10 — Final Security and Platform Verification

Status: OPEN

- Complete essential security regression testing.
- Verify database and storage access controls.
- Verify signed JWT authorization.
- Verify PWA and browser compatibility.
- Complete outstanding platform-specific checks.
- Verify deployment and access restrictions.

### RG-11 — User Acceptance and Operational Approval

Status: OPEN

- Complete essential internal UAT.
- Confirm operational workflow responsibilities.
- Obtain applicable ICT approval.
- Obtain authorization for operational use.
- Confirm limited internal deployment scope.

All previously established release gates remain
valid, including requirements not individually
restated in this consolidated register.

No gate is waived by this closure.

## 9. Staging Environment

Existing staging preparation is retained:

- Isolated Supabase staging project.
- 34 database migrations applied.
- Database integrity checks: 14/14 PASS.
- Administrator baseline checks: 9/9 PASS.
- Unit Head staging profile: Pending activation.
- Private GitHub staging repository.
- Cloudflare Pages project.

Staging application deployment remains deferred.

Any future staging deployment must use appropriate
access restrictions and isolated configuration.

No additional software installation is required
for the current development stage.

## 10. Release Restrictions

Until all applicable release gates are satisfied:

- Synthetic correspondence data only.
- No operational correspondence records.
- No unauthorized file reference imports.
- No live correspondence mutation integration.
- No unauthorized account role changes.
- No public registration.
- No external institutional accounts.
- No official operational release.

UPP ONE remains an internal UPP system.

## 11. Development Principles

The following principles remain mandatory:

- Prefer the simplest practical solution.
- Maintain existing development platforms.
- Maintain zero additional development cost.
- Avoid unnecessary software installation.
- Avoid unnecessary infrastructure expansion.
- Avoid unnecessary scope expansion.
- Combine related development changes.
- Provide complete ready-to-copy source files.
- Prioritize essential functional verification.
- Avoid redundant testing.
- Preserve security and data integrity.
- Prioritize the approved V1.0 delivery scope.

## 12. UPP ONE V1.0 Delivery Target

Target Date: 31 December 2026.

Priority scope:

- Phase 1 — Foundation, Accounts and Dashboard.
- Phase 2 — Correspondence Management.
- Minimum Phase 3 — Document and File Management.

Minimum Phase 3 functionality:

- Authorized PDF upload.
- PDF preview.
- Authorized PDF download.
- Association with correspondence records.
- Essential document security controls.

The delivery target remains subject to actual
integration, security verification, UAT and
applicable operational approval.

The target does not require completion of the
entire Master Roadmap V2.0.

## 13. Final Closure Decision

Phase 2 development is conditionally closed.

Final Integration Verification: 5/5 PASS.

Phase 2 Status:

Development Complete — Pending Pre-Release Verification.

Development may proceed to Phase 3 without
removing or bypassing existing security controls.

Outstanding release gates remain mandatory
before operational use.

## 14. Next Development Phase

Phase 3 — Document and File Management.

Initial priority:

- Essential document architecture.
- Secure document storage.
- PDF upload.
- PDF preview.
- PDF download.
- Correspondence document association.
- Essential integration and security verification.

Development shall remain focused on the minimum
functional requirements for UPP ONE V1.0.

---

End of Phase 2 Closure Record.
