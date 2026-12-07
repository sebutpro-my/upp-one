-- ============================================
-- UPP ONE
-- Module: H-E3B-3
-- Access Permissions RLS and Privileges
-- ============================================
--
-- Eligible authenticated users:
-- SELECT only.
--
-- Anonymous users:
-- No access.
--
-- Direct client writes:
-- Prohibited for all application roles.
--
-- Reading the permission catalog does not
-- grant the permissions listed in it.
-- ============================================

BEGIN;

LOCK TABLE public.access_permissions
    IN ACCESS EXCLUSIVE MODE;

-- ============================================
-- PRE-MIGRATION VALIDATION
-- ============================================

DO $precheck$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN

        RAISE EXCEPTION
            'Expected exactly 56 permission codes';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename = 'access_permissions'
    ) THEN

        RAISE EXCEPTION
            'Unexpected existing RLS policy';

    END IF;

    IF to_regprocedure(
        'private.is_access_eligible()'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Eligibility function is missing';

    END IF;

    IF NOT has_function_privilege(
        'authenticated',
        'private.is_access_eligible()',
        'EXECUTE'
    ) THEN

        RAISE EXCEPTION
            'Authenticated eligibility function '
            'execution is unavailable';

    END IF;

END;
$precheck$;

-- ============================================
-- ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.access_permissions
    ENABLE ROW LEVEL SECURITY;

-- ============================================
-- RESET CLIENT TABLE PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES
    ON TABLE public.access_permissions
    FROM PUBLIC, anon, authenticated;

-- ============================================
-- RESET CLIENT COLUMN PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES (
    code,
    module_code,
    action_code,
    description,
    created_at
)
ON TABLE public.access_permissions
FROM PUBLIC, anon, authenticated;

-- ============================================
-- AUTHENTICATED READ ONLY
-- ============================================

GRANT SELECT
    ON TABLE public.access_permissions
    TO authenticated;

-- ============================================
-- ELIGIBLE ACCOUNT READ POLICY
-- ============================================

CREATE POLICY access_permissions_read_eligible

ON public.access_permissions

AS PERMISSIVE

FOR SELECT

TO authenticated

USING (
    (
        SELECT private.is_access_eligible()
    ) IS TRUE
);

-- ============================================
-- POLICY DOCUMENTATION
-- ============================================

COMMENT ON POLICY
    access_permissions_read_eligible
ON public.access_permissions IS
    'Allows authenticated users with an active '
    'eligible access profile and valid roles '
    'to read the permission catalog. '
    'Does not grant operational permissions.';

-- ============================================
-- POST-MIGRATION VALIDATION
-- ============================================

DO $verify$
BEGIN

    IF NOT (
        SELECT relrowsecurity
        FROM pg_class
        WHERE oid =
            'public.access_permissions'::regclass
    ) THEN

        RAISE EXCEPTION
            'RLS must remain enabled';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename = 'access_permissions'
    ) <> 1 THEN

        RAISE EXCEPTION
            'Expected exactly one RLS policy';

    END IF;

    IF NOT has_table_privilege(
        'authenticated',
        'public.access_permissions',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Authenticated SELECT is missing';

    END IF;

    IF has_any_column_privilege(
        'anon',
        'public.access_permissions',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Anonymous read privilege detected';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM (
            VALUES
                ('anon'),
                ('authenticated')
        ) AS r(role_name)

        CROSS JOIN (
            VALUES
                ('INSERT'),
                ('UPDATE'),
                ('DELETE'),
                ('TRUNCATE'),
                ('REFERENCES'),
                ('TRIGGER')
        ) AS p(privilege_name)

        WHERE has_table_privilege(
            r.role_name,
            'public.access_permissions',
            p.privilege_name
        )
    ) THEN

        RAISE EXCEPTION
            'Unauthorized table privilege detected';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM (
            VALUES
                ('anon'),
                ('authenticated')
        ) AS r(role_name)

        CROSS JOIN (
            VALUES
                ('INSERT'),
                ('UPDATE'),
                ('REFERENCES')
        ) AS p(privilege_name)

        WHERE has_any_column_privilege(
            r.role_name,
            'public.access_permissions',
            p.privilege_name
        )
    ) THEN

        RAISE EXCEPTION
            'Unauthorized column privilege detected';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN

        RAISE EXCEPTION
            'Permission catalog integrity failure';

    END IF;

    RAISE NOTICE
        'Access permissions RLS installed successfully';

END;
$verify$;

COMMIT;
