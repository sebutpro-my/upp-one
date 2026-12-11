-- UPP ONE | Module 1.5 | Package 5D-2B
-- Align registration actor session checks with activation cutoff protection.
-- Mirrors the hardening SQL applied and verified in Supabase.

BEGIN;

SET LOCAL lock_timeout = '10s';

SELECT pg_advisory_xact_lock(15002001);

CREATE OR REPLACE FUNCTION
private.require_registration_actor(
    p_actor_user_id uuid,
    p_actor_session_id uuid
)
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY INVOKER
SET search_path TO ''
AS $function$
BEGIN
    -- A. Verify live administrator session and activation cutoff.
    IF p_actor_user_id IS NULL
        OR p_actor_session_id IS NULL
        OR NOT EXISTS (
            SELECT 1
            FROM auth.sessions s
            WHERE s.id = p_actor_session_id
              AND s.user_id = p_actor_user_id
              AND (
                  s.not_after IS NULL
                  OR s.not_after > pg_catalog.clock_timestamp()
              )
              AND NOT EXISTS (
                  SELECT 1
                  FROM private.staff_onboarding_evidence e
                  WHERE e.user_id = s.user_id
                    AND e.activated_at IS NOT NULL
                    AND (
                        s.created_at IS NULL
                        OR s.created_at <= e.activated_at
                    )
              )
        )
    THEN
        RAISE EXCEPTION 'Invalid administrator session'
            USING ERRCODE = '42501';
    END IF;

    -- B. Verify active account and registration permission.
    IF NOT EXISTS (
        SELECT 1
        FROM public.user_access_profiles ap
        JOIN public.user_role_assignments ra
          ON ra.user_id = ap.user_id
        JOIN public.role_permission_assignments rp
          ON rp.role_code = ra.role_code
        WHERE ap.user_id = p_actor_user_id
          AND ap.status = 'active'
          AND rp.permission_code = 'accounts.create'
    )
    THEN
        RAISE EXCEPTION 'Registration access denied'
            USING ERRCODE = '42501';
    END IF;
END;
$function$;

-- C. Preserve restricted execution privileges.
REVOKE ALL ON FUNCTION
private.require_registration_actor(uuid, uuid)
FROM PUBLIC, anon, authenticated, service_role;

-- D. Verify execution restrictions before commit.
DO $verify$
BEGIN
    IF has_function_privilege(
        'anon',
        'private.require_registration_actor(uuid,uuid)',
        'EXECUTE'
    )
    OR has_function_privilege(
        'authenticated',
        'private.require_registration_actor(uuid,uuid)',
        'EXECUTE'
    )
    OR has_function_privilege(
        'service_role',
        'private.require_registration_actor(uuid,uuid)',
        'EXECUTE'
    )
    THEN
        RAISE EXCEPTION 'Unsafe registration actor privileges';
    END IF;
END;
$verify$;

COMMIT;
