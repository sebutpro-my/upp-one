
BEGIN;

-- =====================================================
-- UPP ONE
-- MODULE 3.4B-1
-- SECURE DOCUMENT ACCESS SQL MIGRATION
-- Version: 1.0
-- Date: 2026-12-17
-- =====================================================

-- =====================================================
-- 01. PRIVATE DOCUMENT READ AUTHORIZATION
-- =====================================================

CREATE OR REPLACE FUNCTION
private.correspondence_document_can_read(
    p_document private.correspondence_documents,
    p_parent private.correspondence
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$

    SELECT COALESCE(

        auth.uid() IS NOT NULL

        AND private.is_authorized_session()
            IS TRUE

        AND private.is_access_eligible()
            IS TRUE

        AND private.has_permission(
            'correspondence.view'
        ) IS TRUE

        AND private.has_permission(
            'documents.view'
        ) IS TRUE

        AND p_document.id IS NOT NULL

        AND p_parent.id IS NOT NULL

        AND p_document.correspondence_id =
            p_parent.id

        AND private.correspondence_can_read(
            p_parent
        ) IS TRUE

        AND p_document.provider = 'supabase'

        AND p_document.mime_type =
            'application/pdf'

        AND (

            -- Normal documents follow parent
            -- correspondence visibility.

            p_document.access_level = 'normal'

            OR (

                -- Restricted documents require
                -- additional authorization.

                p_document.access_level =
                    'restricted'

                AND (

                    private.has_role(
                        'management'
                    ) IS TRUE

                    OR private.has_role(
                        'unit_head'
                    ) IS TRUE

                    OR p_parent.created_by =
                        auth.uid()

                    OR EXISTS (

                        SELECT 1

                        FROM
                            private.correspondence_assignments
                            AS a

                        WHERE a.correspondence_id =
                            p_parent.id

                          AND a.assignee_user_id =
                            auth.uid()

                          AND a.status IN (
                              'pending',
                              'in_progress'
                          )

                    )

                )

            )

        ),

        FALSE

    );

$function$;


ALTER FUNCTION
private.correspondence_document_can_read(
    private.correspondence_documents,
    private.correspondence
)
OWNER TO postgres;


REVOKE ALL ON FUNCTION
private.correspondence_document_can_read(
    private.correspondence_documents,
    private.correspondence
)
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION
private.correspondence_document_can_read(
    private.correspondence_documents,
    private.correspondence
)
TO postgres;


-- =====================================================
-- 02. PUBLIC DOCUMENT LIST RPC
-- =====================================================

CREATE OR REPLACE FUNCTION
public.list_correspondence_documents(
    p_correspondence_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$

DECLARE

    v_actor uuid;

    v_parent private.correspondence;

    v_documents jsonb;

    v_can_download boolean;

BEGIN

    -- A. Validate live session and permissions.

    v_actor :=
        private.correspondence_require_access(
            'documents.view'
        );

    IF v_actor IS NULL THEN

        RAISE EXCEPTION
            'Document access denied'
            USING ERRCODE = '42501';

    END IF;

    -- B. Validate correspondence identity.

    IF p_correspondence_id IS NULL THEN

        RAISE EXCEPTION
            'Invalid correspondence identity'
            USING ERRCODE = '22023';

    END IF;

    -- C. Validate parent correspondence access.

    SELECT c.*

    INTO v_parent

    FROM private.correspondence AS c

    WHERE c.id = p_correspondence_id

      AND private.correspondence_can_read(c)
          IS TRUE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Correspondence not found'
            USING ERRCODE = 'P0002';

    END IF;

    -- D. Determine download permission.
    -- Preview permission alone does not grant
    -- the official download operation.

    v_can_download :=
        private.has_permission(
            'documents.export'
        ) IS TRUE;

    -- E. Return authorized metadata only.
    -- Never expose private storage paths,
    -- external URLs, checksums or signed URLs.

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'id',
                d.id,

                'correspondence_id',
                d.correspondence_id,

                'document_group_id',
                d.document_group_id,

                'document_version',
                d.document_version,

                'document_kind',
                d.document_kind,

                'title',
                d.title,

                'provider',
                d.provider,

                'access_level',
                d.access_level,

                'original_file_name',
                d.original_file_name,

                'mime_type',
                d.mime_type,

                'file_size',
                d.file_size,

                'created_at',
                d.created_at,

                'can_preview',
                TRUE,

                'can_download',
                v_can_download

            )

            ORDER BY
                d.created_at DESC,
                d.id DESC

        ),

        '[]'::jsonb

    )

    INTO v_documents

    FROM private.correspondence_documents AS d

    WHERE d.correspondence_id =
        v_parent.id

      AND private.correspondence_document_can_read(
          d,
          v_parent
      ) IS TRUE;

    RETURN jsonb_build_object(

        'success',
        TRUE,

        'correspondence_id',
        v_parent.id,

        'documents',
        v_documents

    );

END;

$function$;


ALTER FUNCTION
public.list_correspondence_documents(uuid)
OWNER TO postgres;


REVOKE ALL ON FUNCTION
public.list_correspondence_documents(uuid)
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION
public.list_correspondence_documents(uuid)
TO authenticated;


-- =====================================================
-- 03. PUBLIC DOCUMENT ACCESS AUTHORIZATION RPC
-- =====================================================

CREATE OR REPLACE FUNCTION
public.authorize_correspondence_document_access(
    p_correspondence_id uuid,
    p_document_id uuid,
    p_action text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$

DECLARE

    v_actor uuid;

    v_parent private.correspondence;

    v_document private.correspondence_documents;

    v_expected_path text;

BEGIN

    -- A. Validate live session and view permission.

    v_actor :=
        private.correspondence_require_access(
            'documents.view'
        );

    IF v_actor IS NULL THEN

        RETURN FALSE;

    END IF;

    -- B. Reject missing identities.

    IF p_correspondence_id IS NULL

    OR p_document_id IS NULL

    THEN

        RETURN FALSE;

    END IF;

    -- C. Allow supported actions only.

    IF p_action IS NULL

    OR p_action NOT IN (
        'preview',
        'download'
    )

    THEN

        RETURN FALSE;

    END IF;

    -- D. Require explicit export permission
    -- for the official download operation.

    IF p_action = 'download'

    AND private.has_permission(
        'documents.export'
    ) IS NOT TRUE

    THEN

        RETURN FALSE;

    END IF;

    -- E. Validate parent correspondence access.

    SELECT c.*

    INTO v_parent

    FROM private.correspondence AS c

    WHERE c.id = p_correspondence_id

      AND private.correspondence_can_read(c)
          IS TRUE;

    IF NOT FOUND THEN

        RETURN FALSE;

    END IF;

    -- F. Resolve document from the specified
    -- parent correspondence only.

    SELECT d.*

    INTO v_document

    FROM private.correspondence_documents AS d

    WHERE d.id = p_document_id

      AND d.correspondence_id =
          v_parent.id;

    IF NOT FOUND THEN

        RETURN FALSE;

    END IF;

    -- G. Enforce normal / restricted access.

    IF private.correspondence_document_can_read(
        v_document,
        v_parent
    ) IS NOT TRUE

    THEN

        RETURN FALSE;

    END IF;

    -- H. Validate supported document provider.

    IF v_document.provider
        IS DISTINCT FROM 'supabase'

    OR v_document.mime_type
        IS DISTINCT FROM 'application/pdf'

    OR v_document.document_url IS NOT NULL

    OR v_document.file_size IS NULL

    OR v_document.file_size
        NOT BETWEEN 1 AND 10485760

    THEN

        RETURN FALSE;

    END IF;

    -- I. Derive trusted storage path.
    -- Never accept a storage path from a client.

    v_expected_path :=

        'correspondence/'

        || v_parent.id::text

        || '/'

        || v_document.id::text

        || '.pdf';

    IF v_document.storage_reference

        IS DISTINCT FROM v_expected_path

    THEN

        RETURN FALSE;

    END IF;

    -- J. Verify private storage configuration.

    IF NOT EXISTS (

        SELECT 1

        FROM storage.buckets AS b

        WHERE b.id = 'upp-documents'

          AND b.public IS FALSE

          AND b.file_size_limit = 10485760

          AND b.allowed_mime_types =
              ARRAY['application/pdf']::text[]

    )

    THEN

        RETURN FALSE;

    END IF;

    -- K. Verify that the registered object exists
    -- and its recorded metadata matches.

    IF NOT EXISTS (

        SELECT 1

        FROM storage.objects AS o

        WHERE o.bucket_id = 'upp-documents'

          AND o.name = v_expected_path

          AND o.metadata->>'size' =
              v_document.file_size::text

          AND o.metadata->>'mimetype' =
              'application/pdf'

    )

    THEN

        RETURN FALSE;

    END IF;

    -- L. Authorization successful.
    -- Return boolean only.
    -- Signed URLs are issued exclusively by
    -- the trusted access Edge Function.

    RETURN TRUE;

END;

$function$;


ALTER FUNCTION
public.authorize_correspondence_document_access(
    uuid,
    uuid,
    text
)
OWNER TO postgres;


REVOKE ALL ON FUNCTION
public.authorize_correspondence_document_access(
    uuid,
    uuid,
    text
)
FROM PUBLIC, anon, authenticated, service_role;


GRANT EXECUTE ON FUNCTION
public.authorize_correspondence_document_access(
    uuid,
    uuid,
    text
)
TO authenticated;


-- =====================================================
-- 04. TRANSACTION SAFETY ASSERTIONS
-- =====================================================

DO $verification$

BEGIN

    -- Private helper must remain inaccessible
    -- to ordinary client roles.

    IF has_function_privilege(
        'authenticated',
        'private.correspondence_document_can_read(private.correspondence_documents,private.correspondence)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'anon',
        'private.correspondence_document_can_read(private.correspondence_documents,private.correspondence)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'service_role',
        'private.correspondence_document_can_read(private.correspondence_documents,private.correspondence)',
        'EXECUTE'
    )

    THEN

        RAISE EXCEPTION
            'Private document helper access violation';

    END IF;

    -- Public RPCs must allow authenticated callers.

    IF NOT has_function_privilege(
        'authenticated',
        'public.list_correspondence_documents(uuid)',
        'EXECUTE'
    )

    OR NOT has_function_privilege(
        'authenticated',
        'public.authorize_correspondence_document_access(uuid,uuid,text)',
        'EXECUTE'
    )

    THEN

        RAISE EXCEPTION
            'Authenticated document RPC grant missing';

    END IF;

    -- Anonymous callers must remain denied.

    IF has_function_privilege(
        'anon',
        'public.list_correspondence_documents(uuid)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'anon',
        'public.authorize_correspondence_document_access(uuid,uuid,text)',
        'EXECUTE'
    )

    THEN

        RAISE EXCEPTION
            'Anonymous document RPC access violation';

    END IF;

    -- Service role must not call user-facing RPCs.

    IF has_function_privilege(
        'service_role',
        'public.list_correspondence_documents(uuid)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'service_role',
        'public.authorize_correspondence_document_access(uuid,uuid,text)',
        'EXECUTE'
    )

    THEN

        RAISE EXCEPTION
            'Unexpected service role document RPC grant';

    END IF;

    -- Preserve document table RLS.

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_class AS c

        JOIN pg_catalog.pg_namespace AS n
          ON n.oid = c.relnamespace

        WHERE n.nspname = 'private'

          AND c.relname =
              'correspondence_documents'

          AND c.relrowsecurity IS TRUE

    )

    THEN

        RAISE EXCEPTION
            'Document table RLS must remain enabled';

    END IF;

    -- Preserve private storage configuration.

    IF NOT EXISTS (

        SELECT 1

        FROM storage.buckets AS b

        WHERE b.id = 'upp-documents'

          AND b.public IS FALSE

          AND b.file_size_limit = 10485760

          AND b.allowed_mime_types =
              ARRAY['application/pdf']::text[]

    )

    THEN

        RAISE EXCEPTION
            'Private document bucket configuration mismatch';

    END IF;

    -- Preserve the approved RBAC baseline.

    IF (SELECT COUNT(*)
        FROM public.access_roles) <> 8

    OR (SELECT COUNT(*)
        FROM public.access_permissions) <> 56

    OR (SELECT COUNT(*)
        FROM public.role_permission_assignments) <> 154

    OR (SELECT COUNT(*)
        FROM public.access_permissions
        WHERE module_code = 'documents') <> 9

    OR (SELECT COUNT(*)
        FROM public.role_permission_assignments
        WHERE permission_code LIKE 'documents.%') <> 27

    THEN

        RAISE EXCEPTION
            'RBAC baseline mismatch';

    END IF;

END;

$verification$;


-- =====================================================
-- 05. COMMIT MIGRATION
-- =====================================================

COMMIT;


-- =====================================================
-- 06. MIGRATION RESULT
-- =====================================================

SELECT

    'MODULE 3.4B-1' AS module,

    'PASS' AS result,

    'Secure document access RPC migration completed'
        AS details;
