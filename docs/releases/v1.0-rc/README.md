# UPP ONE V1.0 Release Candidate — production alignment

- Source baseline: `4178e6b66ce2c3d46bf0814d7d11f26520fb6671`.
- Staging upstream validation: Documents & Files V1.2, last successful build #16 (workflow commit `7e8e807`, user-reported).
- Production backend: the operator reported 12/12 fingerprint and gate verification checks passed on 2026-12-27.
- Production Edge Functions: the upload function was aligned with the repository source and the downloaded function matched byte-for-byte (SHA-256 `e2007de3fcfcf936354fb2f202823536107b691e648a7c85cfd0b2a11f121bde`); gateway legacy Verify JWT OFF for upload, ON for access and staff management.
- Closed client-side correspondence registration, file writes, workflow writes and PDF access/upload gates remain closed. Production URLs and PDF storage host are unchanged. No pilot flag, Edge Function secret or database setting is modified by this package.
- The Release Candidate is NOT an approved production release. A separate approval and appropriate runtime verification are required.

## SQL archive

`202612270001_production_backend_applied.sql` is the exact, strict, one-time manual migration reported applied to Production. It is kept here as an audit record, not an automatically executed migration. **Do not rerun it against Production or apply it to Staging.** Production has no migration registry in the reported inventory. Registry reconciliation and reproducible migrations for a future fresh environment are separate work. The operator retains the pre-change rollback snapshot and backup privately.

## Verification

The RC workflow runs the full Flutter analysis and test suite and compiles a web build without deploying. The workflow publishes the validated code to the RC branch only. It does not apply SQL, deploy Edge Functions, deploy GitHub Pages or merge into main.
