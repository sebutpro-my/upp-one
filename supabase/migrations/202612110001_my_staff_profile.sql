-- UPP ONE | Module 1.6B | Secure own-profile read RPC
-- Mirrors the installation SQL for public.get_my_staff_profile().
BEGIN;

CREATE FUNCTION public.get_my_staff_profile()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid;
    v_result jsonb;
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
        RAISE EXCEPTION 'Profile access denied'
            USING ERRCODE = '42501';
    END IF;

    SELECT jsonb_build_object(
        'user_id', a.user_id,
        'status', a.status,
        'login_email', u.email,
        'has_profile', s.user_id IS NOT NULL,
        'full_name', s.full_name,
        'display_name', s.display_name,
        'position_code', s.position_code,
        'position_label', p.label,
        'position_grade', s.position_grade,
        'official_email', s.official_email,
        'phone_number', s.phone_number,
        'supervisor_name', supervisor.full_name,
        'updated_at', s.updated_at,
        'roles', coalesce(
            (SELECT jsonb_agg(r.role_code ORDER BY r.role_code)
             FROM public.user_role_assignments r
             WHERE r.user_id = v_user_id),
            '[]'::jsonb
        ),
        'supervision_areas', coalesce(
            (SELECT jsonb_agg(sa.area_name ORDER BY sa.area_name)
             FROM public.staff_supervision_areas sa
             WHERE sa.user_id = v_user_id),
            '[]'::jsonb
        )
    )
    INTO v_result
    FROM public.user_access_profiles a
    JOIN auth.users u ON u.id = a.user_id
    LEFT JOIN public.staff_profiles s ON s.user_id = a.user_id
    LEFT JOIN public.organization_positions p ON p.code = s.position_code
    LEFT JOIN public.staff_profiles supervisor
      ON supervisor.user_id = s.supervisor_user_id
    WHERE a.user_id = v_user_id
      AND a.status = 'active';

    IF v_result IS NULL THEN
        RAISE EXCEPTION 'Profile access denied'
            USING ERRCODE = '42501';
    END IF;

    RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_staff_profile()
FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.get_my_staff_profile()
TO authenticated;

DO $verify$
BEGIN
    IF has_function_privilege('anon', 'public.get_my_staff_profile()', 'EXECUTE')
       OR has_function_privilege('service_role', 'public.get_my_staff_profile()', 'EXECUTE')
       OR NOT has_function_privilege('authenticated', 'public.get_my_staff_profile()', 'EXECUTE')
    THEN
        RAISE EXCEPTION 'Unexpected profile RPC privileges';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.access_permissions WHERE code = 'dashboard.view'
    ) THEN
        RAISE EXCEPTION 'Dashboard permission unavailable';
    END IF;
END;
$verify$;

COMMIT;
