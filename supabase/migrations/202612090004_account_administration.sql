BEGIN;

-- Phase 4: ordinary-role administration only. Protected roles remain unchanged.
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
ALTER TABLE private.account_activity_log
  ADD COLUMN old_roles text[], ADD COLUMN new_roles text[],
  ADD CONSTRAINT account_activity_roles_check CHECK (
    (operation <> 'change_roles' AND old_roles IS NULL AND new_roles IS NULL)
    OR (operation = 'change_roles' AND old_roles IS NOT NULL AND new_roles IS NOT NULL
        AND cardinality(old_roles) > 0 AND cardinality(new_roles) > 0
        AND old_roles <> new_roles));

CREATE FUNCTION public.manage_account_roles(p_user_id uuid, p_expected_roles text[], p_new_roles text[])
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_actor uuid; v_old text[]; v_expected text[]; v_new text[]; v_status text;
  v_allowed constant text[] := ARRAY['management','technical_officer','administration','finance','operational_support','viewer'];
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  v_actor := auth.uid();
  IF v_actor IS NULL OR private.is_authorized_session() IS NOT TRUE
    OR private.is_access_eligible() IS NOT TRUE OR private.has_role('system_admin') IS NOT TRUE
    OR private.has_permission('accounts.manage') IS NOT TRUE THEN
    RAISE EXCEPTION 'Role management denied' USING ERRCODE='42501';
  END IF;
  IF p_user_id IS NULL OR p_user_id = v_actor THEN
    RAISE EXCEPTION 'Self role changes forbidden' USING ERRCODE='42501';
  END IF;
  IF p_new_roles IS NULL OR p_expected_roles IS NULL
     OR cardinality(p_new_roles) NOT BETWEEN 1 AND 6
     OR cardinality(p_expected_roles) NOT BETWEEN 1 AND 6
     OR array_ndims(p_new_roles) IS DISTINCT FROM 1 OR array_ndims(p_expected_roles) IS DISTINCT FROM 1
     OR array_position(p_new_roles,NULL) IS NOT NULL OR array_position(p_expected_roles,NULL) IS NOT NULL
     OR NOT (p_new_roles <@ v_allowed) OR NOT (p_expected_roles <@ v_allowed) THEN
    RAISE EXCEPTION 'Invalid or protected role selection' USING ERRCODE='22023';
  END IF;
  SELECT array_agg(DISTINCT x ORDER BY x) INTO v_new FROM unnest(p_new_roles) AS t(x);
  SELECT array_agg(DISTINCT x ORDER BY x) INTO v_expected FROM unnest(p_expected_roles) AS t(x);
  IF cardinality(v_new) <> cardinality(p_new_roles) OR cardinality(v_expected) <> cardinality(p_expected_roles) THEN
    RAISE EXCEPTION 'Duplicate roles' USING ERRCODE='22023';
  END IF;
  SELECT status INTO v_status FROM public.user_access_profiles WHERE user_id=p_user_id FOR UPDATE;
  IF v_status IS DISTINCT FROM 'active' THEN
    RAISE EXCEPTION 'Active target account required' USING ERRCODE='22023';
  END IF;
  SELECT array_agg(role_code ORDER BY role_code) INTO v_old FROM public.user_role_assignments WHERE user_id=p_user_id;
  IF v_old IS NULL OR NOT (v_old <@ v_allowed) THEN
    RAISE EXCEPTION 'Protected or invalid target roles' USING ERRCODE='42501';
  END IF;
  IF v_old IS DISTINCT FROM v_expected THEN RETURN jsonb_build_object('status','conflict'); END IF;
  IF v_old = v_new THEN RETURN jsonb_build_object('status','unchanged'); END IF;
  DELETE FROM public.user_role_assignments WHERE user_id=p_user_id AND NOT (role_code=ANY(v_new));
  INSERT INTO public.user_role_assignments(user_id,role_code)
    SELECT p_user_id,x FROM unnest(v_new) AS t(x) ON CONFLICT(user_id,role_code) DO NOTHING;
  UPDATE public.user_access_profiles SET updated_at=pg_catalog.clock_timestamp() WHERE user_id=p_user_id;
  UPDATE private.staff_onboarding_evidence SET activated_at=pg_catalog.clock_timestamp() WHERE user_id=p_user_id;
  DELETE FROM auth.sessions WHERE user_id=p_user_id;
  DELETE FROM private.form_drafts WHERE owner_user_id=p_user_id;
  INSERT INTO private.account_activity_log(actor_user_id,target_user_id,operation,old_roles,new_roles)
    VALUES(v_actor,p_user_id,'change_roles',v_old,v_new);
  RETURN jsonb_build_object('status','updated','roles',v_new);
END;
$fn$;

CREATE FUNCTION public.get_account_role_details(p_user_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_roles text[]; v_permissions jsonb; v_catalog jsonb;
BEGIN
  IF auth.uid() IS NULL OR private.is_authorized_session() IS NOT TRUE OR private.is_access_eligible() IS NOT TRUE
     OR private.has_role('system_admin') IS NOT TRUE OR private.has_permission('accounts.manage') IS NOT TRUE THEN
    RAISE EXCEPTION 'Role details denied' USING ERRCODE='42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.user_access_profiles WHERE user_id=p_user_id) THEN
    RAISE EXCEPTION 'Account not found' USING ERRCODE='22023';
  END IF;
  SELECT coalesce(array_agg(role_code ORDER BY role_code),ARRAY[]::text[]) INTO v_roles
    FROM public.user_role_assignments WHERE user_id=p_user_id;
  SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.code),'[]'::jsonb) INTO v_permissions FROM (
    SELECT DISTINCT p.code,p.module_code,p.action_code,p.description FROM public.access_permissions p
      JOIN public.role_permission_assignments r ON r.permission_code=p.code WHERE r.role_code=ANY(v_roles)
  ) q;
  SELECT coalesce(jsonb_agg(jsonb_build_object('code',code,'label',label,'description',description,
    'assignable',code NOT IN ('system_admin','unit_head')) ORDER BY code),'[]'::jsonb) INTO v_catalog FROM public.access_roles;
  RETURN jsonb_build_object('roles',v_roles,'permissions',v_permissions,'catalog',v_catalog,
    'editable',p_user_id<>auth.uid() AND cardinality(v_roles)>0 AND NOT(v_roles && ARRAY['system_admin','unit_head'])
       AND EXISTS(SELECT 1 FROM public.user_access_profiles WHERE user_id=p_user_id AND status='active'));
END;
$fn$;

CREATE FUNCTION public.list_account_activity(p_user_id uuid, p_limit integer DEFAULT 50)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
  IF auth.uid() IS NULL OR private.is_authorized_session() IS NOT TRUE OR private.is_access_eligible() IS NOT TRUE
     OR private.has_role('system_admin') IS NOT TRUE OR private.has_permission('audit.view') IS NOT TRUE THEN
    RAISE EXCEPTION 'Account audit denied' USING ERRCODE='42501';
  END IF;
  IF p_user_id IS NULL OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'Invalid audit parameters' USING ERRCODE='22023';
  END IF;
  RETURN (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb)
    FROM (SELECT id,actor_user_id,target_user_id,operation,created_at,old_status,new_status,old_roles,new_roles
    FROM private.account_activity_log WHERE target_user_id=p_user_id ORDER BY created_at DESC,id DESC LIMIT p_limit) q);
END;
$fn$;

REVOKE ALL ON FUNCTION public.manage_account_roles(uuid,text[],text[]) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.get_account_role_details(uuid) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.list_account_activity(uuid,integer) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.manage_account_roles(uuid,text[],text[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_account_role_details(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_account_activity(uuid,integer) TO authenticated;

DO $check$
DECLARE f text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.user_access_profiles p JOIN public.user_role_assignments r USING(user_id)
    WHERE p.status='active' AND r.role_code='system_admin') THEN RAISE EXCEPTION 'No active administrator'; END IF;
  FOREACH f IN ARRAY ARRAY['public.manage_account_roles(uuid,text[],text[])','public.get_account_role_details(uuid)','public.list_account_activity(uuid,integer)'] LOOP
    IF NOT has_function_privilege('authenticated',f,'EXECUTE') OR has_function_privilege('anon',f,'EXECUTE')
      OR has_function_privilege('service_role',f,'EXECUTE') THEN RAISE EXCEPTION 'Unexpected RPC grants: %',f; END IF;
  END LOOP;
END;
$check$;
COMMIT;
