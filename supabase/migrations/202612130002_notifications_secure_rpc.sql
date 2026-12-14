-- UPP ONE | Module 1.14G-1 | Secure notification RPC migration

-- Function definitions exported from installed PostgreSQL on 2026-12-14.

-- Ownership and grants explicitly restored; requires foundation and access functions.

-- Archive only for current database; validate on staging before deployment.

BEGIN;

DO $preflight$
BEGIN
    IF current_user <> 'postgres' THEN
        RAISE EXCEPTION 'Run as postgres';
    END IF;
    IF pg_catalog.to_regclass('private.notifications') IS NULL
       OR pg_catalog.to_regprocedure('private.is_authorized_session()') IS NULL
       OR pg_catalog.to_regprocedure('private.is_access_eligible()') IS NULL
       OR pg_catalog.to_regprocedure('private.has_permission(text)') IS NULL THEN
        RAISE EXCEPTION 'Notification dependencies missing';
    END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION private.require_notification_access()
 RETURNS uuid
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
BEGIN
    v_user_id := auth.uid();

    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required'
            USING ERRCODE = '42501';
    END IF;

    IF private.is_authorized_session() IS NOT TRUE
       OR private.is_access_eligible() IS NOT TRUE
       OR private.has_permission('dashboard.view') IS NOT TRUE
    THEN
        RAISE EXCEPTION 'Notification access denied'
            USING ERRCODE = '42501';
    END IF;

    RETURN v_user_id;
END;
$function$;

ALTER FUNCTION private.require_notification_access() OWNER TO postgres;

REVOKE ALL ON FUNCTION private.require_notification_access() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.get_my_notification_summary()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
    v_result jsonb;
BEGIN
    v_user_id := private.require_notification_access();

    SELECT jsonb_build_object(
        'total_count', count(*),
        'unread_count',
            count(*) FILTER (WHERE n.read_at IS NULL)
    )
    INTO v_result
    FROM private.notifications n
    WHERE n.recipient_user_id = v_user_id;

    RETURN v_result;
END;
$function$;

ALTER FUNCTION public.get_my_notification_summary() OWNER TO postgres;

REVOKE ALL ON FUNCTION public.get_my_notification_summary() FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.get_my_notification_summary() TO authenticated;

CREATE OR REPLACE FUNCTION public.list_my_notifications(p_limit integer DEFAULT 20, p_unread_only boolean DEFAULT false, p_category text DEFAULT NULL::text, p_before_created_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_before_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
    v_result jsonb;
BEGIN
    v_user_id := private.require_notification_access();

    IF p_limit IS NULL
       OR p_limit < 1
       OR p_limit > 100
       OR p_unread_only IS NULL
    THEN
        RAISE EXCEPTION 'Invalid notification filter'
            USING ERRCODE = '22023';
    END IF;

    IF p_category IS NOT NULL
       AND p_category NOT IN (
           'correspondence',
           'delivery',
           'work_order',
           'eft',
           'task',
           'project',
           'finance',
           'approval',
           'emergency',
           'system'
       )
    THEN
        RAISE EXCEPTION 'Invalid notification category'
            USING ERRCODE = '22023';
    END IF;

    IF (p_before_created_at IS NULL)
       <> (p_before_id IS NULL)
    THEN
        RAISE EXCEPTION 'Invalid notification cursor'
            USING ERRCODE = '22023';
    END IF;

    IF p_before_created_at IS NOT NULL
       AND NOT pg_catalog.isfinite(p_before_created_at)
    THEN
        RAISE EXCEPTION 'Invalid notification cursor'
            USING ERRCODE = '22023';
    END IF;

    WITH page_rows AS (
        SELECT
            n.id,
            n.category,
            n.event_code,
            n.title,
            n.message,
            n.priority,
            n.source_module,
            n.source_record_id,
            n.created_at,
            n.read_at
        FROM private.notifications n
        WHERE n.recipient_user_id = v_user_id
          AND (
              NOT p_unread_only
              OR n.read_at IS NULL
          )
          AND (
              p_category IS NULL
              OR n.category = p_category
          )
          AND (
              p_before_created_at IS NULL
              OR (n.created_at, n.id)
                 < (p_before_created_at, p_before_id)
          )
        ORDER BY n.created_at DESC, n.id DESC
        LIMIT p_limit + 1
    ),
    numbered_rows AS (
        SELECT
            r.*,
            row_number() OVER (
                ORDER BY r.created_at DESC, r.id DESC
            ) AS row_num
        FROM page_rows r
    )
    SELECT jsonb_build_object(
        'items',
        COALESCE(
            jsonb_agg(
                to_jsonb(r) - 'row_num'
                ORDER BY r.created_at DESC, r.id DESC
            ) FILTER (WHERE r.row_num <= p_limit),
            '[]'::jsonb
        ),
        'has_more',
        count(*) > p_limit
    )
    INTO v_result
    FROM numbered_rows r;

    RETURN v_result;
END;
$function$;

ALTER FUNCTION public.list_my_notifications(p_limit integer, p_unread_only boolean, p_category text, p_before_created_at timestamp with time zone, p_before_id uuid) OWNER TO postgres;

REVOKE ALL ON FUNCTION public.list_my_notifications(p_limit integer, p_unread_only boolean, p_category text, p_before_created_at timestamp with time zone, p_before_id uuid) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.list_my_notifications(p_limit integer, p_unread_only boolean, p_category text, p_before_created_at timestamp with time zone, p_before_id uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.mark_all_my_notifications_read()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
    v_updated_count bigint;
    v_read_at timestamptz;
BEGIN
    v_user_id := private.require_notification_access();

    PERFORM pg_catalog.pg_advisory_xact_lock(15002001);

    v_user_id := private.require_notification_access();

    v_read_at := pg_catalog.clock_timestamp();

    UPDATE private.notifications n
    SET read_at = GREATEST(
        v_read_at,
        n.created_at
    )
    WHERE n.recipient_user_id = v_user_id
      AND n.read_at IS NULL;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    RETURN jsonb_build_object(
        'status',
        CASE
            WHEN v_updated_count > 0
            THEN 'updated'
            ELSE 'unchanged'
        END,
        'updated_count', v_updated_count
    );
END;
$function$;

ALTER FUNCTION public.mark_all_my_notifications_read() OWNER TO postgres;

REVOKE ALL ON FUNCTION public.mark_all_my_notifications_read() FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.mark_all_my_notifications_read() TO authenticated;

CREATE OR REPLACE FUNCTION public.mark_my_notification_read(p_notification_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
    v_read_at timestamptz;
BEGIN
    v_user_id := private.require_notification_access();

    IF p_notification_id IS NULL THEN
        RAISE EXCEPTION 'Invalid notification identifier'
            USING ERRCODE = '22023';
    END IF;

    PERFORM pg_catalog.pg_advisory_xact_lock(15002001);

    v_user_id := private.require_notification_access();

    SELECT n.read_at
    INTO v_read_at
    FROM private.notifications n
    WHERE n.id = p_notification_id
      AND n.recipient_user_id = v_user_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Notification unavailable'
            USING ERRCODE = 'P0002';
    END IF;

    IF v_read_at IS NOT NULL THEN
        RETURN jsonb_build_object(
            'status', 'unchanged',
            'id', p_notification_id,
            'read_at', v_read_at
        );
    END IF;

    UPDATE private.notifications n
    SET read_at = GREATEST(
        pg_catalog.clock_timestamp(),
        n.created_at
    )
    WHERE n.id = p_notification_id
      AND n.recipient_user_id = v_user_id
      AND n.read_at IS NULL
    RETURNING n.read_at INTO v_read_at;

    RETURN jsonb_build_object(
        'status', 'updated',
        'id', p_notification_id,
        'read_at', v_read_at
    );
END;
$function$;

ALTER FUNCTION public.mark_my_notification_read(p_notification_id uuid) OWNER TO postgres;

REVOKE ALL ON FUNCTION public.mark_my_notification_read(p_notification_id uuid) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.mark_my_notification_read(p_notification_id uuid) TO authenticated;

DO $validate$
DECLARE
    v_count integer;
BEGIN
    SELECT count(*) INTO v_count
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE (n.nspname = 'private' AND p.proname = 'require_notification_access')
       OR (n.nspname = 'public' AND p.proname IN (
          'get_my_notification_summary', 'list_my_notifications',
          'mark_my_notification_read', 'mark_all_my_notifications_read'));
    IF v_count <> 5 THEN RAISE EXCEPTION 'Unexpected notification function count'; END IF;
    IF EXISTS (
        SELECT 1 FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE ((n.nspname = 'private' AND p.proname = 'require_notification_access')
           OR (n.nspname = 'public' AND p.proname IN (
              'get_my_notification_summary', 'list_my_notifications',
              'mark_my_notification_read', 'mark_all_my_notifications_read')))
        AND (pg_catalog.pg_get_userbyid(p.proowner) <> 'postgres'
          OR NOT COALESCE(p.proconfig @> ARRAY['search_path=""']::text[], false)
          OR p.prosecdef <> (n.nspname = 'public')
          OR pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE') <> (n.nspname = 'public')
          OR pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
          OR pg_catalog.has_function_privilege('service_role', p.oid, 'EXECUTE')
          OR EXISTS (SELECT 1 FROM pg_catalog.aclexplode(COALESCE(p.proacl, pg_catalog.acldefault('f', p.proowner))) a
             WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'))
    ) THEN RAISE EXCEPTION 'Notification function security validation failed'; END IF;
END;
$validate$;

COMMIT;
