# UPP ONE package E — final V1.0 UX and operational improvements
Date: 29 December 2026 (MYT). Expected current main deployment SHA:
0d39b7ccff121a46c31b7b49c7ba7ccd47f417b6.
Production metadata was supplied by the operator. The local baseline is reconstructed
from the previously verified original archive plus R1, D2 and R2 changes; remote main
was not directly inspected. Verify main HEAD before using this package.

## Scope
- Incoming: optionally choose active file reference by number/title via existing
  secure list RPC. Retain selection in session memory only, re-check active/readable
  before submission, validate again in the existing creation RPC, and compare linked
  file ID on verification. Sender's reference number stays independent; no renumbering.
- Operational support: real shortcut and registered-outgoing queue. Uses existing
  list/read and dispatch RPC, server gate, authorization, lock, version, dispatch audit
  and notifications. No new role/permission, no change to document/parent policy.
  Destination is manually entered if recipient is not returned by the existing policy.
  Proof PDF, unsuccessful delivery, signature capture and new dispatch states are
  not introduced; current scope is successful delivery recording.
- PIC: confirmed server receipt immediately replaces the old detail view, even if
  reloading the restricted parent fails. Unknown response is explicitly not success:
  never retry or auto-clear an uncertain mutation. Existing administrator reconciliation
  procedure remains. Own history includes assignment ID, assigned/completed dates,
  due date and own resolution only. No parent ID, subject, sender, minutes, file data
  or links. No general read, document or assignment mutation policy changed.
- Read-only staff list labelled Direktori Kakitangan. Administrator retains
  Pengurusan Kakitangan. No change to backend RBAC.
- Calendar-only choice for official incoming/outgoing form date fields, workflow
  letter date, PIC due date and dispatch calendar + time dial (MYT). Required date
  cannot be cleared. Optional date may be cleared. Display DD/MM/YYYY; existing ISO
  dates and UTC dispatch serialization preserved. Defaults to today MYT for calendar
  selection and current MYT for blank dispatch time. Date bounds 1900–2100 as
  existing AppDateField convention, expanding for previously stored valid dates.
  No manual keyboard input for these fields. No new search filter scope.

## Security and operations
The eight live backend source hashes supplied at E1 matched the original source
(with CRLF normalization). Only one new additive read RPC is installed. The actual
D3 account appointment and R2 onboarding functions and gates are untouched. No
new database role, permission, table, policy, trigger, dependency or Edge Function.
Keep UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED=false and appointment gate=false.
Do not create or modify an operational support test account without explicit approval.
Do not repeat tests of PDFs, search, outgoing approval, onboarding or appointment
unless a targeted failure requires it.

## Installation order
1. Confirm main HEAD (expected SHA above). If it differs, STOP and compare source.
2. STAGING SQL Editor (project edatmaiyrzarikmctyzn): run migration once, then run
   STAGING-only test SQL in full; expect E01–E09 PASS and 0 fixture accounts.
   Never execute fixture script on Production. Do not rerun an already applied
   migration. If a statement errs, stop and send exact error; do not skip checks.
3. Create new branch release/upp-one-v1.0-package-e FROM main. Apply package source
   files (full content, exact paths). Commit deploy-web.yml LAST so branch CI begins
   only after complete source. Do not commit ZIP, copy-ready/, or the delivery patch.
   Optional verified Git checkout: git apply --check package-e.patch
   && git apply package-e.patch. Never apply on a dirty checkout.
4. Verify Build and Deploy UPP ONE branch CI is green. This is not deployment.
   Stop and report staging SQL result and CI status before production merge/deploy.
5. After explicit review: apply same additive migration once to Production
   (cygghggbaeeasvdwpplf); run the read-only verify_production.sql.
   Expect RPC true, authenticated true, anon false, service_role false,
   appointment gate false; 8 roles, 56 permissions, 154 role assignments;
   all eight existing hashes unchanged. No gate or Edge Function deployment.
6. Merge reviewed branch to main; verify CI. Run Build and Deploy UPP ONE on main:
   deploy_production=true, enable_operations=true, enable_staff_onboarding=true.
   The last option keeps the already deployed controlled onboarding client available
   but never opens the backend gate. Simulation remains false. Verify deployment.json.
7. Targeted UAT only after the correct build is live. Use synthetic data/approved
   test accounts only: (A) Head directory read-only and admin management labels;
   (B) incoming calendar, optional file association, verified save; (C) calendar in
   outgoing/assignment/dispatch, no future dispatch; (D) PIC new test assignment
   completion receipt and historical C2 receipt without restricted detail/doc access;
   (E) authorized operational support can record registered outgoing dispatch, queue
   removes sent record, other roles lack queue. Use an existing authorized test
   identity or request approval before controlled onboarding of a new identity.
   Existing completed C2 record is for history read only; do not reopen.
8. If frontend regression occurs, keep gates closed, revert frontend through normal
   reviewed deployment. New history RPC remains additive and unused by old frontend;
   do not drop it while new frontend is live. No need to undo existing user records.

## Links
- https://github.com/sebutpro-my/upp-one
- https://github.com/sebutpro-my/upp-one/actions
- https://supabase.com/dashboard/project/edatmaiyrzarikmctyzn/sql/new
- https://supabase.com/dashboard/project/cygghggbaeeasvdwpplf/sql/new
- https://sebutpro-my.github.io/upp-one/
- https://sebutpro-my.github.io/upp-one/deployment.json

## Verification available locally
- Production source fingerprints 8/8, Git diff whitespace check, project/relative
  import existence, YAML branch and production guard parsing, read-RPC scoping review.
- Existing Node onboarding scope contract smoke check 21/21; no external calls.
- Flutter/Dart and PostgreSQL runtime not installed in the workspace. Actual Flutter
  analysis, tests, build and SQL compilation/fixture checks are REQUIRED via CI and
  Staging. No live changes, SQL execution, account creation or deploy performed here.
