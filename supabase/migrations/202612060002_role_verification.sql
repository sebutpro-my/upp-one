-- UPP ONE
-- Module 1.4H
-- H-E2C-1: Server-side role verification
--
-- Verifies the current user's assigned role.
-- Inactive accounts are denied.
-- No user ID can be supplied by the caller.
--
-- This function does not grant operational
-- permissions or authorize recovery sessions.

BEGIN;

-- 1. Create role verification function.

CREATE FUNCTION private.has_role(
    p_role_code text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$

    SELECT
        private.is_account_active()
        AND EXISTS (
            SELECT 1
            FROM public.user_role_assignments AS a
            JOIN public.access_roles AS r
                ON r.code = a.role_code
            WHERE a.user_id = (
                SELECT auth.uid()
            )
            AND a.role_code = p_role_code
        );

$function$;

-- 2. Restrict function execution.

REVOKE ALL
ON FUNCTION private.has_role(text)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE
ON FUNCTION private.has_role(text)
TO authenticated;

-- 3. Document the security boundary.

COMMENT ON FUNCTION private.has_role(text)
IS 'Checks whether the current active account has the requested registered role. Does not authorize operational permissions or recovery sessions.';

COMMIT;
