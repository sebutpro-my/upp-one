
# UPP ONE — Module 3.1 Document Architecture

## 1. Module Information

- System: UPP ONE
- Phase: Phase 3 — Document and File Management
- Module: 3.1 — Document Architecture and Security
- Approval Date: 2026-12-16
- Master Roadmap: V2.0
- Development Protocol: V1.1
- Status: Architecture Approved

## 2. Development Objective

Provide secure and centralized document management
for the Unit Pembangunan dan Penyelenggaraan, JAINJ.

The architecture shall support multiple storage
providers without requiring major changes to
existing application modules.

Development shall prioritize simplicity,
security, maintainability and minimum cost.

## 3. Phase 3 Roadmap

| Module | Description | Target |
| --- | --- | --- |
| 3.1 | Document Architecture and Security | V1.0 |
| 3.2 | Database and Supabase Storage | V1.0 |
| 3.3 | PDF Upload | V1.0 |
| 3.4 | PDF Preview and Download | V1.0 |
| 3.5 | Correspondence Document Integration | V1.0 |
| 3.6 | Essential Testing and Phase Closure | V1.0 |
| 3.7 | OneDrive Authentication and Connection | V1.1 |
| 3.8 | OneDrive Document Storage Integration | V1.1 |
| 3.9 | Existing Document Discovery and Data Import | V1.1 |
| 3.10 | Unified Storage Management and Security | V1.1 |
| 3.11 | Google Drive Integration | Future Optional |

OneDrive integration shall be prioritized immediately
after the V1.0 delivery scope is completed.

Google Drive integration remains optional and
shall not block V1.1 completion.

## 4. Architecture Principles

The document management architecture shall separate:

- Authentication and access control.
- Document metadata management.
- Document association with operational records.
- Storage provider operations.
- Document audit and integrity controls.

Supabase Database shall remain the primary
structured database for UPP ONE.

Document files shall be managed through an
independent storage provider abstraction.

Changing the default storage provider shall
not automatically migrate existing documents.

## 5. Storage Provider Strategy

### 5.1 Supabase Storage

Status: V1.0 primary storage provider.

Requirements:

- Private storage bucket.
- Authorized document upload.
- Authorized document preview and download.
- Unique system-generated object paths.
- Restricted access policies.
- Document metadata association.
- Storage capacity monitoring.

### 5.2 Microsoft OneDrive

Status: V1.1 priority storage provider.

UPP currently maintains a dedicated Microsoft
Personal Account for unit-related OneDrive storage.

Existing records include:

- Project listings for 2025–2027.
- Budget records for 2025–2027.
- Application and request records for 2025–2027.

This information was confirmed by the project
operator. Actual files and account configuration
have not been independently inspected.

Proposed integration:

- Microsoft Graph API.
- OAuth 2.0 delegated authorization.
- Administrator-controlled connection.
- Protected backend token management.
- Dedicated UPP ONE storage location.
- Existing document discovery.
- Controlled and approved data import.

Existing OneDrive documents shall not be
modified, moved or deleted without approval.

Initial discovery of existing documents
shall be read-only.

The application shall request the minimum
permissions supported by the selected API.

Application restrictions shall not be
represented as provider-enforced folder
restrictions unless independently verified.

API capabilities, account quotas, authorization
requirements and ICT approval shall be verified
before implementation.

### 5.3 Google Drive

Status: Future optional storage provider.

No dedicated UPP Google Drive account
currently exists.

Account creation and integration are not
required for V1.0 or V1.1.

## 6. Proposed Database Architecture

Proposed logical entities:

- documents
- correspondence_documents

Existing database entities shall be inspected
before introducing new tables or migrations.

Existing compatible structures shall be
reused or extended where appropriate.

### 6.1 Document Metadata

Proposed fields:

- id
- document_number
- title
- original_file_name
- storage_provider
- storage_reference
- mime_type
- file_size
- checksum
- category
- status
- uploaded_by
- created_at
- updated_at
- version

Provider-specific storage identifiers shall
be treated as opaque references.

Permanent public URLs shall not be used
as document authorization mechanisms.

The final database schema shall be determined
during Module 3.2.

### 6.2 Correspondence Association

Documents shall support association with
incoming and outgoing correspondence.

Multiple attachments per correspondence
record shall be supported.

Document access shall respect the
authorization requirements of its parent record.

Associations shall not be used to bypass
restricted correspondence visibility.

## 7. V1.0 Document Functionality

Essential functions:

- PDF upload.
- Document metadata registration.
- PDF preview.
- Authorized PDF download.
- Document listing.
- Basic document search.
- Correspondence attachment association.
- Document archive controls.

Documents shall be accessible through:

1. Document and File Management module.
2. Correspondence Details page.

The same document shall not require
duplicate physical storage for both views.

## 8. Upload Policy

- Supported file format: PDF.
- Maximum file size: 10 MiB (10485760 bytes).
- Multiple correspondence attachments: Supported.
- Storage visibility: Private.
- Storage object name: System-generated identifier.
- Public document sharing: Disabled.
- Permanent deletion through normal UI: Disabled.
- Archive operations: Permission-controlled.

Upload validation shall include:

- File size.
- Declared file type.
- Actual file content validation.
- Authorized uploader identity.
- Authorized parent record association.

File extension and MIME type alone shall
not be considered sufficient validation.

Incomplete uploads and orphaned storage
objects shall be handled safely.

## 9. Access Control

Existing RBAC permissions shall be reused
where compatible.

Proposed permission mapping:

| Operation | Permission |
| --- | --- |
| View and download | documents.view |
| Upload and register | documents.create |
| Update metadata | documents.update |
| Approve | documents.approve |
| Archive | documents.archive |
| Export | documents.export |

Existing permission codes and assignments
shall be verified before implementation.

Access shall require:

- Valid authenticated session.
- Active user access profile.
- Applicable document permission.
- Applicable parent record authorization.
- Valid document state.

Frontend visibility alone shall not be
considered an authorization control.

Backend authorization remains mandatory.

## 10. Security Policies

The following requirements are mandatory:

1. Private document storage.
2. Backend identity and permission enforcement.
3. Parent record access verification.
4. File size and content validation.
5. Short-lived authorized document access.
6. Protected backend credential management.
7. No persistent caching of sensitive documents.
8. Audit records for significant document operations.

Temporary document access URLs shall have
limited validity.

The limitations of already-issued URLs,
session revocation and downloaded files
shall be considered during implementation.

Document credentials and provider tokens
shall never be exposed to frontend code.

No live operational document upload shall
be enabled before applicable release gates
and ICT approval are satisfied.

## 11. Storage Capacity Management

The system shall support future monitoring of:

- Available storage capacity.
- Used storage capacity.
- Document count.
- Average document size.
- Monthly storage growth.
- Provider quota warnings.

Storage provider quotas shall be verified
before operational deployment.

The development shall not assume unlimited
storage capacity or permanently free services.

Advanced storage analytics are optional
and shall not delay V1.0.

## 12. Future OneDrive Integration

The proposed storage arrangement includes:

- Existing UPP OneDrive folders.
- Dedicated UPP ONE document storage folder.

Existing UPP folders shall initially
remain unchanged.

A centralized document catalogue shall
remain available through UPP ONE.

Staff shall continue using individual
UPP ONE authentication accounts.

Personal staff cloud accounts shall not
be used as official departmental storage.

The existing dedicated UPP OneDrive account
shall be evaluated for institutional control,
account recovery, security and ICT compliance.

## 13. Out-of-Scope Functions

The following are deferred:

- OCR.
- AI document processing.
- Digital signatures.
- Advanced document version control.
- Advanced archiving.
- Automatic historical data migration.
- Multi-provider file replication.
- Google Drive integration.

These functions shall not delay the
minimum V1.0 development scope.

## 14. Development Principles

- Prefer the simplest practical solution.
- Maintain existing development platforms.
- Avoid additional software installation.
- Avoid unnecessary infrastructure.
- Maintain minimum development cost.
- Reuse existing database structures.
- Combine related development changes.
- Provide complete ready-to-copy source files.
- Prioritize essential verification.
- Preserve existing security controls.
- Avoid unauthorized scope expansion.

## 15. Release Gates

All existing Phase 1 and Phase 2 release
gates remain valid.

Phase 3 shall additionally verify:

- Private storage authorization.
- Authorized PDF upload.
- Document content and size validation.
- Authorized preview and download.
- Correspondence attachment authorization.
- Unauthorized document access prevention.
- Document metadata and file integrity.
- Incomplete upload handling.
- Storage quota suitability.
- Essential security regression testing.
- Applicable ICT approval and UAT.

## 16. Architecture Approval

Module 3.1 architecture is approved
by the project operator.

No database migration, storage bucket,
external provider connection or application
code change is authorized by this
documentation commit alone.

Next module:

Module 3.2 — Database and Supabase Storage.

Existing database structures, permissions
and storage policies shall be reviewed
before implementation.

UPP ONE V1.0 target remains:

31 December 2026.

The target remains subject to essential
integration, security verification,
user acceptance testing and approval.

---

End of Module 3.1 Architecture Record.
