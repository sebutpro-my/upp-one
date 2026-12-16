
-- =====================================================
-- UPP ONE
-- MODULE 3.2B
-- DOCUMENT METADATA & PRIVATE STORAGE FOUNDATION
-- PERMANENT DATABASE MIGRATION
-- =====================================================

BEGIN;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';

-- =====================================================
-- 01. PRE-MIGRATION SAFETY CHECK
-- =====================================================

DO $check$
DECLARE
    v_table text;
    v_role text;
BEGIN

    FOREACH v_table IN ARRAY ARRAY[
        'correspondence',
        'correspondence_documents',
        'correspondence_document_access'
    ]
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM pg_catalog.pg_class
            WHERE oid = to_regclass(
                'private.' || v_table
            )
            AND relrowsecurity IS TRUE
        ) THEN
            RAISE EXCEPTION
                'Missing table or RLS: %',
                v_table;
        END IF;

        FOREACH v_role IN ARRAY ARRAY[
            'anon',
            'authenticated',
            'service_role'
        ]
        LOOP

            IF has_table_privilege(
                v_role,
                'private.' || v_table,
                'SELECT,INSERT,UPDATE,DELETE,
                 TRUNCATE,REFERENCES,TRIGGER'
            ) THEN
                RAISE EXCEPTION
                    'Unexpected direct privileges: % / %',
                    v_table,
                    v_role;
            END IF;

            IF has_any_column_privilege(
                v_role,
                'private.' || v_table,
                'SELECT,INSERT,UPDATE,REFERENCES'
            ) THEN
                RAISE EXCEPTION
                    'Unexpected column privileges: % / %',
                    v_table,
                    v_role;
            END IF;

        END LOOP;

    END LOOP;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN
        RAISE EXCEPTION
            'Unexpected permission baseline';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
        WHERE module_code = 'documents'
    ) <> 9 THEN
        RAISE EXCEPTION
            'Document permission baseline mismatch';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.role_permission_assignments
        WHERE permission_code LIKE 'documents.%'
    ) <> 27 THEN
        RAISE EXCEPTION
            'Document role assignment mismatch';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.role_permission_assignments
    ) <> 154 THEN
        RAISE EXCEPTION
            'Role permission baseline mismatch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM storage.buckets
        WHERE id = 'upp-documents'
           OR name = 'upp-documents'
    ) THEN
        RAISE EXCEPTION
            'Document bucket already exists';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
    ) THEN
        RAISE EXCEPTION
            'Existing storage policies require review';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class
        WHERE oid = 'storage.objects'::regclass
          AND relrowsecurity IS TRUE
    ) THEN
        RAISE EXCEPTION
            'Storage object RLS is not enabled';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.correspondence_documents
    ) THEN
        RAISE EXCEPTION
            'Existing document records require review';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.correspondence_document_access
    ) THEN
        RAISE EXCEPTION
            'Existing document access records require review';
    END IF;

END;
$check$;

-- =====================================================
-- 02. VERIFY EXISTING IMMUTABILITY PROTECTION
-- =====================================================

DO $check$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM pg_catalog.pg_trigger
        WHERE tgrelid =
            'private.correspondence_documents'::regclass
          AND tgname IN (
              'deny_update',
              'deny_delete',
              'deny_truncate',
              'record_audit'
          )
          AND NOT tgisinternal
          AND tgenabled IN ('O', 'A')
    ) <> 4 THEN

        RAISE EXCEPTION
            'Document protection triggers missing';

    END IF;

END;
$check$;

-- =====================================================
-- 03. EXTEND EXISTING DOCUMENT METADATA
-- =====================================================

ALTER TABLE private.correspondence_documents

    ADD COLUMN storage_reference text,

    ADD COLUMN original_file_name text,

    ADD COLUMN mime_type text,

    ADD COLUMN file_size bigint,

    ADD COLUMN checksum text;

-- =====================================================
-- 04. EXTEND STORAGE PROVIDER SUPPORT
-- =====================================================

ALTER TABLE private.correspondence_documents

    DROP CONSTRAINT
        correspondence_documents_provider_check,

    ADD CONSTRAINT
        correspondence_documents_provider_check

    CHECK (
        provider IN (
            'supabase',
            'onedrive',
            'google_drive'
        )
    );

-- =====================================================
-- 05. SUPPORT PRIVATE STORAGE REFERENCES
-- =====================================================

ALTER TABLE private.correspondence_documents

    ALTER COLUMN document_url DROP NOT NULL;

-- Existing HTTPS validation is retained.
-- Supabase documents shall not store signed URLs.

ALTER TABLE private.correspondence_documents

    ADD CONSTRAINT
        correspondence_documents_location_check

    CHECK (

        (
            provider = 'supabase'

            AND document_url IS NULL

            AND storage_reference IS NOT NULL

            AND storage_reference = (
                'correspondence/'
                || correspondence_id::text
                || '/'
                || id::text
                || '.pdf'
            )
        )

        OR

        (
            provider IN (
                'onedrive',
                'google_drive'
            )

            AND (
                document_url IS NOT NULL
                OR storage_reference IS NOT NULL
            )
        )
    );

-- =====================================================
-- 06. DOCUMENT METADATA VALIDATION
-- =====================================================

ALTER TABLE private.correspondence_documents

    ADD CONSTRAINT
        correspondence_documents_storage_reference_check

    CHECK (
        storage_reference IS NULL
        OR (
            char_length(storage_reference)
                BETWEEN 1 AND 2048

            AND storage_reference =
                btrim(storage_reference)

            AND storage_reference
                !~ '[[:cntrl:]]'
        )
    ),

    ADD CONSTRAINT
        correspondence_documents_original_name_check

    CHECK (
        original_file_name IS NULL
        OR (
            char_length(original_file_name)
                BETWEEN 1 AND 255

            AND original_file_name
                ~ '[^[:space:]]'

            AND original_file_name
                !~ '[[:cntrl:]/]'

            AND position(
                chr(92) IN original_file_name
            ) = 0
        )
    ),

    ADD CONSTRAINT
        correspondence_documents_size_check

    CHECK (
        file_size IS NULL
        OR file_size > 0
    ),

    ADD CONSTRAINT
        correspondence_documents_checksum_check

    CHECK (
        checksum IS NULL
        OR checksum ~ '^[0-9a-f]{64}$'
    ),

    ADD CONSTRAINT
        correspondence_documents_supabase_pdf_check

    CHECK (

        provider <> 'supabase'

        OR (

            original_file_name IS NOT NULL

            AND lower(original_file_name)
                LIKE '%.pdf'

            AND mime_type IS NOT NULL

            AND mime_type = 'application/pdf'

            AND file_size IS NOT NULL

            AND file_size BETWEEN 1 AND 10485760

            AND checksum IS NOT NULL

        )
    );

-- =====================================================
-- 07. PREVENT DUPLICATE SUPABASE OBJECT REFERENCES
-- =====================================================

CREATE UNIQUE INDEX
    correspondence_documents_supabase_object_uidx

ON private.correspondence_documents (
    storage_reference
)

WHERE provider = 'supabase';

-- =====================================================
-- 08. CREATE PRIVATE DOCUMENT STORAGE BUCKET
-- =====================================================

INSERT INTO storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
VALUES (
    'upp-documents',
    'upp-documents',
    false,
    10485760,
    ARRAY['application/pdf']::text[]
);

-- =====================================================
-- 09. STORAGE SECURITY BASELINE
-- =====================================================

-- No client storage access policies are created
-- during this foundation migration.
--
-- Direct client access remains denied.
--
-- Authorized upload and download operations
-- shall be implemented in later modules.
--
-- No public URLs or operational uploads enabled.

-- =====================================================
-- 10. DOCUMENTATION
-- =====================================================

COMMENT ON COLUMN
    private.correspondence_documents.storage_reference

IS
    'Opaque provider reference or private storage object
     path. Must never contain temporary signed URLs
     or access credentials.';

COMMENT ON COLUMN
    private.correspondence_documents.checksum

IS
    'Lowercase SHA-256 checksum of validated file content.
     Supabase documents require a checksum.';

COMMENT ON COLUMN
    private.correspondence_documents.file_size

IS
    'File size in bytes. Supabase PDF documents are
     limited to 10485760 bytes.';

COMMENT ON COLUMN
    private.correspondence_documents.document_url

IS
    'Legacy external provider HTTPS reference.
     Not an authorization mechanism.
     Must be NULL for Supabase documents.';

-- =====================================================
-- 11. POST-MIGRATION SAFETY CHECK
-- =====================================================

DO $verify$
DECLARE
    v_role text;
    v_table text;
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM storage.buckets
        WHERE id = 'upp-documents'
          AND name = 'upp-documents'
          AND public IS FALSE
          AND file_size_limit = 10485760
          AND allowed_mime_types =
              ARRAY['application/pdf']::text[]
    ) THEN
        RAISE EXCEPTION
            'Private bucket configuration invalid';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
    ) THEN
        RAISE EXCEPTION
            'Unexpected storage access policy';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM storage.objects
        WHERE bucket_id = 'upp-documents'
    ) THEN
        RAISE EXCEPTION
            'New bucket must be empty';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'private'
          AND table_name =
              'correspondence_documents'
    ) <> 16 THEN
        RAISE EXCEPTION
            'Document metadata column mismatch';
    END IF;

    FOREACH v_table IN ARRAY ARRAY[
        'correspondence_documents',
        'correspondence_document_access'
    ]
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM pg_catalog.pg_class
            WHERE oid = to_regclass(
                'private.' || v_table
            )
            AND relrowsecurity IS TRUE
        ) THEN
            RAISE EXCEPTION
                'Document RLS missing: %',
                v_table;
        END IF;

        FOREACH v_role IN ARRAY ARRAY[
            'anon',
            'authenticated',
            'service_role'
        ]
        LOOP

            IF has_table_privilege(
                v_role,
                'private.' || v_table,
                'SELECT,INSERT,UPDATE,DELETE,
                 TRUNCATE,REFERENCES,TRIGGER'
            ) THEN
                RAISE EXCEPTION
                    'Unexpected document privileges';
            END IF;

            IF has_any_column_privilege(
                v_role,
                'private.' || v_table,
                'SELECT,INSERT,UPDATE,REFERENCES'
            ) THEN
                RAISE EXCEPTION
                    'Unexpected document column privileges';
            END IF;

        END LOOP;

    END LOOP;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN
        RAISE EXCEPTION
            'Permission baseline changed';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.role_permission_assignments
    ) <> 154 THEN
        RAISE EXCEPTION
            'Role permission baseline changed';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.correspondence_documents
    ) THEN
        RAISE EXCEPTION
            'Unexpected document records';
    END IF;

END;
$verify$;

-- =====================================================
-- 12. COMMIT
-- =====================================================

COMMIT;

SELECT
    'MODULE 3.2B' AS module,
    'PASS' AS result,
    'Document metadata and private storage foundation created'
        AS details;
