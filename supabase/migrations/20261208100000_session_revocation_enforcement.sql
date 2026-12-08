-- ============================================
-- UPP ONE
-- Module: 1.4H
-- H-E6B: Session Revocation Enforcement
-- ============================================
--
-- Security principles:
--
-- 1. Verify current JWT session only.
-- 2. Verify session ownership.
-- 3. Reject missing server-side sessions.
-- 4. Reject expired session deadlines.
-- 5. Narrow SECURITY DEFINER boundary.
-- 6. No client access to auth tables.
-- 7. Preserve existing RLS policies.
-- 8. Default deny.
-- ============================================

BEGIN;

-- ============================================
-- PRE-MIGRATION VALIDATION
-- ============================================

DO $precheck$
BEGIN

    IF current_user <> 'postgres' THEN

        RAISE EXCEPTION
            'Migration must run as postgres';

    END IF;

    IF to_regprocedure(
        'private.has_live_session()'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Live session function already exists';

    END IF;

    IF to_regprocedure(
        'private.is_authorized_session()'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Session authorization function missing';

    END IF;

    IF NOT has_table_privilege(
        'postgres',
        'auth.sessions',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Required session read privilege missing';

    END IF;

    IF NOT EXISTS (

        SELECT 1
        FROM pg_catalog.pg_roles
        WHERE rolname = 'postgres'
        AND rolbypassrls

    ) THEN

        RAISE EXCEPTION
            'Required server role capability missing';

    END IF;

    IF has_schema_privilege(
        'authenticated',
        'private',
        'CREATE'
    )

    OR has_schema_privilege(
        'anon',
        'private',
        'CREATE'
    ) THEN

        RAISE EXCEPTION
            'Unsafe private schema privileges';

    END IF;

END;
$precheck$;

-- ============================================
-- CREATE LIVE SESSION VERIFICATION
-- ============================================

CREATE FUNCTION private.has_live_session()

RETURNS boolean

LANGUAGE plpgsql

STABLE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_claims jsonb;

    v_session_id text;

    v_subject text;

    v_uuid_pattern constant text :=
        '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';

BEGIN

    v_claims := auth.jwt();

    IF jsonb_typeof(v_claims)
        IS DISTINCT FROM 'object'

    THEN
        RETURN FALSE;
    END IF;

    IF v_claims ->> 'role'
        IS DISTINCT FROM 'authenticated'

    THEN
        RETURN FALSE;
    END IF;

    v_subject :=
        v_claims ->> 'sub';

    v_session_id :=
        v_claims ->> 'session_id';

    IF v_subject IS NULL

    OR v_subject !~ v_uuid_pattern

    OR v_session_id IS NULL

    OR v_session_id !~ v_uuid_pattern

    THEN

        RETURN FALSE;

    END IF;

    RETURN EXISTS (

        SELECT 1

        FROM auth.sessions AS s

        WHERE s.id =
            v_session_id::uuid

        AND s.user_id =
            v_subject::uuid

        AND (

            s.not_after IS NULL

            OR s.not_after >
                pg_catalog.now()

        )

    );

END;
$function$;

-- ============================================
-- RESTRICT FUNCTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION private.has_live_session()

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE

ON FUNCTION private.has_live_session()

TO authenticated;

COMMENT ON FUNCTION
    private.has_live_session()

IS

    'Verifies existence, ownership and explicit '
    'deadline of the current JWT session. '
    'Returns boolean only. '
    'Does not expose auth session data or '
    'accept arbitrary session identifiers. '
    'Does not independently authorize '
    'operational access.';

-- ============================================
-- UPDATE SESSION AUTHORIZATION FUNCTION
-- ============================================

CREATE OR REPLACE FUNCTION
    private.is_authorized_session()

RETURNS boolean

LANGUAGE plpgsql

STABLE

SECURITY INVOKER

SET search_path = ''

AS $function$

DECLARE

    v_claims jsonb;
    v_amr jsonb;
    v_session_id text;
    v_subject text;

BEGIN

    v_claims := auth.jwt();

    IF v_claims IS NULL

    OR jsonb_typeof(v_claims)
        IS DISTINCT FROM 'object'

    THEN
        RETURN FALSE;
    END IF;

    IF v_claims ->> 'role'
        IS DISTINCT FROM 'authenticated'

    THEN
        RETURN FALSE;
    END IF;

    v_subject :=
        v_claims ->> 'sub';

    v_session_id :=
        v_claims ->> 'session_id';

    IF v_subject IS NULL

    OR v_subject !~
        '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'

    THEN
        RETURN FALSE;
    END IF;

    IF v_session_id IS NULL

    OR v_session_id !~
        '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'

    THEN
        RETURN FALSE;
    END IF;

    v_amr := v_claims -> 'amr';

    IF jsonb_typeof(v_amr)
        IS DISTINCT FROM 'array'

    THEN
        RETURN FALSE;
    END IF;

    IF jsonb_array_length(v_amr) = 0

    THEN
        RETURN FALSE;
    END IF;

    IF EXISTS (

        SELECT 1

        FROM jsonb_array_elements(v_amr)
            AS a(entry)

        WHERE jsonb_typeof(a.entry)
            IS DISTINCT FROM 'object'

        OR a.entry ->> 'method'
            IS DISTINCT FROM 'password'

    ) THEN

        RETURN FALSE;

    END IF;

    -- H-E6: Verify the live server session.

    RETURN private.has_live_session()
        IS TRUE;

END;
$function$;

REVOKE ALL PRIVILEGES

ON FUNCTION private.is_authorized_session()

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE

ON FUNCTION private.is_authorized_session()

TO authenticated;

COMMENT ON FUNCTION
    private.is_authorized_session()

IS

    'UPP ONE password-only session authorization. '
    'Requires a matching live server session '
    'that has not passed its explicit deadline. '
    'Rejects OTP, missing or unsupported '
    'authentication methods. '
    'Does not independently grant roles '
    'or operational permissions.';

-- ============================================
-- POST-MIGRATION VALIDATION
-- ============================================

DO $verify$

DECLARE

    v_live_oid oid;

    v_authorization_oid oid;

    v_function_oid oid;

BEGIN

    v_live_oid := to_regprocedure(
        'private.has_live_session()'
    );

    v_authorization_oid := to_regprocedure(
        'private.is_authorized_session()'
    );

    IF v_live_oid IS NULL

    OR v_authorization_oid IS NULL

    THEN

        RAISE EXCEPTION
            'Required session functions missing';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        WHERE p.oid = v_live_oid

        AND p.prosecdef

        AND p.provolatile = 's'

        AND p.pronargs = 0

        AND p.prorettype =
            'boolean'::regtype

        AND pg_catalog.pg_get_userbyid(
            p.proowner
        ) = 'postgres'

        AND p.proconfig @>
            ARRAY['search_path=""']::text[]

    ) THEN

        RAISE EXCEPTION
            'Live session function security mismatch';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        WHERE p.oid = v_authorization_oid

        AND NOT p.prosecdef

        AND p.provolatile = 's'

        AND p.pronargs = 0

        AND p.prorettype =
            'boolean'::regtype

        AND p.proconfig @>
            ARRAY['search_path=""']::text[]

    ) THEN

        RAISE EXCEPTION
            'Authorization function security mismatch';

    END IF;

    FOREACH v_function_oid IN ARRAY ARRAY[
        v_live_oid,
        v_authorization_oid
    ]

    LOOP

        IF has_function_privilege(
            'anon',
            v_function_oid,
            'EXECUTE'
        )

        OR NOT has_function_privilege(
            'authenticated',
            v_function_oid,
            'EXECUTE'
        )

        OR has_function_privilege(
            'authenticated',
            v_function_oid,
            'EXECUTE WITH GRANT OPTION'
        )

        THEN

            RAISE EXCEPTION
                'Unexpected function privileges';

        END IF;

        IF EXISTS (

            SELECT 1

            FROM pg_catalog.pg_proc AS p

            CROSS JOIN LATERAL aclexplode(

                COALESCE(
                    p.proacl,
                    acldefault(
                        'f',
                        p.proowner
                    )
                )

            ) AS a

            WHERE p.oid = v_function_oid

            AND a.grantee = 0

            AND a.privilege_type =
                'EXECUTE'

        ) THEN

            RAISE EXCEPTION
                'Unexpected PUBLIC execution privilege';

        END IF;

    END LOOP;

    IF has_any_column_privilege(
        'anon',
        'auth.sessions',
        'SELECT'
    )

    OR has_any_column_privilege(
        'authenticated',
        'auth.sessions',
        'SELECT'
    )

    THEN

        RAISE EXCEPTION
            'Client auth session data exposure';

    END IF;

    IF (

        SELECT COUNT(*)

        FROM pg_catalog.pg_policies

        WHERE schemaname = 'public'

        AND policyname =
            'session_isolation_required'

        AND permissive =
            'RESTRICTIVE'

        AND cmd = 'ALL'

        AND roles =
            ARRAY['authenticated']::name[]

        AND tablename IN (

            'access_roles',

            'user_access_profiles',

            'user_role_assignments',

            'access_permissions',

            'role_permission_assignments'

        )

    ) <> 5 THEN

        RAISE EXCEPTION
            'Session isolation policies mismatch';

    END IF;

    IF (

        SELECT COUNT(*)
        FROM public.access_roles

    ) <> 8

    OR (

        SELECT COUNT(*)
        FROM public.access_permissions

    ) <> 56

    OR (

        SELECT COUNT(*)
        FROM public.role_permission_assignments

    ) <> 154

    THEN

        RAISE EXCEPTION
            'Authorization baseline mismatch';

    END IF;

    RAISE NOTICE
        'UPP ONE live session enforcement installed';

END;
$verify$;

COMMIT;
