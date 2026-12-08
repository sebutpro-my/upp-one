
-- ============================================
-- UPP ONE
-- MODULE 1.5B-2B-6
-- ACCOUNT STATUS MANAGEMENT
-- PERMANENT DATABASE MIGRATION
-- ============================================

BEGIN;

-- ============================================
-- 00. PRE-DEPLOYMENT SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF to_regclass(
        'private.account_activity_log'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Account activity log is missing';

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
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Account status RPC already exists';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM information_schema.columns

        WHERE table_schema = 'private'

        AND table_name = 'account_activity_log'

        AND column_name IN (
            'old_status',
            'new_status'
        )

    ) THEN

        RAISE EXCEPTION
            'Audit status columns already exist';

    END IF;

    IF EXISTS (

        SELECT 1
        FROM auth.users
        WHERE id::text LIKE
            '15300000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM auth.sessions
        WHERE id::text LIKE
            '15300000-0000-4000-9000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_access_profiles
        WHERE user_id::text LIKE
            '15300000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_role_assignments
        WHERE user_id::text LIKE
            '15300000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.staff_profiles
        WHERE user_id::text LIKE
            '15300000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.staff_supervision_areas
        WHERE user_id::text LIKE
            '15300000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM private.account_activity_log
        WHERE actor_user_id::text LIKE
            '15300000-0000-4000-8000-%'
        OR target_user_id::text LIKE
            '15300000-0000-4000-8000-%'

    ) THEN

        RAISE EXCEPTION
            'Temporary test data still exists';

    END IF;

END;
$check$;

-- ============================================
-- 01. EXTEND PRIVATE AUDIT LOG
-- ============================================

ALTER TABLE private.account_activity_log

    ADD COLUMN old_status text,

    ADD COLUMN new_status text;

ALTER TABLE private.account_activity_log

    ADD CONSTRAINT account_activity_status_check

    CHECK (

        (
            old_status IS NULL
            AND new_status IS NULL
        )

        OR

        (
            old_status IS NOT NULL
            AND new_status IS NOT NULL

            AND old_status IN (
                'pending',
                'active',
                'suspended',
                'inactive'
            )

            AND new_status IN (
                'pending',
                'active',
                'suspended',
                'inactive'
            )

            AND old_status <> new_status
        )

    );

-- ============================================
-- 02. SECURE ACCOUNT STATUS RPC
-- ============================================

CREATE FUNCTION public.manage_account_status(

    p_user_id uuid,

    p_operation text

)

RETURNS boolean

LANGUAGE plpgsql

VOLATILE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_actor uuid;

    v_old_status text;

    v_new_status text;

BEGIN

    -- ----------------------------------------
    -- A. VALIDATE OPERATION
    -- ----------------------------------------

    IF p_operation IS NULL

        OR p_operation NOT IN (
            'activate',
            'suspend',
            'deactivate'
        )

    THEN

        RAISE EXCEPTION 'Unsupported operation'
            USING ERRCODE = '22023';

    END IF;

    IF p_user_id IS NULL THEN

        RAISE EXCEPTION 'Target account required'
            USING ERRCODE = '22023';

    END IF;

    -- ----------------------------------------
    -- B. SHARED ACCOUNT MANAGEMENT LOCK
    -- ----------------------------------------

    PERFORM pg_catalog.pg_advisory_xact_lock(
        15002001::bigint
    );

    -- ----------------------------------------
    -- C. SERVER-SIDE AUTHORIZATION
    -- ----------------------------------------

    v_actor := auth.uid();

    IF v_actor IS NULL

        OR public.authorize_account_operation(
            p_operation
        ) IS NOT TRUE

    THEN

        RAISE EXCEPTION 'Access denied'
            USING ERRCODE = '42501';

    END IF;

    -- ----------------------------------------
    -- D. READ AND LOCK TARGET ACCOUNT
    -- ----------------------------------------

    SELECT status

    INTO v_old_status

    FROM public.user_access_profiles

    WHERE user_id = p_user_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION 'Account not found'
            USING ERRCODE = 'P0002';

    END IF;

    -- ----------------------------------------
    -- E. DETERMINE REQUESTED STATUS
    -- ----------------------------------------

    v_new_status := CASE p_operation

        WHEN 'activate' THEN 'active'

        WHEN 'suspend' THEN 'suspended'

        WHEN 'deactivate' THEN 'inactive'

    END;

    -- Reject redundant status changes.

    IF v_old_status = v_new_status THEN

        RAISE EXCEPTION 'Account status unchanged'
            USING ERRCODE = '22023';

    END IF;

    -- Only active accounts may be suspended.

    IF p_operation = 'suspend'

        AND v_old_status <> 'active'

    THEN

        RAISE EXCEPTION
            'Only active accounts may be suspended'
            USING ERRCODE = '22023';

    END IF;

    -- ----------------------------------------
    -- F. SELF-LOCKOUT PROTECTION
    -- ----------------------------------------

    IF p_user_id = v_actor

        AND v_new_status IN (
            'inactive',
            'suspended'
        )

    THEN

        RAISE EXCEPTION
            'Self suspension or deactivation denied'
            USING ERRCODE = '42501';

    END IF;

    -- ----------------------------------------
    -- G. LAST ACTIVE ADMIN PROTECTION
    -- ----------------------------------------

    IF v_old_status = 'active'

        AND v_new_status IN (
            'inactive',
            'suspended'
        )

        AND EXISTS (

            SELECT 1

            FROM public.user_role_assignments

            WHERE user_id = p_user_id

            AND role_code = 'system_admin'

        )

    THEN

        IF NOT EXISTS (

            SELECT 1

            FROM public.user_access_profiles AS ap

            JOIN public.user_role_assignments AS ra

                ON ra.user_id = ap.user_id

            WHERE ap.status = 'active'

            AND ra.role_code = 'system_admin'

            AND ap.user_id <> p_user_id

        ) THEN

            RAISE EXCEPTION
                'Last active administrator protected'
                USING ERRCODE = '42501';

        END IF;

    END IF;

    -- ----------------------------------------
    -- H. ACCOUNT ACTIVATION REQUIREMENTS
    -- ----------------------------------------

    IF p_operation = 'activate' THEN

        IF NOT EXISTS (

            SELECT 1

            FROM auth.users

            WHERE id = p_user_id

            AND email_confirmed_at IS NOT NULL

            AND email IS NOT NULL

            AND email ~ '[^[:space:]]'

        ) THEN

            RAISE EXCEPTION
                'Authentication email not confirmed'
                USING ERRCODE = '22023';

        END IF;

        IF NOT EXISTS (

            SELECT 1

            FROM public.staff_profiles AS sp

            JOIN public.organization_positions AS op

                ON op.code = sp.position_code

            WHERE sp.user_id = p_user_id

            AND op.is_active IS TRUE

        ) THEN

            RAISE EXCEPTION
                'Complete staff profile required'
                USING ERRCODE = '22023';

        END IF;

        IF NOT EXISTS (

            SELECT 1

            FROM public.user_role_assignments AS ra

            JOIN public.access_roles AS ar

                ON ar.code = ra.role_code

            WHERE ra.user_id = p_user_id

        ) THEN

            RAISE EXCEPTION
                'Registered access role required'
                USING ERRCODE = '22023';

        END IF;

    END IF;

    -- ----------------------------------------
    -- I. UPDATE ACCOUNT STATUS
    -- ----------------------------------------

    UPDATE public.user_access_profiles

    SET

        status = v_new_status,

        updated_at = now()

    WHERE user_id = p_user_id;

    -- ----------------------------------------
    -- J. SERVER-SIDE SESSION REVOCATION
    -- ----------------------------------------

    IF v_new_status IN (
        'inactive',
        'suspended'
    ) THEN

        DELETE FROM auth.sessions

        WHERE user_id = p_user_id;

    END IF;

    -- ----------------------------------------
    -- K. TRANSACTIONAL ACTIVITY AUDIT
    -- ----------------------------------------

    INSERT INTO private.account_activity_log (

        actor_user_id,

        target_user_id,

        operation,

        old_status,

        new_status

    )

    VALUES (

        v_actor,

        p_user_id,

        p_operation,

        v_old_status,

        v_new_status

    );

    RETURN true;

END;

$function$;

-- ============================================
-- 03. EXPLICIT FUNCTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION public.manage_account_status(
    uuid,
    text
)

FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE

ON FUNCTION public.manage_account_status(
    uuid,
    text
)

TO authenticated;

-- ============================================
-- 04. FINAL MIGRATION SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_proc AS p

        WHERE p.oid = to_regprocedure(
            'public.manage_account_status(uuid,text)'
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
            'Unexpected RPC security configuration';

    END IF;

    IF NOT has_function_privilege(

        'authenticated',

        'public.manage_account_status(uuid,text)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'anon',

        'public.manage_account_status(uuid,text)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'service_role',

        'public.manage_account_status(uuid,text)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'authenticated',

        'public.manage_account_status(uuid,text)',

        'EXECUTE WITH GRANT OPTION'

    )

    THEN

        RAISE EXCEPTION
            'Unexpected account status RPC privileges';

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
            'public.manage_account_status(uuid,text)'
        )

        AND a.grantee = 0

        AND a.privilege_type = 'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            'Unexpected PUBLIC execution privilege';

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

    IF has_table_privilege(

        'authenticated',

        'private.account_activity_log',

        'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

    )

    OR has_table_privilege(

        'anon',

        'private.account_activity_log',

        'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

    )

    OR has_table_privilege(

        'service_role',

        'private.account_activity_log',

        'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'

    )

    THEN

        RAISE EXCEPTION
            'Unexpected activity log privileges';

    END IF;

    IF has_table_privilege(

        'authenticated',

        'public.user_access_profiles',

        'INSERT,UPDATE,DELETE,TRUNCATE'

    ) THEN

        RAISE EXCEPTION
            'Unexpected direct account write privileges';

    END IF;

    IF (

        SELECT count(*)

        FROM information_schema.columns

        WHERE table_schema = 'private'

        AND table_name = 'account_activity_log'

        AND column_name IN (
            'old_status',
            'new_status'
        )

    ) <> 2 THEN

        RAISE EXCEPTION
            'Audit status columns are missing';

    END IF;

    IF NOT EXISTS (

        SELECT 1

        FROM pg_catalog.pg_constraint

        WHERE conrelid = to_regclass(
            'private.account_activity_log'
        )

        AND conname =
            'account_activity_status_check'

        AND convalidated IS TRUE

    ) THEN

        RAISE EXCEPTION
            'Audit status constraint is missing';

    END IF;

END;
$check$;

-- ============================================
-- 05. FUNCTION DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION
public.manage_account_status(uuid,text)

IS 'UPP ONE authorized account status management RPC with activation validation, self-lockout protection, last active administrator protection, session revocation and transactional audit logging.';

COMMENT ON COLUMN
private.account_activity_log.old_status

IS 'Account status before a successful status change.';

COMMENT ON COLUMN
private.account_activity_log.new_status

IS 'Account status after a successful status change.';

-- ============================================
-- 06. PERMANENT MIGRATION COMMIT
-- ============================================

COMMIT;
