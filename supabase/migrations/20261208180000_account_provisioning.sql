
-- ============================================
-- UPP ONE
-- MODULE 1.5B-2B-8B-1
-- TRANSACTIONAL ACCOUNT PROVISIONING
-- PERMANENT DATABASE MIGRATION
-- ============================================

BEGIN;

-- ============================================
-- 00. PRE-DEPLOYMENT SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF to_regprocedure(
        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Account provisioning RPC already exists';

    END IF;

    IF to_regprocedure(
        'public.authorize_account_operation(text)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Authorization gateway is missing';

    END IF;

    IF to_regprocedure(
        'public.manage_staff_profile(uuid,text,jsonb)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Staff management RPC is missing';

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
            '15400000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM auth.sessions
        WHERE id::text LIKE
            '15400000-0000-4000-9000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_access_profiles
        WHERE user_id::text LIKE
            '15400000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_role_assignments
        WHERE user_id::text LIKE
            '15400000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.staff_profiles
        WHERE user_id::text LIKE
            '15400000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.staff_supervision_areas
        WHERE user_id::text LIKE
            '15400000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM private.account_activity_log
        WHERE actor_user_id::text LIKE
            '15400000-0000-4000-8000-%'
        OR target_user_id::text LIKE
            '15400000-0000-4000-8000-%'

    ) THEN

        RAISE EXCEPTION
            'Temporary test data still exists';

    END IF;

END;
$check$;

-- ============================================
-- 01. SECURE ACCOUNT PROVISIONING RPC
-- ============================================

CREATE FUNCTION public.provision_staff_account(

    p_actor_user_id uuid,
    p_actor_session_id uuid,
    p_target_user_id uuid,
    p_login_email text,
    p_role_code text,
    p_profile jsonb

)

RETURNS boolean

LANGUAGE plpgsql

VOLATILE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_position text;

    v_email text;

BEGIN

    -- A. VALIDATE REQUIRED INPUT

    IF p_actor_user_id IS NULL

        OR p_actor_session_id IS NULL

        OR p_target_user_id IS NULL

        OR p_login_email IS NULL

        OR p_role_code IS NULL

        OR p_profile IS NULL

        OR jsonb_typeof(p_profile) <> 'object'

    THEN

        RAISE EXCEPTION 'Invalid registration request'
            USING ERRCODE = '22023';

    END IF;

    -- B. SHARED ACCOUNT MANAGEMENT LOCK

    PERFORM pg_catalog.pg_advisory_xact_lock(
        15002001::bigint
    );

    -- C. REVALIDATE ADMINISTRATOR SESSION
    -- Edge Function must independently verify
    -- caller JWT and password authorization.

    IF NOT EXISTS (

        SELECT 1

        FROM auth.sessions AS s

        WHERE s.id = p_actor_session_id

        AND s.user_id = p_actor_user_id

        AND (

            s.not_after IS NULL

            OR s.not_after > now()

        )

    ) THEN

        RAISE EXCEPTION 'Invalid administrator session'
            USING ERRCODE = '42501';

    END IF;

    -- D. REVALIDATE ADMINISTRATOR PERMISSION

    IF NOT EXISTS (

        SELECT 1

        FROM public.user_access_profiles AS ap

        JOIN public.user_role_assignments AS ra

            ON ra.user_id = ap.user_id

        JOIN public.role_permission_assignments AS rp

            ON rp.role_code = ra.role_code

        WHERE ap.user_id = p_actor_user_id

        AND ap.status = 'active'

        AND rp.permission_code = 'accounts.create'

    ) THEN

        RAISE EXCEPTION 'Registration access denied'
            USING ERRCODE = '42501';

    END IF;

    -- E. PROTECT EXISTING ADMINISTRATOR

    IF p_actor_user_id = p_target_user_id THEN

        RAISE EXCEPTION 'Self provisioning denied'
            USING ERRCODE = '42501';

    END IF;

    -- F. VALIDATE ALLOWED REGISTRATION ROLES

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

    -- G. VALIDATE PROFILE FIELDS

    IF EXISTS (

        SELECT 1

        FROM jsonb_object_keys(p_profile) AS k(key)

        WHERE k.key NOT IN (

            'full_name',

            'display_name',

            'position_code',

            'position_grade',

            'official_email',

            'phone_number'

        )

    ) THEN

        RAISE EXCEPTION 'Unsupported registration field'
            USING ERRCODE = '22023';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM jsonb_each(p_profile) AS e(key, value)

        WHERE jsonb_typeof(e.value)
            NOT IN ('string', 'null')

    ) THEN

        RAISE EXCEPTION 'Invalid registration field type'
            USING ERRCODE = '22023';

    END IF;

    IF NULLIF(

        btrim(p_profile ->> 'full_name'),

        ''

    ) IS NULL THEN

        RAISE EXCEPTION 'Full name required'
            USING ERRCODE = '22023';

    END IF;

    v_position := btrim(
        p_profile ->> 'position_code'
    );

    IF NOT EXISTS (

        SELECT 1

        FROM public.organization_positions

        WHERE code = v_position

        AND is_active IS TRUE

    ) THEN

        RAISE EXCEPTION 'Invalid organization position'
            USING ERRCODE = '22023';

    END IF;

    -- H. VALIDATE AUTHENTICATION ACCOUNT

    v_email := lower(btrim(p_login_email));

    IF char_length(v_email) > 254

        OR v_email !~
            '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'

    THEN

        RAISE EXCEPTION 'Invalid login email'
            USING ERRCODE = '22023';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM auth.users AS u

        WHERE u.id = p_target_user_id

        AND lower(btrim(u.email)) = v_email

        AND u.invited_at IS NOT NULL

    ) THEN

        RAISE EXCEPTION 'Invited authentication account not found'
            USING ERRCODE = '22023';

    END IF;

    -- I. PREVENT DUPLICATE PROVISIONING

    IF EXISTS (

        SELECT 1

        FROM public.user_access_profiles

        WHERE user_id = p_target_user_id

    ) THEN

        RAISE EXCEPTION 'Account already provisioned'
            USING ERRCODE = '23505';

    END IF;

    -- J. CREATE PENDING ACCESS PROFILE

    INSERT INTO public.user_access_profiles (

        user_id,

        status

    )

    VALUES (

        p_target_user_id,

        'pending'

    );

    -- K. CREATE STAFF PROFILE

    INSERT INTO public.staff_profiles (

        user_id,

        full_name,

        display_name,

        position_code,

        position_grade,

        official_email,

        phone_number

    )

    VALUES (

        p_target_user_id,

        btrim(p_profile ->> 'full_name'),

        NULLIF(
            btrim(p_profile ->> 'display_name'),
            ''
        ),

        v_position,

        NULLIF(
            btrim(p_profile ->> 'position_grade'),
            ''
        ),

        NULLIF(
            btrim(p_profile ->> 'official_email'),
            ''
        ),

        NULLIF(
            btrim(p_profile ->> 'phone_number'),
            ''
        )

    );

    -- L. ASSIGN INITIAL ACCESS ROLE

    INSERT INTO public.user_role_assignments (

        user_id,

        role_code

    )

    VALUES (

        p_target_user_id,

        p_role_code

    );

    -- M. TRANSACTIONAL AUDIT

    INSERT INTO private.account_activity_log (

        actor_user_id,

        target_user_id,

        operation

    )

    VALUES (

        p_actor_user_id,

        p_target_user_id,

        'create'

    );

    RETURN true;

END;

$function$;

-- ============================================
-- 02. BACKEND-ONLY EXECUTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION public.provision_staff_account(
    uuid, uuid, uuid, text, text, jsonb
)

FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE

ON FUNCTION public.provision_staff_account(
    uuid, uuid, uuid, text, text, jsonb
)

TO service_role;

-- ============================================
-- 03. FINAL MIGRATION SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        WHERE p.oid = to_regprocedure(
            'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)'
        )

        AND p.prosecdef IS TRUE

        AND p.provolatile = 'v'

        AND p.prorettype = 'boolean'::regtype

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
            'Unexpected provisioning RPC configuration';

    END IF;

    IF NOT has_function_privilege(

        'service_role',

        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'authenticated',

        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'anon',

        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'service_role',

        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)',

        'EXECUTE WITH GRANT OPTION'

    )

    THEN

        RAISE EXCEPTION
            'Unexpected provisioning RPC privileges';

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
            'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)'
        )

        AND a.grantee = 0

        AND a.privilege_type = 'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Unexpected PUBLIC execution privilege';

    END IF;

    IF has_table_privilege(

        'service_role',

        'public.user_access_profiles',

        'INSERT'

    )

    OR has_table_privilege(

        'service_role',

        'public.staff_profiles',

        'INSERT'

    )

    OR has_table_privilege(

        'service_role',

        'public.user_role_assignments',

        'INSERT'

    )

    OR has_table_privilege(

        'authenticated',

        'public.user_access_profiles',

        'INSERT'

    )

    OR has_table_privilege(

        'authenticated',

        'public.staff_profiles',

        'INSERT'

    )

    OR has_table_privilege(

        'authenticated',

        'public.user_role_assignments',

        'INSERT'

    )

    THEN

        RAISE EXCEPTION
            'Unexpected direct account insertion privilege';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_class

        WHERE oid = to_regclass(
            'private.account_activity_log'
        )

        AND relrowsecurity IS TRUE

    ) THEN

        RAISE EXCEPTION
            'Activity log RLS is not enabled';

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
-- 04. FUNCTION DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION
public.provision_staff_account(
    uuid, uuid, uuid, text, text, jsonb
)

IS 'UPP ONE backend-only transactional account provisioning. Requires a trusted Edge Function to verify the caller JWT and password authorization before execution. Creates pending access profile, staff profile, permitted initial role and audit record atomically.';

-- ============================================
-- 05. PERMANENT MIGRATION COMMIT
-- ============================================

COMMIT;
