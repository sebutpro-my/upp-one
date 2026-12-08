BEGIN;
-- Read-only staff directory. Existing table grants and RLS remain unchanged.
CREATE FUNCTION public.list_staff_directory()
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
  v_manage boolean;
BEGIN
  IF auth.uid() IS NULL
     OR private.is_authorized_session() IS NOT TRUE
     OR private.is_access_eligible() IS NOT TRUE
     OR private.has_permission('accounts.view') IS NOT TRUE THEN
    RAISE EXCEPTION 'Access denied' USING ERRCODE = '42501';
  END IF;
  v_manage := private.has_permission('accounts.manage') IS TRUE;
  RETURN COALESCE((
    SELECT pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'user_id', a.user_id,
        'status', a.status,
        'full_name', s.full_name,
        'position_code', s.position_code,
        'position_label', p.label,
        'has_profile', s.user_id IS NOT NULL
      ) || CASE WHEN v_manage THEN pg_catalog.jsonb_build_object(
        'display_name', s.display_name,
        'position_grade', s.position_grade,
        'official_email', s.official_email,
        'phone_number', s.phone_number,
        'supervisor_user_id', s.supervisor_user_id
      ) ELSE '{}'::jsonb END
      ORDER BY s.full_name NULLS LAST, a.user_id
    )
    FROM public.user_access_profiles a
    LEFT JOIN public.staff_profiles s ON s.user_id = a.user_id
    LEFT JOIN public.organization_positions p ON p.code = s.position_code
  ), '[]'::jsonb);
END;
$$;
REVOKE ALL ON FUNCTION public.list_staff_directory() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.list_staff_directory() TO authenticated;
COMMIT;
