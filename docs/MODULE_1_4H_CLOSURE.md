# UPP ONE

## Module 1.4H
## Authorization, Access Control & Security

Version: 1.0
Closure Date: 2026-12-08
Status: COMPLETED

---

## 1. Project Governance

Project: UPP ONE

Organization:
Unit Pembangunan dan Penyelenggaraan
Jabatan Agama Islam Negeri Johor

Development Protocol:
Smart Development Protocol V1.0

Project Roadmap:
UPP ONE Master Roadmap V2.0

---

## 2. Module Objectives

- Establish server-side authorization.
- Implement role-based access control.
- Implement permission-based authorization.
- Protect authorization data using RLS.
- Prevent password recovery sessions
  from accessing operational data.
- Verify live server-side sessions.
- Enforce session ownership.
- Reject revoked and invalid sessions.
- Protect direct API access.
- Preserve normal application functionality.

---

## 3. Authorization Baseline

| Component | Quantity |
|---|---:|
| Access Roles | 8 |
| Access Permissions | 56 |
| Role Permission Mappings | 154 |
| Protected Authorization Tables | 5 |
| Private Authorization Functions | 6 |
| RLS Policies | 10 |

---

## 4. Protected Tables

- public.access_roles
- public.user_access_profiles
- public.user_role_assignments
- public.access_permissions
- public.role_permission_assignments

All five tables have RLS enabled.

Anonymous direct access is denied.

Authenticated access is controlled by
table privileges, original permissive
policies and restrictive session policies.

---

## 5. Private Authorization Functions

- private.is_account_active()
- private.has_role(text)
- private.is_access_eligible()
- private.has_permission(text)
- private.is_authorized_session()
- private.has_live_session()

The live session verification function
uses a restricted SECURITY DEFINER
boundary.

Other authorization functions use
SECURITY INVOKER.

Client roles cannot directly read
auth.sessions.

---

## 6. Session Security

Implemented protections:

- Password-only session authorization.
- JWT authentication method validation.
- JWT subject validation.
- JWT session identifier validation.
- Server-side session existence verification.
- Session ownership verification.
- Explicit session deadline verification.
- Recovery OTP isolation.
- Session revocation enforcement.
- Cross-tab logout synchronization.
- Fail-closed operational access.

---

## 7. Security Verification

| Verification | Result |
|---|---|
| H-E3 Server-side Authorization | PASS |
| H-E4 Authorization Protection | PASS |
| H-E5 Recovery Session Isolation | PASS |
| H-E6 API and JWT Security | PASS |
| H-E7 Final RLS Audit | PASS |
| H-F1 Automated Regression | PASS |
| H-F2 Application Regression | 24/24 PASS |

---

## 8. Selected Security Audit Results

| Audit | Result |
|---|---|
| H-E5 Pre-deployment Audit | 20/20 |
| H-E5 Session Security Audit | 30/30 |
| H-E5 Active Account Audit | 20/20 |
| H-E5 Live API and Application | 10/10 |
| H-E5 Final Regression | 10/10 |
| H-E6 Security Baseline | 77/77 |
| H-E6 Transactional Verification | 33/33 |
| H-E6 Permanent Deployment | 23/23 |
| H-E6 Cross-tab Regression | 6/6 |
| H-E6 Anonymous and Invalid Token | 2/2 |
| H-E6 Session Deadline Verification | 20/20 |
| H-E7 Final Policy Integrity | 58/58 |
| H-E7 Automatic RLS Verification | 5/5 |
| H-F2 Final Application Regression | 24/24 |

---

## 9. Live API Verification

### Password Recovery Session

Five protected authorization tables
were queried using a real OTP session.

Result:

- Requests completed: 5/5
- Visible records: 0
- Recovery restriction preserved: PASS

### Revoked Password Session

Original API response:
33 permission mapping records.

After logout, the original JWT was
reused without changing its
Authorization header.

Result:

HTTP 200
Response: []

No permission mapping records were
returned.

### Invalid JWT

Result:

HTTP 401 Unauthorized
PGRST301

### Anonymous API Access

Result:

HTTP 401
PostgreSQL error 42501

### Invalid Signature or Key

Result:

HTTP 401
PGRST301

### Expired JWT

Result:

HTTP 401 Unauthorized
PGRST303

Message:
JWT expired

---

## 10. Data API Configuration

Exposed schemas:

- public
- graphql_public

Non-exposed schemas:

- private
- auth

JWT expiry configuration:

3600 seconds

Configuration retained without changes.

---

## 11. Automatic RLS Protection

Event trigger:

ensure_rls

Function:

public.rls_auto_enable()

Automatic RLS activation was verified
using a transactional test table.

Test result: 5/5 PASS

Rollback verification: PASS

The automatic trigger does not replace
explicit RLS verification and policy
design for future tables.

---

## 12. Diagnostic Cleanup

Temporary session diagnostics removed.

Temporary API isolation diagnostics
removed.

Diagnostic build flag removed.

Production password reset interface
restored.

GitHub workflow and application
regression passed after cleanup.

---

## 13. Development Statistics

Previously recorded Flutter tests:
5184

Cumulative recorded SQL checks:
32010

Final application regression:
24/24 PASS

These cumulative figures are retained
from development records and have not
been independently recounted.

---

## 14. Security Boundaries

The module validates the current
authorization architecture and tested
application scenarios.

It is not a guarantee against every
possible security vulnerability.

Future operational modules must
implement and verify their own:

- Table privileges.
- Row Level Security policies.
- Session authorization requirements.
- Role and permission requirements.
- Data ownership restrictions.
- Input validation.
- Audit requirements.
- Secure database migrations.

The live session check verifies
session existence, ownership and
the explicit not_after deadline.

Other session timeout mechanisms may
require separate future verification.

---

## 15. Deployment Status

Flutter Analyze: PASS

Flutter Test: PASS

Production Build: PASS

GitHub Pages Deployment: PASS

Final Application Regression: PASS

GitHub Workflow: GREEN

---

## 16. Module Closure

Module 1.4H is approved for closure
within its verified development scope.

Closure Date: 2026-12-08

Status: COMPLETED

Future development shall continue
according to UPP ONE Master Roadmap
V2.0 and Smart Development Protocol
V1.0.

---
END OF MODULE CLOSURE
