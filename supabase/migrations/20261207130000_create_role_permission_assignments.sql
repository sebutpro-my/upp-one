-- ============================================
-- UPP ONE
-- Module: H-E3C-1
-- Create Role Permission Assignments
-- ============================================
--
-- Approved architecture:
-- 8 access roles
-- 56 registered permission codes
-- 154 approved role-permission assignments
--
-- This migration creates the mapping table.
-- No role-permission records are seeded yet.
-- Client access remains denied.
-- ============================================

BEGIN;

-- ============================================
-- PRE-MIGRATION VALIDATION
-- ============================================

DO $precheck$
BEGIN

    IF to_regclass(
        'public.role_permission_assignments'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Role permission mapping already exists';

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

END;
$precheck$;

-- ============================================
-- CREATE ROLE PERMISSION MAPPING
-- ============================================

CREATE TABLE public.role_permission_assignments (

    role_code text NOT NULL,

    permission_code text NOT NULL,

    assigned_at timestamptz
        NOT NULL DEFAULT now(),

    -- Prevent duplicate role-permission mappings.

    CONSTRAINT role_permission_assignments_pkey

        PRIMARY KEY (
            role_code,
            permission_code
        ),

    -- Require an existing registered role.

    CONSTRAINT role_permission_assignments_role_fkey

        FOREIGN KEY (role_code)

        REFERENCES public.access_roles(code)

        ON UPDATE RESTRICT

        ON DELETE RESTRICT,

    -- Require an existing registered permission.

    CONSTRAINT role_permission_assignments_permission_fkey

        FOREIGN KEY (permission_code)

        REFERENCES public.access_permissions(code)

        ON UPDATE RESTRICT

        ON DELETE RESTRICT

);

-- ============================================
-- ADD PERMISSION LOOKUP INDEX
-- ============================================
--
-- The composite primary key already supports
-- lookups starting with role_code.
--
-- This additional index supports permission
-- lookups and foreign key reference checks.

CREATE INDEX role_permission_assignments_permission_idx

    ON public.role_permission_assignments (
        permission_code
    );

-- ============================================
-- ENABLE ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.role_permission_assignments

    ENABLE ROW LEVEL SECURITY;

-- ============================================
-- REMOVE CLIENT TABLE PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

    ON TABLE public.role_permission_assignments

    FROM PUBLIC, anon, authenticated;

-- ============================================
-- REMOVE CLIENT COLUMN PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES (
    role_code,
    permission_code,
    assigned_at
)

ON TABLE public.role_permission_assignments

FROM PUBLIC, anon, authenticated;

-- ============================================
-- DOCUMENTATION
-- ============================================

COMMENT ON TABLE

    public.role_permission_assignments

IS

    'Official UPP ONE role-permission mapping. '
    'Managed through controlled migrations.';

COMMENT ON COLUMN

    public.role_permission_assignments.role_code

IS

    'Registered role from public.access_roles.';

COMMENT ON COLUMN

    public.role_permission_assignments.permission_code

IS

    'Registered permission from '
    'public.access_permissions.';

COMMENT ON COLUMN

    public.role_permission_assignments.assigned_at

IS

    'Timestamp when the role-permission '
    'mapping was created.';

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
            'RLS must be enabled';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename =
            'role_permission_assignments'
    ) THEN

        RAISE EXCEPTION
            'Unexpected RLS policy';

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
                ('SELECT'),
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
            'Unexpected client table privilege';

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
                ('SELECT'),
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
            'Unexpected client column privilege';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.role_permission_assignments
    ) THEN

        RAISE EXCEPTION
            'New role permission table must be empty';

    END IF;

    RAISE NOTICE
        'Role permission mapping created successfully';

END;
$verify$;

COMMIT;
