
-- =====================================================
-- UPP ONE
-- MODULE 3.3A-3A
-- SECURE DOCUMENT REGISTRATION RPC
-- PERMANENT DATABASE MIGRATION
-- =====================================================

BEGIN;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';

-- =====================================================
-- 01. PRE-MIGRATION SAFETY CHECK
-- =====================================================

DO $check$
BEGIN

    IF current_user <> 'postgres' THEN
        RAISE EXCEPTION
            'Migration must run as postgres';
    END IF;

    IF to_regprocedure(
        'public.authorize_correspondence_document_upload(uuid)'
    ) IS NULL

    OR to_regprocedure(
        'private.correspondence_workflow_lock(uuid,text)'
    ) IS NULL

    OR to_regprocedure(
        'private.is_authorized_session()'
    ) IS NULL

    THEN

        RAISE EXCEPTION
            'Required authorization functions missing';

    END IF;

    IF to_regprocedure(
        'public.register_correspondence_document(jsonb,uuid,uuid,text,text,text,bigint,text)'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Document registration RPC already exists';

    END IF;

    IF NOT EXISTS (

        SELECT 1
        FROM storage.buckets

        WHERE id = 'upp-documents'
          AND public IS FALSE
          AND file_size_limit = 10485760

          AND allowed_mime_types =
              ARRAY['application/pdf']::text[]

    ) THEN

        RAISE EXCEPTION
            'Private document bucket is not ready';

    END IF;

    IF EXISTS (

        SELECT 1
        FROM pg_policies

        WHERE schemaname = 'storage'
          AND tablename = 'objects'

    ) THEN

        RAISE EXCEPTION
            'Unexpected storage access policies';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.correspondence_documents
    )

    OR EXISTS (
        SELECT 1
        FROM storage.objects
        WHERE bucket_id = 'upp-documents'
    )

    THEN

        RAISE EXCEPTION
            'Document baseline must remain empty';

    END IF;

END;
$check$;

-- =====================================================
-- 02. BACKEND-ONLY DOCUMENT REGISTRATION RPC
-- =====================================================

CREATE FUNCTION
public.register_correspondence_document(

    p_actor_claims jsonb,

    p_correspondence_id uuid,

    p_document_id uuid,

    p_document_kind text,

    p_title text,

    p_original_file_name text,

    p_file_size bigint,

    p_checksum text

)

RETURNS jsonb

LANGUAGE plpgsql

VOLATILE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_actor uuid;

    v_claims jsonb;

    v_old_claims text;
    v_old_claim text;
    v_old_sub text;
    v_old_role text;

    v_path text;

    v_document private.correspondence_documents;

    v_result jsonb;

    v_uuid_pattern constant text :=

        '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';

BEGIN

    -- ================================================
    -- A. TRUSTED BACKEND ONLY
    -- ================================================

    IF auth.jwt()->>'role'
        IS DISTINCT FROM 'service_role'

    THEN

        RAISE EXCEPTION
            'Trusted backend required'
            USING ERRCODE = '42501';

    END IF;

    -- Actor claims must originate exclusively from
    -- a JWT verified by the trusted Edge Function.
    -- Never accept claims directly from a client body.

    IF jsonb_typeof(p_actor_claims)
        IS DISTINCT FROM 'object'

    OR p_actor_claims->>'role'
        IS DISTINCT FROM 'authenticated'

    OR p_actor_claims->>'sub' IS NULL

    OR p_actor_claims->>'sub'
        !~ v_uuid_pattern

    OR p_actor_claims->>'session_id' IS NULL

    OR p_actor_claims->>'session_id'
        !~ v_uuid_pattern

    OR jsonb_typeof(p_actor_claims->'amr')
        IS DISTINCT FROM 'array'

    OR p_actor_claims->>'exp' IS NULL

    OR p_actor_claims->>'exp'
        !~ '^[0-9]{1,12}$'

    THEN

        RAISE EXCEPTION
            'Invalid actor claims'
            USING ERRCODE = '42501';

    END IF;

    IF (p_actor_claims->>'exp')::numeric

        <= EXTRACT(
            EPOCH FROM clock_timestamp()
        )

    THEN

        RAISE EXCEPTION
            'Actor token expired'
            USING ERRCODE = '42501';

    END IF;

    v_actor :=
        (p_actor_claims->>'sub')::uuid;

    -- ================================================
    -- B. VALIDATE DOCUMENT PARAMETERS
    -- ================================================

    IF p_correspondence_id IS NULL

    OR p_document_id IS NULL

    OR p_document_kind IS NULL

    OR p_document_kind NOT IN (
        'original',
        'attachment'
    )

    THEN

        RAISE EXCEPTION
            'Invalid document identity or kind'
            USING ERRCODE = '22023';

    END IF;

    IF p_title IS NULL

    OR char_length(btrim(p_title))
        NOT BETWEEN 1 AND 500

    OR p_title ~ '[[:cntrl:]]'

    THEN

        RAISE EXCEPTION
            'Invalid document title'
            USING ERRCODE = '22023';

    END IF;

    IF p_original_file_name IS NULL

    OR char_length(p_original_file_name)
        NOT BETWEEN 1 AND 255

    OR p_original_file_name
        !~ '[^[:space:]]'

    OR p_original_file_name
        ~ '[[:cntrl:]/]'

    OR position(
        chr(92) IN p_original_file_name
    ) > 0

    OR lower(p_original_file_name)
        NOT LIKE '%.pdf'

    THEN

        RAISE EXCEPTION
            'Invalid PDF file name'
            USING ERRCODE = '22023';

    END IF;

    IF p_file_size IS NULL

    OR p_file_size
        NOT BETWEEN 1 AND 10485760

    THEN

        RAISE EXCEPTION
            'Invalid PDF file size'
            USING ERRCODE = '22023';

    END IF;

    IF p_checksum IS NULL

    OR p_checksum
        !~ '^[0-9a-f]{64}$'

    THEN

        RAISE EXCEPTION
            'Invalid SHA-256 checksum'
            USING ERRCODE = '22023';

    END IF;

    -- ================================================
    -- C. DERIVE PRIVATE STORAGE PATH
    -- ================================================

    v_path :=

        'correspondence/'

        || p_correspondence_id::text

        || '/'

        || p_document_id::text

        || '.pdf';

    -- ================================================
    -- D. SAVE BACKEND AUTHORIZATION CONTEXT
    -- ================================================

    v_old_claims :=
        current_setting(
            'request.jwt.claims',
            true
        );

    v_old_claim :=
        current_setting(
            'request.jwt.claim',
            true
        );

    v_old_sub :=
        current_setting(
            'request.jwt.claim.sub',
            true
        );

    v_old_role :=
        current_setting(
            'request.jwt.claim.role',
            true
        );

    -- Construct only the minimum verified claims
    -- required by existing authorization functions.

    v_claims := jsonb_build_object(

        'role',
        'authenticated',

        'sub',
        v_actor::text,

        'session_id',
        p_actor_claims->>'session_id',

        'amr',
        p_actor_claims->'amr',

        'exp',
        p_actor_claims->'exp'

    );

    PERFORM set_config(
        'request.jwt.claims',
        v_claims::text,
        true
    );

    PERFORM set_config(
        'request.jwt.claim',
        v_claims::text,
        true
    );

    PERFORM set_config(
        'request.jwt.claim.sub',
        v_actor::text,
        true
    );

    PERFORM set_config(
        'request.jwt.claim.role',
        'authenticated',
        true
    );

    -- This changes transaction-local claims only.
    -- It does not grant or switch database roles.

    -- ================================================
    -- E. REVALIDATE ACTOR AND PARENT RECORD
    -- ================================================

    IF auth.uid() IS DISTINCT FROM v_actor

    OR private.is_authorized_session()
        IS NOT TRUE

    THEN

        RAISE EXCEPTION
            'Actor session is no longer authorized'
            USING ERRCODE = '42501';

    END IF;

    -- Reuse existing correspondence transaction lock.

    PERFORM private.correspondence_workflow_lock(

        p_correspondence_id,

        'correspondence.update'

    );

    IF public.authorize_correspondence_document_upload(
        p_correspondence_id
    ) IS NOT TRUE

    THEN

        RAISE EXCEPTION
            'Document upload access denied'
            USING ERRCODE = '42501';

    END IF;

    IF (p_actor_claims->>'exp')::numeric

        <= EXTRACT(
            EPOCH FROM clock_timestamp()
        )

    THEN

        RAISE EXCEPTION
            'Actor token expired'
            USING ERRCODE = '42501';

    END IF;

    -- ================================================
    -- F. VERIFY PRIVATE STORAGE CONFIGURATION
    -- ================================================

    IF NOT EXISTS (

        SELECT 1
        FROM storage.buckets

        WHERE id = 'upp-documents'
          AND public IS FALSE
          AND file_size_limit = 10485760

          AND allowed_mime_types =
              ARRAY['application/pdf']::text[]

    ) THEN

        RAISE EXCEPTION
            'Invalid document storage configuration'
            USING ERRCODE = '22023';

    END IF;

    -- Verify the stored object exists and its
    -- recorded size and MIME type match.

    IF NOT EXISTS (

        SELECT 1

        FROM storage.objects AS o

        WHERE o.bucket_id = 'upp-documents'

          AND o.name = v_path

          AND o.metadata->>'size'
              = p_file_size::text

          AND o.metadata->>'mimetype'
              = 'application/pdf'

    ) THEN

        RAISE EXCEPTION
            'Stored PDF metadata mismatch'
            USING ERRCODE = '22023';

    END IF;

    -- ================================================
    -- G. IDEMPOTENT REGISTRATION
    -- ================================================

    SELECT d.*

    INTO v_document

    FROM private.correspondence_documents AS d

    WHERE d.id = p_document_id;

    IF FOUND THEN

        -- A retry is allowed only when all document
        -- identity and content metadata match.

        IF v_document.correspondence_id
            IS DISTINCT FROM p_correspondence_id

        OR v_document.created_by
            IS DISTINCT FROM v_actor

        OR v_document.provider
            IS DISTINCT FROM 'supabase'

        OR v_document.storage_reference
            IS DISTINCT FROM v_path

        OR v_document.document_kind
            IS DISTINCT FROM p_document_kind

        OR v_document.title
            IS DISTINCT FROM btrim(p_title)

        OR v_document.original_file_name
            IS DISTINCT FROM p_original_file_name

        OR v_document.file_size
            IS DISTINCT FROM p_file_size

        OR v_document.mime_type
            IS DISTINCT FROM 'application/pdf'

        OR v_document.checksum
            IS DISTINCT FROM p_checksum

        THEN

            RAISE EXCEPTION
                'Document registration conflict'
                USING ERRCODE = '23505';

        END IF;

        v_result := jsonb_build_object(

            'success', true,

            'status', 'already_registered',

            'document_id', v_document.id,

            'correspondence_id',
                v_document.correspondence_id

        );

    ELSE

        -- ============================================
        -- H. REGISTER VALIDATED DOCUMENT
        -- ============================================

        INSERT INTO private.correspondence_documents (

            id,

            correspondence_id,

            document_kind,

            title,

            provider,

            document_url,

            access_level,

            created_by,

            storage_reference,

            original_file_name,

            mime_type,

            file_size,

            checksum

        )

        VALUES (

            p_document_id,

            p_correspondence_id,

            p_document_kind,

            btrim(p_title),

            'supabase',

            NULL,

            'restricted',

            v_actor,

            v_path,

            p_original_file_name,

            'application/pdf',

            p_file_size,

            p_checksum

        )

        RETURNING *

        INTO v_document;

        -- Existing record_audit trigger records
        -- the document registration automatically.

        v_result := jsonb_build_object(

            'success', true,

            'status', 'registered',

            'document_id', v_document.id,

            'correspondence_id',
                v_document.correspondence_id

        );

    END IF;

    -- ================================================
    -- I. RESTORE BACKEND AUTHORIZATION CONTEXT
    -- ================================================

    PERFORM set_config(

        'request.jwt.claims',

        COALESCE(v_old_claims, ''),

        true

    );

    PERFORM set_config(

        'request.jwt.claim',

        COALESCE(v_old_claim, ''),

        true

    );

    PERFORM set_config(

        'request.jwt.claim.sub',

        COALESCE(v_old_sub, ''),

        true

    );

    PERFORM set_config(

        'request.jwt.claim.role',

        COALESCE(v_old_role, ''),

        true

    );

    RETURN v_result;

END;

$function$;

-- =====================================================
-- 03. RESTRICT RPC TO TRUSTED BACKEND
-- =====================================================

REVOKE ALL

ON FUNCTION
public.register_correspondence_document(

    jsonb,
    uuid,
    uuid,
    text,
    text,
    text,
    bigint,
    text

)

FROM PUBLIC,
     anon,
     authenticated,
     service_role;

GRANT EXECUTE

ON FUNCTION
public.register_correspondence_document(

    jsonb,
    uuid,
    uuid,
    text,
    text,
    text,
    bigint,
    text

)

TO service_role;

-- =====================================================
-- 04. FUNCTION DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
public.register_correspondence_document(

    jsonb,
    uuid,
    uuid,
    text,
    text,
    text,
    bigint,
    text

)

IS

    'UPP ONE trusted backend document registration.
     Requires verified actor JWT claims supplied by
     a trusted Edge Function. Revalidates live session,
     document permissions and correspondence access.
     Verifies stored object metadata and supports
     idempotent registration. PDF content and checksum
     must be verified independently by the Edge
     Function. Direct client execution is prohibited.';

-- =====================================================
-- 05. POST-MIGRATION VERIFICATION
-- =====================================================

DO $verify$

DECLARE

    v_function oid;

    v_role text;

BEGIN

    v_function := to_regprocedure(

        'public.register_correspondence_document(jsonb,uuid,uuid,text,text,text,bigint,text)'

    );

    IF v_function IS NULL THEN

        RAISE EXCEPTION
            'Document registration RPC missing';

    END IF;

    IF NOT EXISTS (

        SELECT 1
        FROM pg_proc

        WHERE oid = v_function

          AND prosecdef IS TRUE

          AND provolatile = 'v'

          AND prorettype = 'jsonb'::regtype

          AND proowner =
              'postgres'::regrole

          AND proconfig @>
              ARRAY['search_path=""']::text[]

    ) THEN

        RAISE EXCEPTION
            'Registration RPC configuration invalid';

    END IF;

    IF NOT has_function_privilege(

        'service_role',

        v_function,

        'EXECUTE'

    )

    OR has_function_privilege(

        'service_role',

        v_function,

        'EXECUTE WITH GRANT OPTION'

    )

    OR has_function_privilege(

        'authenticated',

        v_function,

        'EXECUTE'

    )

    OR has_function_privilege(

        'anon',

        v_function,

        'EXECUTE'

    )

    THEN

        RAISE EXCEPTION
            'Invalid registration RPC privileges';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM pg_proc AS p

        CROSS JOIN LATERAL aclexplode(

            COALESCE(

                p.proacl,

                acldefault('f', p.proowner)

            )

        ) AS a

        WHERE p.oid = v_function

          AND a.grantee = 0

          AND a.privilege_type = 'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Unexpected PUBLIC execution privileges';

    END IF;

    FOREACH v_role IN ARRAY ARRAY[

        'anon',

        'authenticated',

        'service_role'

    ]

    LOOP

        IF has_table_privilege(

            v_role,

            'private.correspondence_documents',

            'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

        )

        OR has_any_column_privilege(

            v_role,

            'private.correspondence_documents',

            'SELECT,INSERT,UPDATE,REFERENCES'

        )

        THEN

            RAISE EXCEPTION
                'Unexpected direct document privileges';

        END IF;

    END LOOP;

    IF (

        SELECT COUNT(*)
        FROM public.access_permissions

    ) <> 56

    OR (

        SELECT COUNT(*)
        FROM public.role_permission_assignments

    ) <> 154

    THEN

        RAISE EXCEPTION
            'Authorization baseline changed';

    END IF;

    IF EXISTS (

        SELECT 1
        FROM pg_policies

        WHERE schemaname = 'storage'

          AND tablename = 'objects'

    ) THEN

        RAISE EXCEPTION
            'Unexpected storage policies';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.correspondence_documents
    )

    OR EXISTS (
        SELECT 1
        FROM storage.objects
        WHERE bucket_id = 'upp-documents'
    )

    THEN

        RAISE EXCEPTION
            'Operational document baseline changed';

    END IF;

END;

$verify$;

-- =====================================================
-- 06. COMMIT
-- =====================================================

COMMIT;

SELECT

    'MODULE 3.3A-3A' AS module,

    'PASS' AS result,

    'Secure backend document registration RPC created'
        AS details;
