BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

CREATE FUNCTION public.update_my_staff_profile(
    p_data jsonb,
    p_expected_updated_at timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
    v_profile public.staff_profiles%ROWTYPE;
    v_display_name text;
    v_phone_number text;
    v_updated_at timestamptz;
BEGIN
    PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);

    v_user_id := auth.uid();
    IF v_user_id IS NULL
       OR private.is_authorized_session() IS NOT TRUE
       OR private.is_access_eligible() IS NOT TRUE
       OR private.has_permission('dashboard.view') IS NOT TRUE
    THEN
        RAISE EXCEPTION 'Profile access denied' USING ERRCODE = '42501';
    END IF;

    IF p_data IS NULL
       OR jsonb_typeof(p_data) <> 'object'
       OR p_data = '{}'::jsonb
       OR octet_length(p_data::text) > 2048
       OR p_expected_updated_at IS NULL
       OR NOT isfinite(p_expected_updated_at)
    THEN
        RAISE EXCEPTION 'Invalid profile request' USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1 FROM jsonb_object_keys(p_data) AS k(key)
        WHERE k.key NOT IN ('display_name', 'phone_number')
    ) THEN
        RAISE EXCEPTION 'Unsupported profile field' USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1 FROM jsonb_each(p_data) AS e(key, value)
        WHERE jsonb_typeof(e.value) NOT IN ('string', 'null')
    ) THEN
        RAISE EXCEPTION 'Invalid profile field type' USING ERRCODE = '22023';
    END IF;

    SELECT s.* INTO v_profile
    FROM public.staff_profiles s
    WHERE s.user_id = v_user_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff profile not found' USING ERRCODE = 'P0002';
    END IF;

    v_display_name := v_profile.display_name;
    v_phone_number := v_profile.phone_number;

    IF p_data ? 'display_name' THEN
        v_display_name := NULLIF(btrim(p_data ->> 'display_name'), '');
    END IF;
    IF p_data ? 'phone_number' THEN
        v_phone_number := NULLIF(btrim(p_data ->> 'phone_number'), '');
    END IF;

    IF v_display_name IS NOT NULL AND (
        char_length(v_display_name) > 100
        OR v_display_name !~ '[^[:space:]]'
        OR v_display_name ~ '[[:cntrl:]]'
    ) THEN
        RAISE EXCEPTION 'Invalid display name' USING ERRCODE = '22023';
    END IF;

    IF v_phone_number IS NOT NULL AND (
        char_length(v_phone_number) > 30
        OR v_phone_number !~ '^[+]?[0-9][0-9 ()-]*$'
    ) THEN
        RAISE EXCEPTION 'Invalid phone number' USING ERRCODE = '22023';
    END IF;

    IF v_profile.updated_at IS DISTINCT FROM p_expected_updated_at THEN
        RETURN jsonb_build_object('status', 'conflict', 'updated_at', v_profile.updated_at);
    END IF;

    IF v_display_name IS NOT DISTINCT FROM v_profile.display_name
       AND v_phone_number IS NOT DISTINCT FROM v_profile.phone_number
    THEN
        RETURN jsonb_build_object('status', 'unchanged', 'updated_at', v_profile.updated_at);
    END IF;

    v_updated_at := greatest(clock_timestamp(), v_profile.updated_at + interval '1 microsecond');

    UPDATE public.staff_profiles
    SET display_name = v_display_name,
        phone_number = v_phone_number,
        updated_at = v_updated_at
    WHERE user_id = v_user_id;

    INSERT INTO private.account_activity_log (actor_user_id, target_user_id, operation)
    VALUES (v_user_id, v_user_id, 'update_self_profile');

    RETURN jsonb_build_object('status', 'updated', 'updated_at', v_updated_at);
END;
$function$;

REVOKE ALL ON FUNCTION public.update_my_staff_profile(jsonb, timestamptz)
FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.update_my_staff_profile(jsonb, timestamptz)
TO authenticated;

DO $verify$
BEGIN
    IF has_function_privilege('anon', 'public.update_my_staff_profile(jsonb,timestamptz)', 'EXECUTE')
       OR has_function_privilege('service_role', 'public.update_my_staff_profile(jsonb,timestamptz)', 'EXECUTE')
       OR NOT has_function_privilege('authenticated', 'public.update_my_staff_profile(jsonb,timestamptz)', 'EXECUTE')
    THEN
        RAISE EXCEPTION 'Unexpected self-update RPC privileges';
    END IF;

    IF has_table_privilege('authenticated', 'public.staff_profiles', 'UPDATE')
       OR has_table_privilege('anon', 'public.staff_profiles', 'UPDATE')
    THEN
        RAISE EXCEPTION 'Unexpected direct profile update access';
    END IF;
END;
$verify$;

COMMIT;
