
-- ============================================
-- UPP ONE
-- MODULE 1.5B-2B-3
-- STAFF PROFILE MANAGEMENT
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
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Account activity log already exists';

    END IF;

    IF to_regprocedure(
        'public.manage_staff_profile(uuid,text,jsonb)'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Staff management RPC already exists';

    END IF;

    IF to_regprocedure(
        'public.authorize_account_operation(text)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Authorization gateway is missing';

    END IF;

    IF EXISTS (

        SELECT 1
        FROM auth.users
        WHERE id::text LIKE
            '15200000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM auth.sessions
        WHERE id::text LIKE
            '15200000-0000-4000-9000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_access_profiles
        WHERE user_id::text LIKE
            '15200000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_role_assignments
        WHERE user_id::text LIKE
            '15200000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.staff_profiles
        WHERE user_id::text LIKE
            '15200000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.staff_supervision_areas
        WHERE user_id::text LIKE
            '15200000-0000-4000-8000-%'

    ) THEN

        RAISE EXCEPTION
            'Temporary test data still exists';

    END IF;

END;
$check$;

-- ============================================
-- 01. PRIVATE ACCOUNT ACTIVITY LOG
-- ============================================

CREATE TABLE private.account_activity_log (

    id uuid PRIMARY KEY
        DEFAULT gen_random_uuid(),

    actor_user_id uuid NOT NULL,

    target_user_id uuid NOT NULL,

    operation text NOT NULL,

    created_at timestamptz
        NOT NULL DEFAULT now(),

    CONSTRAINT account_activity_operation_check
        CHECK (operation ~ '[^[:space:]]')

);

ALTER TABLE private.account_activity_log
    ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES ON TABLE
    private.account_activity_log
FROM PUBLIC, anon, authenticated, service_role;

CREATE INDEX account_activity_target_idx
ON private.account_activity_log(
    target_user_id,
    created_at DESC
);

CREATE INDEX account_activity_actor_idx
ON private.account_activity_log(
    actor_user_id,
    created_at DESC
);

-- ============================================
-- 02. SECURE STAFF PROFILE MANAGEMENT RPC
-- ============================================

CREATE FUNCTION public.manage_staff_profile(

    p_user_id uuid,

    p_operation text,

    p_data jsonb

)

RETURNS boolean

LANGUAGE plpgsql

VOLATILE

SECURITY DEFINER

SET search_path = ''

AS $function$

DECLARE

    v_actor uuid;

    v_position text;

    v_supervisor uuid;

    v_allowed_keys text[];

BEGIN

    -- ----------------------------------------
    -- A. OPERATION VALIDATION
    -- ----------------------------------------

    IF p_operation IS NULL

        OR p_operation NOT IN (
            'update',
            'change_position'
        )

    THEN

        RAISE EXCEPTION 'Unsupported operation'
            USING ERRCODE = '22023';

    END IF;

    -- Serialize account-management mutations.

    PERFORM pg_catalog.pg_advisory_xact_lock(
        15002001::bigint
    );

    -- ----------------------------------------
    -- B. SERVER-SIDE AUTHORIZATION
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
    -- C. TARGET AND PAYLOAD VALIDATION
    -- ----------------------------------------

    IF p_user_id IS NULL

        OR p_data IS NULL

        OR jsonb_typeof(p_data) <> 'object'

        OR p_data = '{}'::jsonb

    THEN

        RAISE EXCEPTION 'Invalid request'
            USING ERRCODE = '22023';

    END IF;

    IF p_operation = 'update' THEN

        v_allowed_keys := ARRAY[

            'full_name',
            'display_name',
            'position_grade',
            'official_email',
            'phone_number',
            'supervision_areas'

        ];

    ELSE

        v_allowed_keys := ARRAY[

            'position_code',
            'supervisor_user_id'

        ];

    END IF;

    IF EXISTS (

        SELECT 1

        FROM jsonb_object_keys(p_data) AS k(key)

        WHERE NOT (k.key = ANY(v_allowed_keys))

    ) THEN

        RAISE EXCEPTION 'Unsupported field'
            USING ERRCODE = '22023';

    END IF;

    IF EXISTS (

        SELECT 1

        FROM jsonb_each(p_data) AS e(key, value)

        WHERE e.key <> 'supervision_areas'

        AND jsonb_typeof(e.value)
            NOT IN ('string', 'null')

    ) THEN

        RAISE EXCEPTION 'Invalid field type'
            USING ERRCODE = '22023';

    END IF;

    PERFORM 1

    FROM public.staff_profiles

    WHERE user_id = p_user_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION 'Staff profile not found'
            USING ERRCODE = 'P0002';

    END IF;

    -- ----------------------------------------
    -- D. UPDATE STAFF PROFILE
    -- ----------------------------------------

    IF p_operation = 'update' THEN

        IF p_data ? 'supervision_areas' THEN

            IF jsonb_typeof(
                p_data -> 'supervision_areas'
            ) <> 'array' THEN

                RAISE EXCEPTION
                    'Supervision areas must be an array'
                    USING ERRCODE = '22023';

            END IF;

            IF jsonb_array_length(
                p_data -> 'supervision_areas'
            ) > 50 THEN

                RAISE EXCEPTION
                    'Too many supervision areas'
                    USING ERRCODE = '22023';

            END IF;

            IF EXISTS (

                SELECT 1

                FROM jsonb_array_elements(
                    p_data -> 'supervision_areas'
                ) AS a(value)

                WHERE jsonb_typeof(a.value)
                    <> 'string'

            ) THEN

                RAISE EXCEPTION
                    'Invalid supervision area'
                    USING ERRCODE = '22023';

            END IF;

        END IF;

        UPDATE public.staff_profiles AS s

        SET

            full_name = CASE

                WHEN p_data ? 'full_name'

                THEN btrim(p_data ->> 'full_name')

                ELSE s.full_name

            END,

            display_name = CASE

                WHEN p_data ? 'display_name'

                THEN NULLIF(
                    btrim(p_data ->> 'display_name'),
                    ''
                )

                ELSE s.display_name

            END,

            position_grade = CASE

                WHEN p_data ? 'position_grade'

                THEN NULLIF(
                    btrim(p_data ->> 'position_grade'),
                    ''
                )

                ELSE s.position_grade

            END,

            official_email = CASE

                WHEN p_data ? 'official_email'

                THEN NULLIF(
                    btrim(p_data ->> 'official_email'),
                    ''
                )

                ELSE s.official_email

            END,

            phone_number = CASE

                WHEN p_data ? 'phone_number'

                THEN NULLIF(
                    btrim(p_data ->> 'phone_number'),
                    ''
                )

                ELSE s.phone_number

            END,

            updated_at = now()

        WHERE s.user_id = p_user_id;

        -- Replace supervision areas atomically.

        IF p_data ? 'supervision_areas' THEN

            DELETE FROM public.staff_supervision_areas

            WHERE user_id = p_user_id;

            INSERT INTO public.staff_supervision_areas (

                user_id,

                area_name

            )

            SELECT

                p_user_id,

                btrim(a.area_name)

            FROM jsonb_array_elements_text(

                p_data -> 'supervision_areas'

            ) AS a(area_name);

        END IF;

    -- ----------------------------------------
    -- E. CHANGE POSITION OR SUPERVISOR
    -- ----------------------------------------

    ELSIF p_operation = 'change_position' THEN

        SELECT

            s.position_code,

            s.supervisor_user_id

        INTO

            v_position,

            v_supervisor

        FROM public.staff_profiles AS s

        WHERE s.user_id = p_user_id;

        IF p_data ? 'position_code' THEN

            v_position := p_data ->> 'position_code';

            IF NOT EXISTS (

                SELECT 1

                FROM public.organization_positions AS op

                WHERE op.code = v_position

                AND op.is_active IS TRUE

            ) THEN

                RAISE EXCEPTION 'Invalid position'
                    USING ERRCODE = '22023';

            END IF;

        END IF;

        IF p_data ? 'supervisor_user_id' THEN

            v_supervisor :=

                (p_data ->> 'supervisor_user_id')::uuid;

        END IF;

        IF v_supervisor IS NOT NULL THEN

            IF NOT EXISTS (

                SELECT 1

                FROM public.staff_profiles

                WHERE user_id = v_supervisor

            ) THEN

                RAISE EXCEPTION 'Supervisor not found'
                    USING ERRCODE = '22023';

            END IF;

            -- Prevent circular supervision.

            IF EXISTS (

                WITH RECURSIVE supervisor_chain AS (

                    SELECT

                        s.user_id,

                        s.supervisor_user_id

                    FROM public.staff_profiles AS s

                    WHERE s.user_id = v_supervisor

                    UNION

                    SELECT

                        s.user_id,

                        s.supervisor_user_id

                    FROM public.staff_profiles AS s

                    JOIN supervisor_chain AS sc

                        ON s.user_id =
                            sc.supervisor_user_id

                )

                SELECT 1

                FROM supervisor_chain

                WHERE user_id = p_user_id

            ) THEN

                RAISE EXCEPTION
                    'Circular supervision is not allowed'
                    USING ERRCODE = '22023';

            END IF;

        END IF;

        UPDATE public.staff_profiles

        SET

            position_code = v_position,

            supervisor_user_id = v_supervisor,

            updated_at = now()

        WHERE user_id = p_user_id;

    END IF;

    -- ----------------------------------------
    -- F. ACCOUNT ACTIVITY AUDIT
    -- ----------------------------------------

    INSERT INTO private.account_activity_log (

        actor_user_id,

        target_user_id,

        operation

    )

    VALUES (

        v_actor,

        p_user_id,

        p_operation

    );

    RETURN true;

END;

$function$;

-- ============================================
-- 03. EXPLICIT FUNCTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION public.manage_staff_profile(
    uuid, text, jsonb
)

FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE

ON FUNCTION public.manage_staff_profile(
    uuid, text, jsonb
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

    IF NOT has_function_privilege(
        'authenticated',
        'public.manage_staff_profile(uuid,text,jsonb)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'anon',
        'public.manage_staff_profile(uuid,text,jsonb)',
        'EXECUTE'
    )

    OR has_function_privilege(
        'service_role',
        'public.manage_staff_profile(uuid,text,jsonb)',
        'EXECUTE'
    )

    THEN

        RAISE EXCEPTION
            'Unexpected staff management RPC privileges';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM private.account_activity_log
    ) THEN

        RAISE EXCEPTION
            'Activity log must be initially empty';

    END IF;

END;
$check$;

-- ============================================
-- 05. FUNCTION AND TABLE DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION
public.manage_staff_profile(uuid,text,jsonb)

IS 'UPP ONE authorized staff profile and organization management RPC with transactional audit logging.';

COMMENT ON TABLE
private.account_activity_log

IS 'UPP ONE internal account administration activity log. Direct client access is prohibited.';

-- ============================================
-- 06. PERMANENT MIGRATION COMMIT
-- ============================================

COMMIT;
