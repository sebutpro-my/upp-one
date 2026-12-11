
# UPP ONE
## Module 1.6 - Staff Profile Management

Closure Date: 11 December 2026
Development Protocol: Smart Development Protocol V1.1
Status: COMPLETED - DEVELOPMENT SCOPE

## 1. Module Objective

Provide secure staff self-profile access and
controlled self-service profile updates within
the existing UPP ONE authorization architecture.

## 2. Completed Development Packages

- 1.6A - Architecture Review
- 1.6B - My Profile Page
- 1.6C - Secure Self-Service Profile Update
- 1.6D - Final Regression and Closure

## 3. Completed Features

- Secure own-profile retrieval.
- Staff personal information display.
- Staff service information display.
- Account information and role display.
- Profile initials.
- Supervisor information display.
- Supervision area information display.
- Missing staff profile handling.
- Profile refresh.
- Self-service display name update.
- Self-service phone number update.
- Server-side input validation.
- Optimistic concurrency protection.
- No-change protection.
- Atomic account activity auditing.
- Conflict notification.
- Protected profile navigation.
- Live access revocation protection.
- Light Mode and Dark Mode support.
- Responsive profile interface.

## 4. Profile Management Policy

Staff self-service editable fields:

- display_name
- phone_number

Administrator-managed fields:

- full_name
- official_email
- position_code
- position_grade
- supervisor_user_id
- supervision_areas
- account status
- system roles

Login email and password management remain
subject to separate authentication procedures.

## 5. Database Functions

New public RPC functions:

- get_my_staff_profile()
- update_my_staff_profile(jsonb, timestamptz)

Security controls:

- SECURITY DEFINER.
- Empty search_path.
- Authenticated execution only.
- Anonymous and service_role execution denied.
- Identity derived from auth.uid().
- Authorized session required.
- Active and eligible account required.
- dashboard.view permission required.
- Server-side field allowlist.
- Shared account-management transaction lock.
- Expected updated_at version validation.
- Atomic profile update and audit insertion.
- Existing RLS policies retained.
- Direct client UPDATE access remains denied.

## 6. Database Migrations

- 202612110001_my_staff_profile.sql
- 202612110002_update_my_staff_profile.sql

Both migrations are recorded in the repository.
Installation and verification were completed
against the development database.

## 7. Flutter Implementation

New files:

- lib/core/models/my_staff_profile.dart
- lib/core/services/my_staff_profile_service.dart
- lib/pages/my_profile_page.dart

Updated integration files:

- lib/pages/authentication_success_page.dart
- lib/pages/managed_session_page.dart
- lib/pages/staff_management_page.dart

Profile information is not persisted in local
application storage.

## 8. Account Activity Audit

New operation:

update_self_profile

Display label:

Kemas kini profil sendiri

Successful profile changes create an audit record
with matching actor and target identities.

Unchanged requests, rejected stale versions and
failed transactions do not create successful
self-update audit records.

Audit records do not contain before-and-after
personal field values.

Actual application test audit history is retained.

## 9. Verification Results

| Verification | Passed |
|---|---:|
| Profile read RPC installation | 10/10 |
| Profile read functional verification | 23/23 |
| Profile read rollback verification | 8/8 |
| Guarded navigation verification | 20/20 |
| Profile update RPC installation | 14/14 |
| Backend functional and security verification | 48/48 |
| Backend rollback verification | 12/12 |
| Profile edit interface verification | 5/5 |
| Live profile update and audit verification | 14/14 |
| Conflict, validation and restoration | 12/12 |
| Final application regression | 17/17 |
| Live access revocation protection | 11/11 |
| Final database integrity | 25/25 |
| TOTAL | 219/219 |

Results are based on reported SQL verification
and confirmed manual application testing.

The total represents cumulative verification
checks, not 219 independent automated tests.

GitHub Actions: PASSED for reported code changes.

## 10. Final Database Baseline

- Active accounts: 3
- Staff profiles: 2
- Access roles: 8
- Access permissions: 56
- Original role assignments retained.
- Original supervision baseline retained.
- Original Test Staff profile restored.
- UI Pilot profile retained.
- Profile RPC execution restrictions retained.
- Staff profile RLS retained.
- No temporary audit constraint retained.
- Revocation test value not persisted.
- Actual self-update audit records retained.

The initial final integrity check identified
an incorrect Test Staff phone number.

The original value was restored through the
application and the failed integrity check
subsequently passed.

No direct database correction was required.

## 11. Known Limitations and Deferred Work

- Profile avatar upload and management.
- Secure login email change.
- Dedicated password management interface.
- More visible conflict notification placement.
- Administrator-side optimistic concurrency.
- Concurrent database transaction verification.
- Fresh database migration deployment verification.

SQL authorization simulations are distinct from
actual HTTP and concurrent transaction testing.

Application-level update, conflict and access
revocation tests were completed successfully.

The earlier Module 1.5 deferred security and
production release gates remain applicable.

## 12. Closure Decision

Module 1.6 is completed within its approved
development scope.

This closure is not a production security
certification or official deployment approval.

No further changes are required for the
current staff profile development package.

## 13. Next Development Module

Module 1.7 - Navigation System

Continue development within the approved
UPP ONE Master Roadmap V2.0.

Official deployment remains subject to
the applicable approval and release gates.
