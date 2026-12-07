-- ============================================
-- UPP ONE
-- Module: H-E3E-1
-- Server Permission Enforcement Function
-- ============================================
--
-- Function:
-- private.has_permission(text)
--
-- Security principles:
--
-- 1. Current authenticated identity only.
-- 2. Eligible active account only.
-- 3. Registered permission codes only.
-- 4. Union of explicitly assigned roles.
-- 5. Default deny.
-- 6. SECURITY INVOKER.
-- 7. Empty search_path.
-- 8. No anonymous execution.
-- 9. No direct data modification.
-- ============================================

BEGIN;

-- ============================================
-- PRE-MIGRATION VALIDATION
-- ============================================

DO $precheck$
BEGIN

    IF EXISTS (

        SELECT 1

        FROM pg_proc AS p

        JOIN pg_namespace AS n
            ON n.oid = p.pronamespace

        WHERE n.nspname = 'private'

        AND p.proname = 'has_permission'

    ) THEN

        RAISE EXCEPTION
            'Unexpected existing has_permission function';

    END IF;

    IF to_regprocedure(
        'private.is_access_eligible()'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Eligibility function is missing';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_roles
    ) <> 8 THEN

        RAISE EXCEPTION
            'Expected exactly 8 access roles';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN

        RAISE EXCEPTION
            'Expected exactly 56 permissions';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.role_permission_assignments
    ) <> 154 THEN

        RAISE EXCEPTION
            'Expected exactly 154 permission mappings';

    END IF;

    IF NOT has_schema_privilege(
        'authenticated',
        'private',
        'USAGE'
    ) THEN

        RAISE EXCEPTION
            'Private schema usage unavailable';

    END IF;

    IF NOT has_function_privilege(
        'authenticated',
        'private.is_access_eligible()',
        'EXECUTE'
    ) THEN

        RAISE EXCEPTION
            'Eligibility function execution unavailable';

    END IF;

    IF NOT has_table_privilege(
        'authenticated',
        'public.user_role_assignments',
        'SELECT'
    )

    OR NOT has_table_privilege(
        'authenticated',
        'public.access_permissions',
        'SELECT'
    )

    OR NOT has_table_privilege(
        'authenticated',
        'public.role_permission_assignments',
        'SELECT'
    )

    THEN

        RAISE EXCEPTION
            'Required read privileges unavailable';

    END IF;

END;
$precheck$;

-- ============================================
-- CREATE SERVER PERMISSION FUNCTION
-- ============================================

CREATE FUNCTION private.has_permission (

    p_permission_code text

)

RETURNS boolean

LANGUAGE sql

STABLE

SECURITY INVOKER

SET search_path = ''

AS $function$

    SELECT CASE

        -- Reject missing permission input.

        WHEN p_permission_code IS NULL

        THEN FALSE

        -- Reject missing user identity.

        WHEN auth.uid() IS NULL

        THEN FALSE

        -- Reject accounts that do not meet
        -- the established eligibility policy.

        WHEN private.is_access_eligible()
            IS NOT TRUE

        THEN FALSE

        -- Check explicitly assigned permissions
        -- for the current authenticated user.

        ELSE EXISTS (

            SELECT 1

            FROM public.user_role_assignments AS ura

            JOIN public.role_permission_assignments AS rpa

                ON rpa.role_code = ura.role_code

            JOIN public.access_permissions AS ap

                ON ap.code = rpa.permission_code

            WHERE ura.user_id = auth.uid()

            AND ap.code = p_permission_code

        )

    END;

$function$;

-- ============================================
-- REMOVE DEFAULT EXECUTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION private.has_permission(text)

FROM PUBLIC, anon, authenticated;

-- ============================================
-- ALLOW AUTHENTICATED EXECUTION ONLY
-- ============================================

GRANT EXECUTE

ON FUNCTION private.has_permission(text)

TO authenticated;

-- ============================================
-- FUNCTION DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION private.has_permission(text)

IS

    'Checks whether the current eligible UPP ONE '
    'user possesses an explicitly assigned '
    'permission through any assigned role. '
    'Returns false for null, unknown or unassigned '
    'permission codes and ineligible accounts. '
    'Uses SECURITY INVOKER and existing RLS. '
    'Does not authorize record-specific operations '
    'without additional applicable policies.';

-- ============================================
-- POST-MIGRATION VALIDATION
-- ============================================

DO $verify$
DECLARE

    v_function_oid oid;

BEGIN

    v_function_oid := to_regprocedure(
        'private.has_permission(text)'
    );

    IF v_function_oid IS NULL THEN

        RAISE EXCEPTION
            'Permission function was not created';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_proc AS p

        JOIN pg_language AS l
            ON l.oid = p.prolang

        WHERE p.oid = v_function_oid

        AND p.prorettype = 'boolean'::regtype

        AND p.pronargs = 1

        AND p.provolatile = 's'

        AND NOT p.prosecdef

        AND NOT p.proisstrict

        AND l.lanname = 'sql'

        AND p.proconfig @>
            ARRAY['search_path=""']::text[]

    ) THEN

        RAISE EXCEPTION
            'Function security configuration mismatch';

    END IF;

    IF NOT has_function_privilege(

        'authenticated',

        v_function_oid,

        'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Authenticated EXECUTE is missing';

    END IF;

    IF has_function_privilege(

        'anon',

        v_function_oid,

        'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Anonymous EXECUTE detected';

    END IF;

    IF has_function_privilege(

        'authenticated',

        v_function_oid,

        'EXECUTE WITH GRANT OPTION'

    ) THEN

        RAISE EXCEPTION
            'Unexpected authenticated grant option';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM pg_proc AS p

        CROSS JOIN LATERAL aclexplode(

            COALESCE(

                p.proacl,

                acldefault('f', p.proowner)

            )

        ) AS acl

        WHERE p.oid = v_function_oid

        AND acl.grantee = 0

        AND acl.privilege_type = 'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'PUBLIC execution privilege detected';

    END IF;

    IF private.has_permission(NULL::text)
        IS DISTINCT FROM FALSE

    THEN

        RAISE EXCEPTION
            'NULL permission must return false';

    END IF;

    RAISE NOTICE
        'UPP ONE has_permission function installed';

END;
$verify$;

COMMIT;
