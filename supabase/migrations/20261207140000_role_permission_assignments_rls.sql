-- ============================================
-- UPP ONE
-- Module: H-E3C-2
-- Role Permission Mapping RLS and Privileges
-- ============================================
--
-- Eligible authenticated users:
-- Read mappings belonging to their own roles.
--
-- Anonymous users:
-- No access.
--
-- Direct client writes:
-- Prohibited for every application role.
--
-- System administrators receive no automatic
-- bypass of this policy.
-- ============================================

BEGIN;

LOCK TABLE public.role_permission_assignments
    IN ACCESS EXCLUSIVE MODE;

-- ============================================
-- PRE-MIGRATION VALIDATION
-- ============================================

DO $precheck$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM public.role_permission_assignments
    ) THEN

        RAISE EXCEPTION
            'Mapping table must be empty';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename =
            'role_permission_assignments'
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

    IF to_regprocedure(
        'private.has_role(text)'
    ) IS NULL THEN

        RAISE EXCEPTION
            'Role verification function is missing';

    END IF;

    IF NOT has_function_privilege(
        'authenticated',
        'private.is_access_eligible()',
        'EXECUTE'
    ) THEN

        RAISE EXCEPTION
            'Eligibility execution unavailable';

    END IF;

    IF NOT has_function_privilege(
        'authenticated',
        'private.has_role(text)',
        'EXECUTE'
    ) THEN

        RAISE EXCEPTION
            'Role verification execution unavailable';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_roles
    ) <> 8 THEN

        RAISE EXCEPTION
            'Access role baseline mismatch';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN

        RAISE EXCEPTION
            'Permission catalog baseline mismatch';

    END IF;

END;
$precheck$;

-- ============================================
-- ENABLE ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.role_permission_assignments
    ENABLE ROW LEVEL SECURITY;

-- ============================================
-- RESET CLIENT TABLE PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON TABLE public.role_permission_assignments

FROM PUBLIC, anon, authenticated;

-- ============================================
-- RESET CLIENT COLUMN PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES (
    role_code,
    permission_code,
    assigned_at
)

ON TABLE public.role_permission_assignments

FROM PUBLIC, anon, authenticated;

-- ============================================
-- AUTHENTICATED READ ONLY
-- ============================================

GRANT SELECT

ON TABLE public.role_permission_assignments

TO authenticated;

-- ============================================
-- ELIGIBLE OWN-ROLE READ POLICY
-- ============================================

CREATE POLICY role_permissions_read_own_roles

ON public.role_permission_assignments

AS PERMISSIVE

FOR SELECT

TO authenticated

USING (

    (
        SELECT private.is_access_eligible()
    ) IS TRUE

    AND

    private.has_role(role_code) IS TRUE

);

-- ============================================
-- DOCUMENTATION
-- ============================================

COMMENT ON POLICY

    role_permissions_read_own_roles

ON public.role_permission_assignments

IS

    'Eligible authenticated users may read '
    'permission mappings belonging to their '
    'own assigned roles only. Direct client '
    'writes remain prohibited.';

-- ============================================
-- POST-MIGRATION VALIDATION
-- ============================================

DO $verify$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM pg_class
        WHERE oid =
            'public.role_permission_assignments'
                ::regclass
        AND relrowsecurity
    ) THEN

        RAISE EXCEPTION
            'RLS must remain enabled';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename =
            'role_permission_assignments'
    ) <> 1 THEN

        RAISE EXCEPTION
            'Expected exactly one mapping policy';

    END IF;

    IF NOT has_table_privilege(
        'authenticated',
        'public.role_permission_assignments',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Authenticated SELECT is missing';

    END IF;

    IF has_any_column_privilege(
        'anon',
        'public.role_permission_assignments',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Anonymous read access detected';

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
            'public.role_permission_assignments',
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
            'public.role_permission_assignments',
            p.privilege_name
        )
    ) THEN

        RAISE EXCEPTION
            'Unauthorized column privilege detected';

    END IF;

    IF has_table_privilege(
        'authenticated',
        'public.role_permission_assignments',
        'SELECT WITH GRANT OPTION'
    ) OR has_any_column_privilege(
        'authenticated',
        'public.role_permission_assignments',
        'SELECT WITH GRANT OPTION'
    ) THEN

        RAISE EXCEPTION
            'Unexpected SELECT grant option';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.role_permission_assignments
    ) THEN

        RAISE EXCEPTION
            'Mapping table must remain empty';

    END IF;

    RAISE NOTICE
        'Role permission RLS installed successfully';

END;
$verify$;

COMMIT;
