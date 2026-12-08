-- ============================================
-- UPP ONE
-- Module: 1.4H
-- H-E5B: Server-side Session Isolation
-- ============================================
--
-- Security principles:
--
-- 1. Password-only operational authorization.
-- 2. Recovery and OTP sessions denied.
-- 3. Missing or unknown AMR denied.
-- 4. SECURITY INVOKER.
-- 5. Empty search_path.
-- 6. Preserve existing RLS policies.
-- 7. No additional auth table privileges.
-- 8. No changes to roles or permissions.
-- ============================================

BEGIN;

-- ============================================
-- PRE-MIGRATION VALIDATION
-- ============================================

DO $precheck$
DECLARE
    v_table text;
BEGIN

    IF to_regprocedure(
        'private.is_authorized_session()'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Session authorization function already exists';

    END IF;

    IF to_regprocedure(
        'private.is_access_eligible()'
    ) IS NULL

    OR to_regprocedure(
        'private.has_permission(text)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Required authorization functions missing';

    END IF;

    FOREACH v_table IN ARRAY ARRAY[
        'access_roles',
        'user_access_profiles',
        'user_role_assignments',
        'access_permissions',
        'role_permission_assignments'
    ]
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM pg_catalog.pg_class AS c
            JOIN pg_catalog.pg_namespace AS n
                ON n.oid = c.relnamespace
            WHERE n.nspname = 'public'
            AND c.relname = v_table
            AND c.relrowsecurity
        ) THEN

            RAISE EXCEPTION
                'Required RLS table unavailable: %',
                v_table;

        END IF;

    END LOOP;

END;
$precheck$;

-- ============================================
-- CREATE SESSION AUTHORIZATION FUNCTION
-- ============================================

CREATE FUNCTION private.is_authorized_session()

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

    v_subject := v_claims ->> 'sub';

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

    -- Every authentication method must
    -- be password under the current
    -- UPP ONE authentication policy.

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

    RETURN TRUE;

END;
$function$;

-- ============================================
-- FUNCTION PRIVILEGES
-- ============================================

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
    'Rejects OTP, recovery, missing or unsupported '
    'authentication methods. Does not independently '
    'grant account eligibility, roles or permissions. '
    'Relies on trusted server-validated JWT claims. '
    'Does not verify session revocation in auth.sessions.';

-- ============================================
-- ADD RESTRICTIVE SESSION POLICIES
-- ============================================

CREATE POLICY session_isolation_required

ON public.access_roles

AS RESTRICTIVE

FOR ALL

TO authenticated

USING (
    (SELECT private.is_authorized_session())
        IS TRUE
)

WITH CHECK (
    (SELECT private.is_authorized_session())
        IS TRUE
);

CREATE POLICY session_isolation_required

ON public.user_access_profiles

AS RESTRICTIVE

FOR ALL

TO authenticated

USING (
    (SELECT private.is_authorized_session())
        IS TRUE
)

WITH CHECK (
    (SELECT private.is_authorized_session())
        IS TRUE
);

CREATE POLICY session_isolation_required

ON public.user_role_assignments

AS RESTRICTIVE

FOR ALL

TO authenticated

USING (
    (SELECT private.is_authorized_session())
        IS TRUE
)

WITH CHECK (
    (SELECT private.is_authorized_session())
        IS TRUE
);

CREATE POLICY session_isolation_required

ON public.access_permissions

AS RESTRICTIVE

FOR ALL

TO authenticated

USING (
    (SELECT private.is_authorized_session())
        IS TRUE
)

WITH CHECK (
    (SELECT private.is_authorized_session())
        IS TRUE
);

CREATE POLICY session_isolation_required

ON public.role_permission_assignments

AS RESTRICTIVE

FOR ALL

TO authenticated

USING (
    (SELECT private.is_authorized_session())
        IS TRUE
)

WITH CHECK (
    (SELECT private.is_authorized_session())
        IS TRUE
);

-- ============================================
-- POST-MIGRATION VALIDATION
-- ============================================

DO $verify$
DECLARE

    v_function_oid oid;

BEGIN

    v_function_oid := to_regprocedure(
        'private.is_authorized_session()'
    );

    IF v_function_oid IS NULL THEN

        RAISE EXCEPTION
            'Session authorization function missing';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        WHERE p.oid = v_function_oid

        AND NOT p.prosecdef

        AND p.provolatile = 's'

        AND p.prorettype =
            'boolean'::regtype

        AND p.proconfig @>
            ARRAY['search_path=""']::text[]

    ) THEN

        RAISE EXCEPTION
            'Session function security mismatch';

    END IF;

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
    ) THEN

        RAISE EXCEPTION
            'Unexpected session function privileges';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        CROSS JOIN LATERAL aclexplode(
            COALESCE(
                p.proacl,
                acldefault('f', p.proowner)
            )
        ) AS a

        WHERE p.oid = v_function_oid

        AND a.grantee = 0

        AND a.privilege_type = 'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Unexpected PUBLIC execution privilege';

    END IF;

    IF (

        SELECT COUNT(*)

        FROM pg_catalog.pg_policies

        WHERE schemaname = 'public'

        AND policyname =
            'session_isolation_required'

        AND permissive = 'RESTRICTIVE'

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
            'Session isolation policy mismatch';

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

    ) <> 154 THEN

        RAISE EXCEPTION
            'Authorization baseline mismatch';

    END IF;

    RAISE NOTICE
        'UPP ONE session isolation installed';

END;
$verify$;

COMMIT;
