-- ============================================
-- UPP ONE
-- Module: H-E3B-1
-- Create Access Permissions Catalog
-- ============================================
--
-- Approved architecture:
-- 8 user roles
-- 11 access modules
-- 10 access actions
-- 56 approved unique permission codes
--
-- This migration creates the catalog only.
-- Permission records will be seeded separately.
--
-- Client access remains denied until
-- dedicated read policies are installed.
-- ============================================

BEGIN;

CREATE TABLE public.access_permissions (

    code text PRIMARY KEY,

    module_code text NOT NULL,

    action_code text NOT NULL,

    description text NOT NULL,

    created_at timestamptz
        NOT NULL DEFAULT now(),

    -- ----------------------------------------
    -- Valid module codes
    -- ----------------------------------------

    CONSTRAINT access_permissions_module_check
        CHECK (
            module_code IN (
                'dashboard',
                'correspondence',
                'documents',
                'tasks',
                'projects',
                'finance',
                'activities',
                'reports',
                'accounts',
                'settings',
                'audit'
            )
        ),

    -- ----------------------------------------
    -- Valid action codes
    -- ----------------------------------------

    CONSTRAINT access_permissions_action_check
        CHECK (
            action_code IN (
                'view',
                'create',
                'update',
                'assign',
                'review',
                'approve',
                'archive',
                'restore',
                'export',
                'manage'
            )
        ),

    -- ----------------------------------------
    -- Permission code format
    -- ----------------------------------------

    CONSTRAINT access_permissions_code_check
        CHECK (
            code =
                module_code || '.' || action_code
        ),

    -- ----------------------------------------
    -- Prevent empty descriptions
    -- ----------------------------------------

    CONSTRAINT access_permissions_description_check
        CHECK (
            description ~ '[^[:space:]]'
        ),

    -- ----------------------------------------
    -- Prevent duplicate module-action pairs
    -- ----------------------------------------

    CONSTRAINT access_permissions_module_action_key
        UNIQUE (
            module_code,
            action_code
        )
);

-- ============================================
-- ENABLE ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.access_permissions
    ENABLE ROW LEVEL SECURITY;

-- ============================================
-- REMOVE CLIENT TABLE PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES
    ON TABLE public.access_permissions
    FROM PUBLIC;

REVOKE ALL PRIVILEGES
    ON TABLE public.access_permissions
    FROM anon;

REVOKE ALL PRIVILEGES
    ON TABLE public.access_permissions
    FROM authenticated;

-- ============================================
-- DOCUMENTATION
-- ============================================

COMMENT ON TABLE public.access_permissions IS
    'Official UPP ONE permission catalog. '
    'Managed through controlled database migrations.';

COMMENT ON COLUMN
    public.access_permissions.code IS
    'Unique permission code in module.action format.';

COMMENT ON COLUMN
    public.access_permissions.module_code IS
    'Approved UPP ONE access module code.';

COMMENT ON COLUMN
    public.access_permissions.action_code IS
    'Approved UPP ONE access action code.';

COMMENT ON COLUMN
    public.access_permissions.description IS
    'Human-readable permission description.';

COMMENT ON COLUMN
    public.access_permissions.created_at IS
    'Timestamp when the permission was created.';

-- ============================================
-- END MIGRATION
-- ============================================

COMMIT;
