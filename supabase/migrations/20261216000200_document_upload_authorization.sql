
-- =====================================================
-- UPP ONE
-- MODULE 3.3A-2
-- DOCUMENT UPLOAD AUTHORIZATION FOUNDATION
-- =====================================================

BEGIN;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';

-- =====================================================
-- 01. PRE-MIGRATION CHECK
-- =====================================================

DO $check$
BEGIN

    IF to_regprocedure(
        'private.correspondence_require_access(text)'
    ) IS NULL

    OR to_regprocedure(
        'private.correspondence_can_read(private.correspondence)'
    ) IS NULL

    OR to_regprocedure(
        'private.is_authorized_session()'
    ) IS NULL

    OR to_regprocedure(
        'private.has_permission(text)'
    ) IS NULL

    THEN

        RAISE EXCEPTION
            'Required authorization functions missing';

    END IF;

    IF to_regprocedure(
        'public.authorize_correspondence_document_upload(uuid)'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Document authorization RPC already exists';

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
            'Private document storage is not ready';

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

END;
$check$;

-- =====================================================
-- 02. CREATE AUTHORIZATION RPC
-- =====================================================

CREATE FUNCTION
public.authorize_correspondence_document_upload(
    p_correspondence_id uuid
)

RETURNS boolean

LANGUAGE plpgsql

STABLE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_actor uuid;
    v_record private.correspondence;

BEGIN

    -- A. Validate session and correspondence access.

    v_actor :=
        private.correspondence_require_access(
            'correspondence.view'
        );

    -- B. Validate document permissions.

    IF private.has_permission(
        'documents.view'
    ) IS NOT TRUE

    OR private.has_permission(
        'documents.create'
    ) IS NOT TRUE

    OR private.has_permission(
        'correspondence.update'
    ) IS NOT TRUE

    THEN

        RETURN FALSE;

    END IF;

    -- C. Validate correspondence identity.

    IF p_correspondence_id IS NULL THEN

        RETURN FALSE;

    END IF;

    -- D. Check parent record visibility.

    SELECT c.*

    INTO v_record

    FROM private.correspondence AS c

    WHERE c.id = p_correspondence_id

      AND private.correspondence_can_read(c)
          IS TRUE;

    IF NOT FOUND THEN

        RETURN FALSE;

    END IF;

    -- E. Reject closed correspondence records.

    IF v_record.archived_at IS NOT NULL

    OR v_record.status IN (
        'cancelled',
        'completed',
        'sent'
    )

    THEN

        RETURN FALSE;

    END IF;

    -- F. Restrict upload to the record creator
    --    or an active assigned PIC.
    --    Reading a record alone does not grant
    --    permission to attach documents.

    IF v_record.created_by
        IS DISTINCT FROM v_actor

    AND NOT EXISTS (

        SELECT 1

        FROM private.correspondence_assignments
            AS a

        WHERE a.correspondence_id =
            v_record.id

          AND a.assignee_user_id = v_actor

          AND a.status IN (
              'pending',
              'in_progress'
          )

    )

    THEN

        RETURN FALSE;

    END IF;

    RETURN TRUE;

END;

$function$;

-- =====================================================
-- 03. RESTRICT FUNCTION EXECUTION
-- =====================================================

REVOKE ALL

ON FUNCTION
public.authorize_correspondence_document_upload(
    uuid
)

FROM PUBLIC,
     anon,
     authenticated,
     service_role;

GRANT EXECUTE

ON FUNCTION
public.authorize_correspondence_document_upload(
    uuid
)

TO authenticated;

-- =====================================================
-- 04. FUNCTION DOCUMENTATION
-- =====================================================

COMMENT ON FUNCTION
public.authorize_correspondence_document_upload(
    uuid
)

IS
    'UPP ONE document upload authorization precheck.
     Requires an authorized live session, document
     permissions, correspondence update permission,
     parent record visibility and creator or active
     PIC eligibility. Does not grant storage access
     or perform document mutations. Authorization
     must be revalidated during final registration.';

-- =====================================================
-- 05. POST-MIGRATION VERIFICATION
-- =====================================================

DO $verify$
DECLARE

    v_function oid;

BEGIN

    v_function := to_regprocedure(
        'public.authorize_correspondence_document_upload(uuid)'
    );

    IF v_function IS NULL THEN

        RAISE EXCEPTION
            'Document authorization RPC missing';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_proc

        WHERE oid = v_function
          AND prosecdef IS TRUE
          AND provolatile = 's'
          AND prorettype = 'boolean'::regtype

          AND proconfig @>
              ARRAY['search_path=""']::text[]

    ) THEN

        RAISE EXCEPTION
            'RPC security configuration invalid';

    END IF;

    IF NOT has_function_privilege(
        'authenticated',
        v_function,
        'EXECUTE'
    )

    OR has_function_privilege(
        'anon',
        v_function,
        'EXECUTE'
    )

    OR has_function_privilege(
        'service_role',
        v_function,
        'EXECUTE'
    )

    OR has_function_privilege(
        'authenticated',
        v_function,
        'EXECUTE WITH GRANT OPTION'
    )

    THEN

        RAISE EXCEPTION
            'Unexpected RPC execution privileges';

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
            'Unexpected PUBLIC execution privilege';

    END IF;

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
            'Storage access unexpectedly enabled';

    END IF;

END;
$verify$;

-- =====================================================
-- 06. COMMIT
-- =====================================================

COMMIT;

SELECT
    'MODULE 3.3A-2' AS module,
    'PASS' AS result,
    'Document upload authorization RPC created'
        AS details;
