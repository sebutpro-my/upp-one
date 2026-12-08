
-- ============================================
-- UPP ONE
-- MODULE 1.5B-2B-8C-6E
-- REGISTRATION STATE & RECOVERY MANAGEMENT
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
    ) IS NULL THEN
        RAISE EXCEPTION
            'Registration request table is missing';
    END IF;

    IF to_regprocedure(
        'public.reserve_staff_registration(uuid,text,text,jsonb)'
    ) IS NULL THEN
        RAISE EXCEPTION
            'Registration reservation RPC is missing';
    END IF;

    IF to_regprocedure(
        'public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)'
    ) IS NULL THEN
        RAISE EXCEPTION
            'Account provisioning RPC is missing';
    END IF;

    IF to_regprocedure(
        'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)'
    ) IS NOT NULL THEN
        RAISE EXCEPTION
            'Registration state RPC already exists';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.staff_registration_requests
    ) THEN
        RAISE EXCEPTION
            'Registration table must be empty';
    END IF;

    IF EXISTS (
        SELECT 1 FROM auth.users
        WHERE id::text LIKE
            '15600000-0000-4000-8000-%'
    ) OR EXISTS (
        SELECT 1 FROM auth.sessions
        WHERE id::text LIKE
            '15600000-0000-4000-9000-%'
    ) OR EXISTS (
        SELECT 1 FROM public.user_access_profiles
        WHERE user_id::text LIKE
            '15600000-0000-4000-8000-%'
    ) OR EXISTS (
        SELECT 1 FROM public.user_role_assignments
        WHERE user_id::text LIKE
            '15600000-0000-4000-8000-%'
    ) OR EXISTS (
        SELECT 1 FROM public.staff_profiles
        WHERE user_id::text LIKE
            '15600000-0000-4000-8000-%'
    ) OR EXISTS (
        SELECT 1 FROM public.staff_supervision_areas
        WHERE user_id::text LIKE
            '15600000-0000-4000-8000-%'
    ) OR EXISTS (
        SELECT 1 FROM private.account_activity_log
        WHERE actor_user_id::text LIKE
            '15600000-0000-4000-8000-%'
        OR target_user_id::text LIKE
            '15600000-0000-4000-8000-%'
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
-- 01. EXTEND REGISTRATION REQUEST TABLE
-- ============================================

ALTER TABLE private.staff_registration_requests
    ADD COLUMN claim_id uuid,
    ADD COLUMN claimed_at timestamptz,
    ADD COLUMN completed_at timestamptz;

ALTER TABLE private.staff_registration_requests
    DROP CONSTRAINT registration_status_check,
    DROP CONSTRAINT registration_target_check;

ALTER TABLE private.staff_registration_requests

    ADD CONSTRAINT registration_status_check

    CHECK (
        status IN (
            'reserved',
            'processing',
            'auth_created',
            'completed',
            'recovery_required'
        )
    ),

    ADD CONSTRAINT registration_target_check

    CHECK (
        (
            status IN ('reserved', 'processing')
            AND target_user_id IS NULL
        )
        OR
        (
            status IN ('auth_created', 'completed')
            AND target_user_id IS NOT NULL
        )
        OR status = 'recovery_required'
    ),

    ADD CONSTRAINT registration_claim_check

    CHECK (
        (
            status = 'reserved'
            AND claim_id IS NULL
            AND claimed_at IS NULL
        )
        OR
        (
            status <> 'reserved'
            AND claim_id IS NOT NULL
            AND claimed_at IS NOT NULL
        )
    ),

    ADD CONSTRAINT registration_completion_check

    CHECK (
        (
            status = 'completed'
            AND completed_at IS NOT NULL
        )
        OR
        (
            status <> 'completed'
            AND completed_at IS NULL
        )
    );

CREATE UNIQUE INDEX staff_registration_claim_idx
ON private.staff_registration_requests(claim_id)
WHERE claim_id IS NOT NULL;

-- ============================================
-- 02. OPTIONAL PROFILE VALIDATION
-- ============================================

ALTER TABLE private.staff_registration_requests

ADD CONSTRAINT registration_optional_fields_check

CHECK (

    (
        NULLIF(
            btrim(profile_data ->> 'display_name'),
            ''
        ) IS NULL

        OR char_length(
            btrim(profile_data ->> 'display_name')
        ) <= 100
    )

    AND

    (
        NULLIF(
            btrim(profile_data ->> 'position_grade'),
            ''
        ) IS NULL

        OR char_length(
            btrim(profile_data ->> 'position_grade')
        ) <= 30
    )

    AND

    (
        NULLIF(
            btrim(profile_data ->> 'official_email'),
            ''
        ) IS NULL

        OR
        (
            char_length(
                btrim(profile_data ->> 'official_email')
            ) <= 254

            AND btrim(
                profile_data ->> 'official_email'
            ) ~
            '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
        )
    )

    AND

    (
        NULLIF(
            btrim(profile_data ->> 'phone_number'),
            ''
        ) IS NULL

        OR
        (
            char_length(
                btrim(profile_data ->> 'phone_number')
            ) <= 30

            AND btrim(
                profile_data ->> 'phone_number'
            ) ~ '^[+]?[0-9][0-9 ()-]*$'
        )
    )

);

-- ============================================
-- 03. SECURE REGISTRATION STATE RPC
-- ============================================

CREATE FUNCTION public.advance_staff_registration(

    p_actor_user_id uuid,
    p_actor_session_id uuid,
    p_request_id uuid,
    p_claim_id uuid,
    p_operation text,
    p_target_user_id uuid

)

RETURNS text

LANGUAGE plpgsql

VOLATILE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_request
        private.staff_registration_requests%ROWTYPE;

    v_provisioned boolean;

BEGIN

    -- A. VALIDATE REQUIRED INPUT

    IF p_actor_user_id IS NULL
        OR p_actor_session_id IS NULL
        OR p_request_id IS NULL
        OR p_claim_id IS NULL
        OR p_operation IS NULL
        OR p_operation NOT IN (
            'claim',
            'bind_auth',
            'complete',
            'mark_recovery'
        )
    THEN
        RAISE EXCEPTION 'Invalid registration operation'
            USING ERRCODE = '22023';
    END IF;

    IF (
        p_operation = 'bind_auth'
        AND p_target_user_id IS NULL
    ) OR (
        p_operation <> 'bind_auth'
        AND p_target_user_id IS NOT NULL
    ) THEN
        RAISE EXCEPTION 'Invalid target input'
            USING ERRCODE = '22023';
    END IF;

    -- B. SERIALIZE ACCOUNT MANAGEMENT

    PERFORM pg_catalog.pg_advisory_xact_lock(
        15002001::bigint
    );

    -- C. REVALIDATE ADMINISTRATOR SESSION
    -- Trusted Edge Function must first verify
    -- caller JWT and password AMR.

    IF NOT EXISTS (
        SELECT 1
        FROM auth.sessions AS s
        WHERE s.id = p_actor_session_id
        AND s.user_id = p_actor_user_id
        AND (
            s.not_after IS NULL
            OR s.not_after > clock_timestamp()
        )
    ) THEN
        RAISE EXCEPTION 'Invalid administrator session'
            USING ERRCODE = '42501';
    END IF;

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

    -- D. READ AND LOCK ORIGINAL REQUEST

    SELECT *
    INTO v_request
    FROM private.staff_registration_requests
    WHERE request_id = p_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Registration request not found'
            USING ERRCODE = 'P0002';
    END IF;

    IF v_request.actor_user_id <> p_actor_user_id THEN
        RAISE EXCEPTION 'Request ownership denied'
            USING ERRCODE = '42501';
    END IF;

    -- E. CLAIM EXTERNAL AUTHENTICATION OPERATION

    IF p_operation = 'claim' THEN

        IF v_request.status = 'completed' THEN
            RETURN 'completed';
        END IF;

        IF v_request.status <> 'reserved' THEN
            RETURN 'already_claimed';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM auth.users AS u
            WHERE lower(btrim(u.email)) =
                v_request.login_email
        ) THEN
            RAISE EXCEPTION
                'Authentication account already exists'
                USING ERRCODE = '23505';
        END IF;

        UPDATE private.staff_registration_requests
        SET
            status = 'processing',
            claim_id = p_claim_id,
            claimed_at = clock_timestamp(),
            updated_at = clock_timestamp()
        WHERE request_id = p_request_id;

        RETURN 'claimed';

    END IF;

    -- F. REQUIRE ORIGINAL CLAIM

    IF v_request.claim_id IS DISTINCT FROM
        p_claim_id
    THEN
        RAISE EXCEPTION 'Registration claim denied'
            USING ERRCODE = '42501';
    END IF;

    -- G. COMPLETED REQUEST IS IMMUTABLE

    IF v_request.status = 'completed' THEN

        IF p_operation = 'complete' THEN
            RETURN 'completed';
        END IF;

        RAISE EXCEPTION
            'Completed request cannot be modified'
            USING ERRCODE = '22023';

    END IF;

    -- H. BIND AUTHENTICATION RESULT
    -- Target ID must come from a successful
    -- Auth Admin API response, not client input.

    IF p_operation = 'bind_auth' THEN

        IF v_request.status = 'auth_created'
            AND v_request.target_user_id =
                p_target_user_id
        THEN
            RETURN 'auth_created';
        END IF;

        IF v_request.status <> 'processing' THEN
            RAISE EXCEPTION
                'Invalid authentication binding state'
                USING ERRCODE = '22023';
        END IF;

        IF p_target_user_id = p_actor_user_id THEN
            RAISE EXCEPTION 'Self binding denied'
                USING ERRCODE = '42501';
        END IF;

        IF NOT EXISTS (
            SELECT 1
            FROM auth.users AS u
            WHERE u.id = p_target_user_id
            AND lower(btrim(u.email)) =
                v_request.login_email
            AND u.invited_at IS NOT NULL
            AND u.created_at >= v_request.claimed_at
        ) THEN
            RAISE EXCEPTION
                'Authentication target mismatch'
                USING ERRCODE = '22023';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.user_access_profiles
            WHERE user_id = p_target_user_id
        ) THEN
            RAISE EXCEPTION
                'Account already provisioned'
                USING ERRCODE = '23505';
        END IF;

        UPDATE private.staff_registration_requests
        SET
            target_user_id = p_target_user_id,
            status = 'auth_created',
            updated_at = clock_timestamp()
        WHERE request_id = p_request_id;

        RETURN 'auth_created';

    END IF;

    -- I. ATOMIC PROFILE PROVISIONING

    IF p_operation = 'complete' THEN

        IF v_request.status NOT IN (
            'auth_created',
            'recovery_required'
        )
        OR v_request.target_user_id IS NULL
        THEN
            RAISE EXCEPTION
                'Authentication binding required'
                USING ERRCODE = '22023';
        END IF;

        SELECT public.provision_staff_account(
            p_actor_user_id,
            p_actor_session_id,
            v_request.target_user_id,
            v_request.login_email,
            v_request.role_code,
            v_request.profile_data
        )
        INTO v_provisioned;

        IF v_provisioned IS NOT TRUE THEN
            RAISE EXCEPTION
                'Account provisioning failed';
        END IF;

        UPDATE private.staff_registration_requests
        SET
            status = 'completed',
            completed_at = clock_timestamp(),
            updated_at = clock_timestamp()
        WHERE request_id = p_request_id;

        RETURN 'completed';

    END IF;

    -- J. PARTIAL FAILURE PROTECTION

    IF p_operation = 'mark_recovery' THEN

        IF v_request.status =
            'recovery_required'
        THEN
            RETURN 'recovery_required';
        END IF;

        IF v_request.status NOT IN (
            'processing',
            'auth_created'
        ) THEN
            RAISE EXCEPTION
                'Invalid recovery state'
                USING ERRCODE = '22023';
        END IF;

        UPDATE private.staff_registration_requests
        SET
            status = 'recovery_required',
            updated_at = clock_timestamp()
        WHERE request_id = p_request_id;

        RETURN 'recovery_required';

    END IF;

    RAISE EXCEPTION 'Unsupported operation'
        USING ERRCODE = '22023';

END;

$function$;

-- ============================================
-- 04. BACKEND-ONLY EXECUTION
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION public.advance_staff_registration(
    uuid, uuid, uuid, uuid, text, uuid
)

FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE

ON FUNCTION public.advance_staff_registration(
    uuid, uuid, uuid, uuid, text, uuid
)

TO service_role;

-- ============================================
-- 05. FINAL MIGRATION SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    -- Verify RPC security configuration.

    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_proc AS p
        WHERE p.oid = to_regprocedure(
            'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)'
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
            'Unexpected registration state RPC configuration';
    END IF;

    -- Verify backend-only execution.

    IF NOT has_function_privilege(
        'service_role',
        'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)',
        'EXECUTE'
    )
    OR has_function_privilege(
        'authenticated',
        'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)',
        'EXECUTE'
    )
    OR has_function_privilege(
        'anon',
        'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)',
        'EXECUTE'
    )
    OR has_function_privilege(
        'service_role',
        'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)',
        'EXECUTE WITH GRANT OPTION'
    ) THEN
        RAISE EXCEPTION
            'Unexpected registration state RPC privileges';
    END IF;

    -- Verify PUBLIC execution is denied.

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
            'public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)'
        )
        AND a.grantee = 0
        AND a.privilege_type = 'EXECUTE'
    ) THEN
        RAISE EXCEPTION
            'Unexpected PUBLIC execution privilege';
    END IF;

    -- Verify registration table RLS.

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

    -- Verify direct table privileges remain denied.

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
    ) THEN
        RAISE EXCEPTION
            'Unexpected registration table privileges';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class AS c
        CROSS JOIN LATERAL aclexplode(
            COALESCE(
                c.relacl,
                acldefault('r', c.relowner)
            )
        ) AS a
        WHERE c.oid = to_regclass(
            'private.staff_registration_requests'
        )
        AND a.grantee = 0
    ) THEN
        RAISE EXCEPTION
            'Unexpected PUBLIC registration table privileges';
    END IF;

    -- Verify new registration columns.

    IF (
        SELECT count(*)
        FROM information_schema.columns
        WHERE table_schema = 'private'
        AND table_name = 'staff_registration_requests'
        AND column_name IN (
            'claim_id',
            'claimed_at',
            'completed_at'
        )
    ) <> 3 THEN
        RAISE EXCEPTION
            'Registration state columns are incomplete';
    END IF;

    -- Verify all eight validation constraints.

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
            'registration_target_check',
            'registration_claim_check',
            'registration_completion_check',
            'registration_optional_fields_check'
        )
        AND contype = 'c'
        AND convalidated IS TRUE
    ) <> 8 THEN
        RAISE EXCEPTION
            'Registration constraints are incomplete';
    END IF;

    -- Verify unique claim index.

    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_index
        WHERE indexrelid = to_regclass(
            'private.staff_registration_claim_idx'
        )
        AND indisunique IS TRUE
        AND indisvalid IS TRUE
        AND indpred IS NOT NULL
    ) THEN
        RAISE EXCEPTION
            'Registration claim index is missing or invalid';
    END IF;

    -- Verify original authorization baseline.

    IF (
        SELECT count(*) FROM public.access_roles
    ) <> 8

    OR (
        SELECT count(*) FROM public.access_permissions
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

    -- Verify registration baseline.

    IF EXISTS (
        SELECT 1
        FROM private.staff_registration_requests
    ) THEN
        RAISE EXCEPTION
            'Registration request table must remain empty';
    END IF;

    IF (
        SELECT count(*)
        FROM public.user_access_profiles
    ) <> 1

    OR (
        SELECT count(*)
        FROM public.user_access_profiles
        WHERE status = 'active'
    ) <> 1

    OR (
        SELECT count(*)
        FROM public.user_role_assignments
    ) <> 2

    OR EXISTS (
        SELECT 1 FROM public.staff_profiles
    )

    OR EXISTS (
        SELECT 1 FROM public.staff_supervision_areas
    )

    OR EXISTS (
        SELECT 1 FROM private.account_activity_log
    )

    THEN
        RAISE EXCEPTION
            'Original account baseline changed';
    END IF;

END;
$check$;

-- ============================================
-- 06. DATABASE DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION
public.advance_staff_registration(
    uuid, uuid, uuid, uuid, text, uuid
)

IS 'UPP ONE backend-only registration state management RPC. Supports exclusive operation claims, authentication binding, transactional provisioning and controlled recovery. Requires verified administrator JWT and password authorization at the trusted Edge Function.';

COMMENT ON COLUMN
private.staff_registration_requests.claim_id

IS 'Unique backend operation claim identifier.';

COMMENT ON COLUMN
private.staff_registration_requests.claimed_at

IS 'Timestamp when external authentication processing was claimed.';

COMMENT ON COLUMN
private.staff_registration_requests.completed_at

IS 'Timestamp when transactional account provisioning completed. Does not indicate account activation.';

-- ============================================
-- 07. PERMANENT MIGRATION COMMIT
-- ============================================

COMMIT;
