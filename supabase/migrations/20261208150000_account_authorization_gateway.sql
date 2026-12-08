
-- ============================================
-- UPP ONE
-- MODULE 1.5B-2A-3
-- ACCOUNT AUTHORIZATION GATEWAY
-- PERMANENT DATABASE MIGRATION
-- ============================================

BEGIN;

-- ============================================
-- 01. PRE-DEPLOYMENT SAFETY CHECK
-- ============================================

DO $check$
BEGIN

    IF to_regprocedure(
        'public.authorize_account_operation(text)'
    ) IS NOT NULL THEN

        RAISE EXCEPTION
            'Authorization gateway already exists';

    END IF;

    IF EXISTS (

        SELECT 1
        FROM auth.users
        WHERE id::text LIKE
            '15100000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM auth.sessions
        WHERE id::text LIKE
            '15100000-0000-4000-9000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_access_profiles
        WHERE user_id::text LIKE
            '15100000-0000-4000-8000-%'

    ) OR EXISTS (

        SELECT 1
        FROM public.user_role_assignments
        WHERE user_id::text LIKE
            '15100000-0000-4000-8000-%'

    ) THEN

        RAISE EXCEPTION
            'Temporary test data still exists';

    END IF;

END;
$check$;

-- ============================================
-- 02. ACCOUNT AUTHORIZATION GATEWAY
-- ============================================

CREATE FUNCTION public.authorize_account_operation(
    p_operation text
)

RETURNS boolean

LANGUAGE sql

STABLE

SECURITY INVOKER

SET search_path = ''

AS $function$

    SELECT COALESCE(

        private.is_authorized_session()

        AND private.is_access_eligible()

        AND CASE p_operation

            WHEN 'create' THEN
                private.has_permission(
                    'accounts.create'
                )

            WHEN 'update' THEN
                private.has_permission(
                    'accounts.update'
                )

            WHEN 'activate' THEN
                private.has_permission(
                    'accounts.manage'
                )

            WHEN 'suspend' THEN
                private.has_permission(
                    'accounts.manage'
                )

            WHEN 'deactivate' THEN
                private.has_permission(
                    'accounts.manage'
                )

            WHEN 'change_position' THEN
                private.has_permission(
                    'accounts.manage'
                )

            WHEN 'resend_invitation' THEN
                private.has_permission(
                    'accounts.create'
                )

            ELSE false

        END,

        false

    );

$function$;

-- ============================================
-- 03. EXPLICIT FUNCTION PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES

ON FUNCTION public.authorize_account_operation(text)

FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE

ON FUNCTION public.authorize_account_operation(text)

TO authenticated;

-- ============================================
-- 04. FUNCTION DOCUMENTATION
-- ============================================

COMMENT ON FUNCTION
public.authorize_account_operation(text)

IS 'UPP ONE account operation authorization gateway. Requires an authorized live password session, eligible account and operation-specific permission. Does not perform account mutations.';

-- ============================================
-- 05. PERMANENT MIGRATION
-- ============================================

COMMIT;
