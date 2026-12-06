-- UPP ONE
-- Module 1.4H
-- H-E2C-2: Server-side access eligibility
--
-- Verifies the current user's basic eligibility:
-- 1. Authenticated identity exists.
-- 2. Account profile is active.
-- 3. At least one registered role exists.
--
-- This function does not authorize specific
-- permissions or recovery sessions.

BEGIN;

-- 1. Create access eligibility function.

CREATE FUNCTION private.is_access_eligible()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$

    SELECT
        (SELECT auth.uid()) IS NOT NULL
        AND private.is_account_active()
        AND EXISTS (
            SELECT 1
            FROM public.user_role_assignments AS a
            JOIN public.access_roles AS r
                ON r.code = a.role_code
            WHERE a.user_id = (
                SELECT auth.uid()
            )
        );

$function$;

-- 2. Restrict function execution.

REVOKE ALL
ON FUNCTION private.is_access_eligible()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE
ON FUNCTION private.is_access_eligible()
TO authenticated;

-- 3. Document the security boundary.

COMMENT ON FUNCTION private.is_access_eligible()
IS 'Checks basic eligibility of the current active account with at least one registered role. Does not authorize operational permissions or recovery sessions.';

COMMIT;
