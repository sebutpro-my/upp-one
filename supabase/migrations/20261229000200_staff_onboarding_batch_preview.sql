-- F2E: read-only preview; registration still uses existing R2 reservation/claim.
BEGIN;
CREATE FUNCTION public.preview_staff_onboarding_batch(
  p_actor_user_id uuid, p_actor_session_id uuid, p_roster jsonb
) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  result jsonb;
BEGIN
  PERFORM private.require_registration_actor(p_actor_user_id,p_actor_session_id);
  IF p_roster IS NULL OR pg_catalog.jsonb_typeof(p_roster) <> 'array' THEN
    RAISE EXCEPTION 'Invalid roster' USING ERRCODE='22023';
  END IF;
  IF pg_catalog.jsonb_array_length(p_roster) NOT BETWEEN 1 AND 16
     OR pg_catalog.octet_length(p_roster::text)>32768 THEN
    RAISE EXCEPTION 'Invalid roster' USING ERRCODE='22023';
  END IF;
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
    'request_id',x.request_id,
    'status',CASE
      WHEN x.request_id IS NULL OR x.login_email IS NULL
        OR x.full_name IS NULL OR x.position_code IS NULL OR x.role_code IS NULL
        OR NOT EXISTS (SELECT 1 FROM public.organization_positions p
                        WHERE p.code=x.position_code AND p.is_active)
        OR NOT EXISTS (SELECT 1 FROM public.access_roles r WHERE r.code=x.role_code)
        OR CASE x.position_code
          WHEN 'ppp' THEN 'management' WHEN 'pj' THEN 'technical_officer'
          WHEN 'pt' THEN 'administration' WHEN 'ps' THEN 'operational_support'
          WHEN 'pk' THEN 'finance' ELSE '' END <> x.role_code THEN 'blocked'
      WHEN q.request_id IS NOT NULL THEN CASE
        WHEN q.actor_user_id<>p_actor_user_id OR q.login_email<>x.login_email
          OR q.role_code<>x.role_code OR q.profile_data<>pg_catalog.jsonb_build_object(
            'full_name',x.full_name,'position_code',x.position_code) THEN 'blocked'
        WHEN q.status='completed' THEN 'completed'
        WHEN q.status='reserved' AND q.claim_id IS NULL AND NOT EXISTS (
          SELECT 1 FROM auth.users u WHERE lower(btrim(u.email))=x.login_email
        ) THEN 'reserved'
        ELSE 'blocked' END
      WHEN EXISTS (SELECT 1 FROM private.staff_registration_requests t
                   WHERE t.login_email=x.login_email)
        OR EXISTS (SELECT 1 FROM auth.users u WHERE lower(btrim(u.email))=x.login_email)
        THEN 'blocked'
      ELSE 'ready' END))
  INTO result
  FROM pg_catalog.jsonb_to_recordset(p_roster) AS x(
    request_id uuid, login_email text, full_name text, position_code text, role_code text)
  LEFT JOIN private.staff_registration_requests q ON q.request_id=x.request_id;
  RETURN result;
END;
$function$;
REVOKE ALL ON FUNCTION public.preview_staff_onboarding_batch(uuid,uuid,jsonb)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.preview_staff_onboarding_batch(uuid,uuid,jsonb) TO service_role;
COMMIT;
