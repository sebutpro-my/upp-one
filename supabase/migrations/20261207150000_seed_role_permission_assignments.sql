-- ============================================
-- UPP ONE
-- Module: H-E3D-1
-- Seed Approved Role Permission Matrix
-- ============================================
--
-- Approved Flutter matrix:
-- 8 access roles
-- 56 unique permission codes
-- 154 role-permission assignments
--
-- Existing RLS and privileges are preserved.
-- No user profiles or user roles are modified.
-- ============================================

BEGIN;

SET LOCAL lock_timeout = '5s';

LOCK TABLE
    public.access_roles,
    public.access_permissions
IN SHARE MODE;

LOCK TABLE
    public.role_permission_assignments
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
            'Mapping table is not empty';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_roles
    ) <> 8 THEN

        RAISE EXCEPTION
            'Expected exactly 8 roles';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.access_permissions
    ) <> 56 THEN

        RAISE EXCEPTION
            'Expected exactly 56 permissions';

    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_class
        WHERE oid =
            'public.role_permission_assignments'
                ::regclass
        AND relrowsecurity
    ) THEN

        RAISE EXCEPTION
            'Mapping RLS must be enabled';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename =
            'role_permission_assignments'
    ) <> 1 THEN

        RAISE EXCEPTION
            'Mapping policy baseline mismatch';

    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_policies
        WHERE schemaname = 'public'
        AND tablename =
            'role_permission_assignments'
        AND policyname =
            'role_permissions_read_own_roles'
        AND cmd = 'SELECT'
        AND roles =
            ARRAY['authenticated']::name[]
    ) THEN

        RAISE EXCEPTION
            'Expected own-role policy is missing';

    END IF;

END;
$precheck$;

-- ============================================
-- CREATE TEMPORARY REFERENCE MATRIX
-- ============================================

CREATE TEMP TABLE upp_approved_role_permissions (

    role_code text NOT NULL,

    permission_code text NOT NULL,

    PRIMARY KEY (
        role_code,
        permission_code
    )

) ON COMMIT DROP;

INSERT INTO upp_approved_role_permissions (
    role_code,
    permission_code
)

SELECT

    approved.role_code,

    permission.code

FROM (

    VALUES

    -- ========================================
    -- 01. SYSTEM ADMIN
    -- 9 permissions
    -- ========================================

    (
        'system_admin',

        $permissions$
        dashboard.view
        accounts.view
        accounts.create
        accounts.update
        accounts.manage
        settings.view
        settings.manage
        audit.view
        audit.export
        $permissions$
    ),

    -- ========================================
    -- 02. MANAGEMENT
    -- 25 permissions
    -- ========================================

    (
        'management',

        $permissions$
        dashboard.view
        correspondence.view
        correspondence.review
        correspondence.approve
        documents.view
        documents.review
        documents.approve
        tasks.view
        tasks.assign
        tasks.review
        projects.view
        projects.review
        projects.approve
        finance.view
        finance.review
        finance.approve
        activities.view
        activities.review
        activities.approve
        reports.view
        reports.review
        reports.approve
        reports.export
        accounts.view
        audit.view
        $permissions$
    ),

    -- ========================================
    -- 03. UNIT HEAD
    -- 40 permissions
    -- ========================================

    (
        'unit_head',

        $permissions$
        dashboard.view
        correspondence.view
        correspondence.assign
        correspondence.review
        correspondence.approve
        correspondence.archive
        correspondence.export
        documents.view
        documents.review
        documents.assign
        documents.approve
        documents.archive
        documents.export
        documents.manage
        tasks.view
        tasks.create
        tasks.update
        tasks.assign
        tasks.review
        tasks.approve
        projects.view
        projects.assign
        projects.review
        projects.approve
        finance.view
        finance.review
        finance.approve
        activities.view
        activities.create
        activities.update
        activities.review
        activities.approve
        reports.view
        reports.review
        reports.export
        reports.approve
        accounts.view
        settings.view
        settings.manage
        audit.view
        $permissions$
    ),

    -- ========================================
    -- 04. TECHNICAL OFFICER
    -- 24 permissions
    -- ========================================

    (
        'technical_officer',

        $permissions$
        dashboard.view
        correspondence.view
        correspondence.create
        correspondence.update
        documents.view
        documents.create
        documents.update
        documents.export
        documents.review
        tasks.view
        tasks.update
        projects.view
        projects.create
        projects.update
        projects.export
        finance.view
        finance.update
        activities.view
        activities.create
        activities.update
        reports.view
        reports.create
        reports.update
        reports.export
        $permissions$
    ),

    -- ========================================
    -- 05. ADMINISTRATION
    -- 21 permissions
    -- ========================================

    (
        'administration',

        $permissions$
        dashboard.view
        correspondence.view
        correspondence.create
        correspondence.update
        correspondence.archive
        correspondence.export
        documents.view
        documents.create
        documents.update
        documents.archive
        documents.export
        tasks.view
        tasks.update
        projects.view
        activities.view
        activities.create
        activities.update
        reports.view
        reports.create
        reports.update
        reports.export
        $permissions$
    ),

    -- ========================================
    -- 06. FINANCE
    -- 21 permissions
    -- ========================================

    (
        'finance',

        $permissions$
        dashboard.view
        correspondence.view
        documents.view
        documents.create
        documents.update
        documents.review
        documents.export
        tasks.view
        tasks.update
        projects.view
        finance.view
        finance.create
        finance.update
        finance.review
        finance.export
        activities.view
        reports.view
        reports.create
        reports.update
        reports.review
        reports.export
        $permissions$
    ),

    -- ========================================
    -- 07. OPERATIONAL SUPPORT
    -- 7 permissions
    -- ========================================

    (
        'operational_support',

        $permissions$
        dashboard.view
        correspondence.view
        correspondence.update
        documents.view
        tasks.view
        tasks.update
        activities.view
        $permissions$
    ),

    -- ========================================
    -- 08. VIEWER
    -- 7 permissions
    -- ========================================

    (
        'viewer',

        $permissions$
        dashboard.view
        correspondence.view
        documents.view
        tasks.view
        projects.view
        activities.view
        reports.view
        $permissions$
    )

) AS approved (
    role_code,
    permission_list
)

CROSS JOIN LATERAL regexp_split_to_table(

    approved.permission_list,

    '[[:space:]]+'

) AS permission(code)

WHERE permission.code <> '';

-- ============================================
-- VALIDATE REFERENCE MATRIX
-- ============================================

DO $reference_check$
DECLARE

    v_case record;

BEGIN

    IF (
        SELECT COUNT(*)
        FROM upp_approved_role_permissions
    ) <> 154 THEN

        RAISE EXCEPTION
            'Reference must contain 154 mappings';

    END IF;

    IF (
        SELECT COUNT(DISTINCT role_code)
        FROM upp_approved_role_permissions
    ) <> 8 THEN

        RAISE EXCEPTION
            'Reference must contain 8 roles';

    END IF;

    IF (
        SELECT COUNT(DISTINCT permission_code)
        FROM upp_approved_role_permissions
    ) <> 56 THEN

        RAISE EXCEPTION
            'Reference must contain 56 permissions';

    END IF;

    -- Exact role catalog comparison.

    IF EXISTS (

        SELECT role_code
        FROM upp_approved_role_permissions

        EXCEPT

        SELECT code
        FROM public.access_roles

    ) OR EXISTS (

        SELECT code
        FROM public.access_roles

        EXCEPT

        SELECT role_code
        FROM upp_approved_role_permissions

    ) THEN

        RAISE EXCEPTION
            'Role catalog mismatch';

    END IF;

    -- Exact permission catalog comparison.

    IF EXISTS (

        SELECT permission_code
        FROM upp_approved_role_permissions

        EXCEPT

        SELECT code
        FROM public.access_permissions

    ) OR EXISTS (

        SELECT code
        FROM public.access_permissions

        EXCEPT

        SELECT permission_code
        FROM upp_approved_role_permissions

    ) THEN

        RAISE EXCEPTION
            'Permission catalog mismatch';

    END IF;

    -- Verify approved count for every role.

    FOR v_case IN

        SELECT *
        FROM (
            VALUES
                ('system_admin', 9),
                ('management', 25),
                ('unit_head', 40),
                ('technical_officer', 24),
                ('administration', 21),
                ('finance', 21),
                ('operational_support', 7),
                ('viewer', 7)
        ) AS counts (
            role_code,
            expected_count
        )

    LOOP

        IF (
            SELECT COUNT(*)
            FROM upp_approved_role_permissions AS p
            WHERE p.role_code =
                v_case.role_code
        ) <> v_case.expected_count

        THEN

            RAISE EXCEPTION
                'Invalid permission count for role: %',
                v_case.role_code;

        END IF;

    END LOOP;

END;
$reference_check$;

-- ============================================
-- INSERT APPROVED ROLE PERMISSION MAPPINGS
-- ============================================

INSERT INTO public.role_permission_assignments (

    role_code,

    permission_code

)

SELECT

    role_code,

    permission_code

FROM upp_approved_role_permissions

ORDER BY role_code, permission_code;

-- ============================================
-- VERIFY EXACT IMPORT BEFORE COMMIT
-- ============================================

DO $verify$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM public.role_permission_assignments
    ) <> 154 THEN

        RAISE EXCEPTION
            'Expected 154 imported mappings';

    END IF;

    -- No approved mapping may be missing.

    IF EXISTS (

        SELECT role_code, permission_code
        FROM upp_approved_role_permissions

        EXCEPT

        SELECT role_code, permission_code
        FROM public.role_permission_assignments

    ) THEN

        RAISE EXCEPTION
            'Approved mappings are missing';

    END IF;

    -- No unexpected mapping may exist.

    IF EXISTS (

        SELECT role_code, permission_code
        FROM public.role_permission_assignments

        EXCEPT

        SELECT role_code, permission_code
        FROM upp_approved_role_permissions

    ) THEN

        RAISE EXCEPTION
            'Unexpected mappings detected';

    END IF;

    -- Verify timestamps.

    IF EXISTS (
        SELECT 1
        FROM public.role_permission_assignments
        WHERE assigned_at IS NULL
    ) THEN

        RAISE EXCEPTION
            'Mapping timestamp missing';

    END IF;

    -- Restore is not assigned to any role.

    IF EXISTS (
        SELECT 1
        FROM public.role_permission_assignments
        WHERE permission_code LIKE '%.restore'
    ) THEN

        RAISE EXCEPTION
            'Unauthorized restore permission';

    END IF;

    -- RLS must remain enabled.

    IF NOT EXISTS (
        SELECT 1
        FROM pg_class
        WHERE oid =
            'public.role_permission_assignments'
                ::regclass
        AND relrowsecurity
    ) THEN

        RAISE EXCEPTION
            'Mapping RLS is not enabled';

    END IF;

    -- Authenticated SELECT must be preserved.

    IF NOT has_table_privilege(
        'authenticated',
        'public.role_permission_assignments',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Authenticated SELECT is missing';

    END IF;

    -- Anonymous access must remain blocked.

    IF has_any_column_privilege(
        'anon',
        'public.role_permission_assignments',
        'SELECT'
    ) THEN

        RAISE EXCEPTION
            'Anonymous read access detected';

    END IF;

    -- Client write privileges must remain blocked.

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

    ) OR EXISTS (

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
            'Unauthorized client privileges detected';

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

    RAISE NOTICE
        'UPP ONE: 154 approved mappings imported';

END;
$verify$;

COMMIT;
