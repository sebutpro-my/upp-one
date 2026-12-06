-- UPP ONE
-- Module 1.4H
-- H-E2D-2: Authorization function hardening
--
-- Security scope:
-- 1. Protect the private schema.
-- 2. Enforce explicit function privileges.
-- 3. Prevent client privilege delegation.
-- 4. Preserve SECURITY INVOKER.
-- 5. Preserve an empty search_path.
--
-- Global default privileges are unchanged.
-- Existing public tables and RLS policies
-- are unchanged.
--
-- All future authorization functions must
-- explicitly revoke default client privileges
-- and grant only the required permissions
-- within the same migration transaction.

BEGIN;

-- 1. Validate existing object ownership.

DO $audit$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_namespace AS n
        WHERE n.nspname = 'private'
        AND pg_catalog.pg_get_userbyid(
            n.nspowner
        ) = 'postgres'
    ) THEN
        RAISE EXCEPTION
            'Unexpected private schema ownership';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM pg_catalog.pg_proc AS p
        WHERE p.oid IN (
            to_regprocedure(
                'private.is_account_active()'
            ),
            to_regprocedure(
                'private.has_role(text)'
            ),
            to_regprocedure(
                'private.is_access_eligible()'
            )
        )
        AND pg_catalog.pg_get_userbyid(
            p.proowner
        ) = 'postgres'
    ) <> 3 THEN
        RAISE EXCEPTION
            'Unexpected authorization function ownership';
    END IF;

END;
$audit$;

-- 2. Harden schema privileges.

REVOKE ALL ON SCHEMA private
FROM PUBLIC, anon, authenticated;

GRANT USAGE ON SCHEMA private
TO authenticated;

-- 3. Harden active account function.

ALTER FUNCTION private.is_account_active()
SECURITY INVOKER;

ALTER FUNCTION private.is_account_active()
SET search_path = '';

REVOKE ALL
ON FUNCTION private.is_account_active()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE
ON FUNCTION private.is_account_active()
TO authenticated;

-- 4. Harden role verification function.

ALTER FUNCTION private.has_role(text)
SECURITY INVOKER;

ALTER FUNCTION private.has_role(text)
SET search_path = '';

REVOKE ALL
ON FUNCTION private.has_role(text)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE
ON FUNCTION private.has_role(text)
TO authenticated;

-- 5. Harden access eligibility function.

ALTER FUNCTION private.is_access_eligible()
SECURITY INVOKER;

ALTER FUNCTION private.is_access_eligible()
SET search_path = '';

REVOKE ALL
ON FUNCTION private.is_access_eligible()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE
ON FUNCTION private.is_access_eligible()
TO authenticated;

-- 6. Document internal schema boundary.

COMMENT ON SCHEMA private IS
'UPP ONE internal authorization schema. Must not be exposed through the Data API. Future functions require explicit privilege revocation and least-privilege grants in the same migration transaction.';

-- 7. Validate effective client privileges.

DO $audit$
BEGIN

    IF has_schema_privilege(
        'anon', 'private', 'USAGE'
    )
    OR has_schema_privilege(
        'anon', 'private', 'CREATE'
    )
    OR has_schema_privilege(
        'authenticated', 'private', 'CREATE'
    )
    OR has_schema_privilege(
        'authenticated',
        'private',
        'USAGE WITH GRANT OPTION'
    )
    OR NOT has_schema_privilege(
        'authenticated', 'private', 'USAGE'
    ) THEN
        RAISE EXCEPTION
            'Unexpected client schema privileges';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_proc AS p
        WHERE p.oid IN (
            to_regprocedure(
                'private.is_account_active()'
            ),
            to_regprocedure(
                'private.has_role(text)'
            ),
            to_regprocedure(
                'private.is_access_eligible()'
            )
        )
        AND (
            p.prosecdef
            OR has_function_privilege(
                'anon', p.oid, 'EXECUTE'
            )
            OR NOT has_function_privilege(
                'authenticated',
                p.oid,
                'EXECUTE'
            )
            OR has_function_privilege(
                'authenticated',
                p.oid,
                'EXECUTE WITH GRANT OPTION'
            )
            OR EXISTS (
                SELECT 1
                FROM aclexplode(
                    COALESCE(
                        p.proacl,
                        acldefault('f', p.proowner)
                    )
                ) AS a
                WHERE a.grantee = 0
                AND a.privilege_type = 'EXECUTE'
            )
        )
    ) THEN
        RAISE EXCEPTION
            'Unexpected authorization function privileges';
    END IF;

END;
$audit$;

COMMIT;
