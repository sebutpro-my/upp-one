
-- ============================================
-- UPP ONE
-- MODULE 1.5B-2B-8C-6B
-- REGISTRATION REQUEST FOUNDATION
-- PERMANENT DATABASE MIGRATION
-- ============================================

BEGIN;

-- ============================================
-- 00. PRE-DEPLOYMENT SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF to_regclass(
        'private.staff_registration_requests'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Registration request table already exists';

    END IF;

    IF to_regprocedure(
        'public.reserve_staff_registration(uuid,text,text,jsonb)'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Registration reservation RPC already exists';

    END IF;

    IF to_regprocedure(
        'public.authorize_account_operation(text)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Authorization gateway is missing';

    END IF;

    IF to_regprocedure(
        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Account provisioning RPC is missing';

    END IF;

    IF to_regprocedure(
        'public.manage_account_status(uuid,text)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Account status RPC is missing';

    END IF;

    IF to_regclass(
        'private.account_activity_log'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Account activity log is missing';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM auth.users

        WHERE id::text LIKE
            '15500000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1

        FROM auth.sessions

        WHERE id::text LIKE
            '15500000-0000-4000-9000-%'

    ) OR EXISTS (

        SELECT 1

        FROM public.user_access_profiles

        WHERE user_id::text LIKE
            '15500000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1

        FROM public.user_role_assignments

        WHERE user_id::text LIKE
            '15500000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1

        FROM public.staff_profiles

        WHERE user_id::text LIKE
            '15500000-0000-4000-8000-%'

    ) THEN

        RAISE EXCEPTION
            'Temporary test data still exists';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM public.user_access_profiles AS ap

        JOIN public.user_role_assignments AS ra
            ON ra.user_id = ap.user_id

        WHERE ap.status = 'active'

        AND ra.role_code = 'system_admin'

    ) THEN

        RAISE EXCEPTION
            'No active system administrator found';

    END IF;

END;
$check$;

-- ============================================
-- 01. PRIVATE REGISTRATION REQUEST TABLE
-- ============================================

CREATE TABLE private.staff_registration_requests (

    request_id uuid PRIMARY KEY,

    actor_user_id uuid NOT NULL,

    login_email text NOT NULL UNIQUE,

    role_code text NOT NULL
        REFERENCES public.access_roles(code),

    profile_data jsonb NOT NULL,

    target_user_id uuid UNIQUE,

    status text NOT NULL DEFAULT 'reserved',

    created_at timestamptz NOT NULL DEFAULT now(),

    updated_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT registration_email_check

        CHECK (

            login_email = lower(btrim(login_email))

            AND char_length(login_email) <= 254

            AND login_email ~
                '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'

        ),

    CONSTRAINT registration_role_check

        CHECK (

            role_code IN (

                'management',

                'technical_officer',

                'administration',

                'finance',

                'operational_support',

                'viewer'

            )

        ),

    CONSTRAINT registration_profile_check

        CHECK (
            jsonb_typeof(profile_data) = 'object'
        ),

    CONSTRAINT registration_status_check

        CHECK (

            status IN (

                'reserved',

                'auth_created',

                'profile_created',

                'completed',

                'recovery_required'

            )

        ),

    CONSTRAINT registration_target_check

        CHECK (

            (
                status = 'reserved'
                AND target_user_id IS NULL
            )

            OR

            (
                status IN (
                    'auth_created',
                    'profile_created',
                    'completed'
                )

                AND target_user_id IS NOT NULL
            )

            OR status = 'recovery_required'

        )

);

ALTER TABLE private.staff_registration_requests

    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES

ON TABLE private.staff_registration_requests

FROM PUBLIC, anon, authenticated, service_role;

CREATE INDEX staff_registration_actor_idx

ON private.staff_registration_requests(

    actor_user_id,

    created_at DESC

);

-- ============================================
-- 02. SECURE REGISTRATION RESERVATION RPC
-- ============================================

CREATE FUNCTION public.reserve_staff_registration(

    p_request_id uuid,

    p_login_email text,

    p_role_code text,

    p_profile jsonb

)

RETURNS text

LANGUAGE plpgsql

VOLATILE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_actor uuid;

    v_email text;

    v_existing
        private.staff_registration_requests%ROWTYPE;

BEGIN

    -- A. INITIAL AUTHORIZATION

    v_actor := auth.uid();

    IF v_actor IS NULL

        OR public.authorize_account_operation(
            'create'
        ) IS NOT TRUE

    THEN

        RAISE EXCEPTION 'Registration access denied'
            USING ERRCODE = '42501';

    END IF;

    -- B. SHARED ACCOUNT MANAGEMENT LOCK

    PERFORM pg_catalog.pg_advisory_xact_lock(
        15002001::bigint
    );

    IF public.authorize_account_operation(
        'create'
    ) IS NOT TRUE THEN

        RAISE EXCEPTION 'Registration access denied'
            USING ERRCODE = '42501';

    END IF;

    -- C. VALIDATE REQUIRED INPUT

    IF p_request_id IS NULL

        OR p_login_email IS NULL

        OR p_role_code IS NULL

        OR p_profile IS NULL

        OR jsonb_typeof(p_profile) <> 'object'

    THEN

        RAISE EXCEPTION 'Invalid registration request'
            USING ERRCODE = '22023';

    END IF;

    v_email := lower(btrim(p_login_email));

    IF char_length(v_email) > 254

        OR v_email !~
            '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'

    THEN

        RAISE EXCEPTION 'Invalid login email'
            USING ERRCODE = '22023';

    END IF;

    -- D. VALIDATE INITIAL ROLE

    IF p_role_code NOT IN (

        'management',

        'technical_officer',

        'administration',

        'finance',

        'operational_support',

        'viewer'

    ) THEN

        RAISE EXCEPTION 'Registration role not allowed'
            USING ERRCODE = '22023';

    END IF;

    IF NOT EXISTS (

        SELECT 1
        FROM public.access_roles

        WHERE code = p_role_code

    ) THEN

        RAISE EXCEPTION 'Unknown access role'
            USING ERRCODE = '22023';

    END IF;

    -- E. VALIDATE PROFILE PAYLOAD

    IF octet_length(p_profile::text) > 4096 THEN

        RAISE EXCEPTION 'Profile payload too large'
            USING ERRCODE = '22023';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM jsonb_each(p_profile) AS e(key, value)

        WHERE e.key NOT IN (

            'full_name',

            'display_name',

            'position_code',

            'position_grade',

            'official_email',

            'phone_number'

        )

        OR jsonb_typeof(e.value)
            NOT IN ('string', 'null')

    ) THEN

        RAISE EXCEPTION 'Invalid profile fields'
            USING ERRCODE = '22023';

    END IF;

    IF NULLIF(
        btrim(p_profile ->> 'full_name'),
        ''
    ) IS NULL

        OR char_length(
            btrim(p_profile ->> 'full_name')
        ) > 200

    THEN

        RAISE EXCEPTION 'Invalid full name'
            USING ERRCODE = '22023';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM public.organization_positions

        WHERE code = btrim(
            p_profile ->> 'position_code'
        )

        AND is_active IS TRUE

    ) THEN

        RAISE EXCEPTION 'Invalid organization position'
            USING ERRCODE = '22023';

    END IF;

    -- F. IDEMPOTENT REQUEST VERIFICATION

    SELECT *

    INTO v_existing

    FROM private.staff_registration_requests

    WHERE request_id = p_request_id;

    IF FOUND THEN

        IF v_existing.actor_user_id <> v_actor THEN

            RAISE EXCEPTION 'Request access denied'
                USING ERRCODE = '42501';

        END IF;

        IF v_existing.login_email <> v_email

            OR v_existing.role_code <> p_role_code

            OR v_existing.profile_data <> p_profile

        THEN

            RAISE EXCEPTION 'Request payload conflict'
                USING ERRCODE = '22023';

        END IF;

        RETURN v_existing.status;

    END IF;

    -- G. PREVENT DUPLICATE EMAIL RESERVATION

    IF EXISTS (

        SELECT 1

        FROM private.staff_registration_requests

        WHERE login_email = v_email

    ) THEN

        RAISE EXCEPTION
            'Registration request already exists'
            USING ERRCODE = '23505';

    END IF;

    -- H. PROTECT EXISTING AUTHENTICATION ACCOUNTS

    IF EXISTS (

        SELECT 1

        FROM auth.users

        WHERE lower(btrim(email)) = v_email

    ) THEN

        RAISE EXCEPTION
            'Authentication account already exists'
            USING ERRCODE = '23505';

    END IF;

    -- I. CREATE REGISTRATION RESERVATION

    INSERT INTO private.staff_registration_requests (

        request_id,

        actor_user_id,

        login_email,

        role_code,

        profile_data,

        status

    )

    VALUES (

        p_request_id,

        v_actor,

        v_email,

        p_role_code,

        p_profile,

        'reserved'

    );

    RETURN 'reserved';

END;

$function$;

-- ============================================
-- 03. EXPLICIT FUNCTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION public.reserve_staff_registration(
    uuid, text, text, jsonb
)

FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE

ON FUNCTION public.reserve_staff_registration(
    uuid, text, text, jsonb
)

TO authenticated;

-- ============================================
-- 04. FINAL MIGRATION SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_class

        WHERE oid = to_regclass(
            'private.staff_registration_requests'
        )

        AND relrowsecurity IS TRUE

    ) THEN

        RAISE EXCEPTION
            'Registration table RLS is not enabled';

    END IF;

    IF has_table_privilege(

        'authenticated',

        'private.staff_registration_requests',

        'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

    )

    OR has_table_privilege(

        'anon',

        'private.staff_registration_requests',

        'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

    )

    OR has_table_privilege(

        'service_role',

        'private.staff_registration_requests',

        'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

    )

    THEN

        RAISE EXCEPTION
            'Unexpected registration table privileges';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        WHERE p.oid = to_regprocedure(
            'public.reserve_staff_registration(uuid,text,text,jsonb)'
        )

        AND p.prosecdef IS TRUE

        AND p.provolatile = 'v'

        AND p.prorettype = 'text'::regtype

        AND EXISTS (

            SELECT 1

            FROM unnest(p.proconfig) AS c

            WHERE c IN (
                'search_path=',
                'search_path=""'
            )

        )

    ) THEN

        RAISE EXCEPTION
            'Unexpected reservation RPC configuration';

    END IF;

    IF NOT has_function_privilege(

        'authenticated',

        'public.reserve_staff_registration(uuid,text,text,jsonb)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'anon',

        'public.reserve_staff_registration(uuid,text,text,jsonb)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'service_role',

        'public.reserve_staff_registration(uuid,text,text,jsonb)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'authenticated',

        'public.reserve_staff_registration(uuid,text,text,jsonb)',

        'EXECUTE WITH GRANT OPTION'

    )

    THEN

        RAISE EXCEPTION
            'Unexpected reservation RPC privileges';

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

        WHERE p.oid = to_regprocedure(
            'public.reserve_staff_registration(uuid,text,text,jsonb)'
        )

        AND a.grantee = 0

        AND a.privilege_type = 'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Unexpected PUBLIC execution privilege';

    END IF;

    IF (

        SELECT count(*)

        FROM pg_catalog.pg_constraint

        WHERE conrelid = to_regclass(
            'private.staff_registration_requests'
        )

        AND conname IN (

            'registration_email_check',

            'registration_role_check',

            'registration_profile_check',

            'registration_status_check',

            'registration_target_check'

        )

        AND contype = 'c'

        AND convalidated IS TRUE

    ) <> 5 THEN

        RAISE EXCEPTION
            'Registration constraints are incomplete';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM private.staff_registration_requests

    ) THEN

        RAISE EXCEPTION
            'Registration request table must be empty';

    END IF;

    IF (

        SELECT count(*)

        FROM public.access_roles

    ) <> 8

    OR (

        SELECT count(*)

        FROM public.access_permissions

    ) <> 56

    OR (

        SELECT count(*)

        FROM public.role_permission_assignments

    ) <> 154

    OR (

        SELECT count(*)

        FROM pg_policies

        WHERE schemaname = 'public'

    ) <> 16

    THEN

        RAISE EXCEPTION
            'Unexpected authorization baseline';

    END IF;

END;
$check$;

-- ============================================
-- 05. DATABASE DOCUMENTATION
-- ============================================

COMMENT ON TABLE
private.staff_registration_requests

IS 'UPP ONE private registration request ledger for duplicate prevention, idempotency and future partial failure recovery. Direct client access is prohibited.';

COMMENT ON FUNCTION
public.reserve_staff_registration(
    uuid, text, text, jsonb
)

IS 'UPP ONE authorized registration reservation RPC. Validates the caller and registration request, reserves a unique email and supports identical request retries. Does not create authentication users or activate accounts.';

-- ============================================
-- 06. PERMANENT MIGRATION COMMIT
-- ============================================

COMMIT;
