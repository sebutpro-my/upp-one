-- UPP ONE
-- Module 1.4H
-- H-E2B: Server-side account eligibility
--
-- Purpose:
-- Verify the current user's active account status.
-- This function does not grant operational access.
--
-- Existing access tables and RLS policies
-- remain unchanged.

BEGIN;

-- 1. Create internal authorization schema.

CREATE SCHEMA IF NOT EXISTS private;

REVOKE ALL ON SCHEMA private
FROM PUBLIC, anon, authenticated;

GRANT USAGE ON SCHEMA private
TO authenticated;

-- 2. Create active account verification function.

CREATE FUNCTION private.is_account_active()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$

    SELECT EXISTS (
        SELECT 1
        FROM public.user_access_profiles AS p
        WHERE p.user_id = (
            SELECT auth.uid()
        )
        AND p.status = 'active'
    );

$function$;

-- 3. Restrict direct function privileges.

REVOKE ALL
ON FUNCTION private.is_account_active()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE
ON FUNCTION private.is_account_active()
TO authenticated;

-- 4. Document the security boundary.

COMMENT ON FUNCTION private.is_account_active()
IS 'Checks the current authenticated user active profile status. Does not authorize roles, permissions or recovery sessions.';

COMMIT;
