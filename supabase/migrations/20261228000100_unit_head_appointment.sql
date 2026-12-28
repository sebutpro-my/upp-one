-- UPP ONE V1.0 | D2 | Controlled appointment of one protected unit_head.
-- Additive; no account changes on installation. Gate starts CLOSED.
BEGIN;
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

-- Reject unexpected drift before replacing the existing audit reader.
DO $preflight$
BEGIN
 IF (SELECT md5(replace(prosrc, E'\r\n', E'\n')) FROM pg_catalog.pg_proc
     WHERE oid=to_regprocedure('public.list_account_activity(uuid,integer)'))
     IS DISTINCT FROM 'd725435b67a30d99d49a6788bf892482' THEN
   RAISE EXCEPTION 'Account activity reader differs from reviewed source; stop for review';
 END IF;
END;
$preflight$;

-- Prevent two holders, including inactive accounts. Existing duplicates fail migration.
CREATE UNIQUE INDEX upp_one_single_unit_head
 ON public.user_role_assignments(role_code) WHERE role_code = 'unit_head';

CREATE TABLE private.unit_head_appointment_gate (
  singleton boolean PRIMARY KEY CHECK (singleton),
  enabled boolean NOT NULL DEFAULT false
);
INSERT INTO private.unit_head_appointment_gate(singleton,enabled) VALUES(true,false);
ALTER TABLE private.unit_head_appointment_gate ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.unit_head_appointment_gate FROM PUBLIC,anon,authenticated,service_role;

ALTER TABLE private.account_activity_log
 ADD COLUMN appointment_id uuid,
 ADD COLUMN appointment_reference text,
 ADD CONSTRAINT account_activity_appointment_check CHECK (
   (appointment_id IS NULL AND appointment_reference IS NULL)
   OR (appointment_id IS NOT NULL AND appointment_reference IS NOT NULL
       AND operation = 'change_roles'
       AND char_length(appointment_reference) BETWEEN 3 AND 200
       AND appointment_reference ~ '[^[:space:]]'
       AND appointment_reference = btrim(appointment_reference)
       AND (old_roles = ARRAY['unit_head']::text[] OR new_roles = ARRAY['unit_head']::text[]))
 );

CREATE FUNCTION public.preview_unit_head_appointment(p_target_user_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
 actor uuid := auth.uid(); holder uuid; holder_name text; holder_status text;
 holder_roles text[]; target_name text; target_eligible boolean; gate_enabled boolean;
BEGIN
 IF actor IS NULL OR private.is_authorized_session() IS NOT TRUE
 OR private.is_access_eligible() IS NOT TRUE
 OR private.has_role('system_admin') IS NOT TRUE
 OR private.has_permission('accounts.manage') IS NOT TRUE THEN
   RAISE EXCEPTION 'Appointment access denied' USING ERRCODE='42501';
 END IF;
 IF p_target_user_id IS NULL OR p_target_user_id = actor THEN
   RAISE EXCEPTION 'Invalid appointment target' USING ERRCODE='42501';
 END IF;
 SELECT r.user_id,p.status,s.full_name INTO holder,holder_status,holder_name
 FROM public.user_role_assignments r
 JOIN public.user_access_profiles p ON p.user_id=r.user_id
 LEFT JOIN public.staff_profiles s ON s.user_id=r.user_id
 WHERE r.role_code='unit_head';
 IF holder IS NOT NULL THEN
   SELECT array_agg(role_code ORDER BY role_code) INTO holder_roles
   FROM public.user_role_assignments WHERE user_id=holder;
 END IF;
 SELECT s.full_name INTO target_name FROM public.staff_profiles s WHERE s.user_id=p_target_user_id;
 SELECT EXISTS(
   SELECT 1 FROM public.user_access_profiles p
   JOIN public.staff_profiles s ON s.user_id=p.user_id
   JOIN public.organization_positions op ON op.code=s.position_code
   JOIN auth.users u ON u.id=p.user_id
   JOIN private.staff_onboarding_evidence e ON e.user_id=p.user_id
   WHERE p.user_id=p_target_user_id AND p.status='active'
     AND s.position_code='ppp' AND op.is_active IS TRUE
     AND u.email_confirmed_at IS NOT NULL AND NULLIF(btrim(u.email),'') IS NOT NULL
     AND NULLIF(btrim(u.encrypted_password),'') IS NOT NULL
     AND e.activated_at IS NOT NULL
     AND (SELECT array_agg(r.role_code ORDER BY r.role_code)
          FROM public.user_role_assignments r WHERE r.user_id=p.user_id)=ARRAY['management']::text[]
     AND NOT EXISTS (SELECT 1 FROM private.staff_registration_requests q
                     WHERE q.target_user_id=p.user_id AND q.status<>'completed')
 ) INTO target_eligible;
 SELECT enabled INTO gate_enabled FROM private.unit_head_appointment_gate WHERE singleton;
 RETURN jsonb_build_object(
   'enabled',coalesce(gate_enabled,false),'target_user_id',p_target_user_id,
   'target_name',target_name,'eligible',target_eligible AND holder IS DISTINCT FROM p_target_user_id
    AND (holder IS NULL OR (holder <> actor AND holder_roles=ARRAY['unit_head']::text[]
       AND holder_status IN ('active','inactive','suspended'))),
   'current_holder_id',holder,'current_holder_name',holder_name,'current_holder_status',holder_status);
END;
$fn$;

CREATE FUNCTION public.appoint_unit_head(
 p_target_user_id uuid, p_expected_holder_id uuid, p_approval_reference text
) RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
 actor uuid := auth.uid(); snapshot jsonb; holder uuid; former_status text;
 ref text := btrim(p_approval_reference); event_id uuid := gen_random_uuid(); cutoff timestamptz;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 -- Re-authorizes actor and recomputes current eligibility after acquiring shared lock.
 snapshot := public.preview_unit_head_appointment(p_target_user_id);
 IF snapshot->>'enabled' IS DISTINCT FROM 'true' THEN
   RAISE EXCEPTION 'Appointment gate closed' USING ERRCODE='42501';
 END IF;
 IF ref IS NULL OR char_length(ref) NOT BETWEEN 3 AND 200 OR ref !~ '[^[:space:]]' THEN
   RAISE EXCEPTION 'Approval reference required' USING ERRCODE='22023';
 END IF;
 holder := (snapshot->>'current_holder_id')::uuid;
 IF holder IS DISTINCT FROM p_expected_holder_id THEN
   RETURN jsonb_build_object('status','conflict');
 END IF;
 IF snapshot->>'eligible' IS DISTINCT FROM 'true' THEN
   RAISE EXCEPTION 'Appointment candidate or former holder ineligible' USING ERRCODE='42501';
 END IF;
 -- Existing account mutations use the same lock. Lock affected profile rows as well.
 PERFORM 1 FROM public.user_access_profiles WHERE user_id IN (p_target_user_id,holder) ORDER BY user_id FOR UPDATE;
 cutoff := pg_catalog.clock_timestamp();
 IF holder IS NOT NULL THEN
   SELECT status INTO former_status FROM public.user_access_profiles WHERE user_id=holder;
   DELETE FROM public.user_role_assignments WHERE user_id=holder AND role_code='unit_head';
   INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(holder,'viewer');
   UPDATE public.user_access_profiles SET status='inactive',updated_at=cutoff WHERE user_id=holder;
   INSERT INTO private.account_activity_log(actor_user_id,target_user_id,operation,old_roles,new_roles,appointment_id,appointment_reference)
   VALUES(actor,holder,'change_roles',ARRAY['unit_head']::text[],ARRAY['viewer']::text[],event_id,ref);
   IF former_status <> 'inactive' THEN
     INSERT INTO private.account_activity_log(actor_user_id,target_user_id,operation,old_status,new_status)
     VALUES(actor,holder,'deactivate',former_status,'inactive');
   END IF;
 END IF;
 DELETE FROM public.user_role_assignments WHERE user_id=p_target_user_id AND role_code='management';
 INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(p_target_user_id,'unit_head');
 UPDATE public.user_access_profiles SET updated_at=cutoff WHERE user_id=p_target_user_id;
 INSERT INTO private.account_activity_log(actor_user_id,target_user_id,operation,old_roles,new_roles,appointment_id,appointment_reference)
 VALUES(actor,p_target_user_id,'change_roles',ARRAY['management']::text[],ARRAY['unit_head']::text[],event_id,ref);
 UPDATE private.staff_onboarding_evidence SET activated_at=cutoff WHERE user_id IN (p_target_user_id,holder);
 DELETE FROM auth.sessions WHERE user_id IN (p_target_user_id,holder);
 DELETE FROM private.form_drafts WHERE owner_user_id IN (p_target_user_id,holder);
 RETURN jsonb_build_object('status','updated','appointment_id',event_id);
END;
$fn$;

-- Preserve existing account audit authorization and expose only the added reference.
CREATE OR REPLACE FUNCTION public.list_account_activity(p_user_id uuid, p_limit integer DEFAULT 50)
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
    FROM (SELECT id,actor_user_id,target_user_id,operation,created_at,old_status,new_status,old_roles,new_roles,
    appointment_id,appointment_reference
    FROM private.account_activity_log WHERE target_user_id=p_user_id ORDER BY created_at DESC,id DESC LIMIT p_limit) q);
END;
$fn$;

REVOKE ALL ON FUNCTION public.preview_unit_head_appointment(uuid) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.appoint_unit_head(uuid,uuid,text) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.list_account_activity(uuid,integer) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.preview_unit_head_appointment(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.appoint_unit_head(uuid,uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_account_activity(uuid,integer) TO authenticated;

DO $check$
DECLARE f text;
BEGIN
 IF (SELECT enabled FROM private.unit_head_appointment_gate WHERE singleton) IS DISTINCT FROM false THEN
   RAISE EXCEPTION 'Appointment gate must be closed';
 END IF;
 FOREACH f IN ARRAY ARRAY['public.preview_unit_head_appointment(uuid)','public.appoint_unit_head(uuid,uuid,text)','public.list_account_activity(uuid,integer)'] LOOP
   IF NOT has_function_privilege('authenticated',f,'EXECUTE')
      OR has_function_privilege('anon',f,'EXECUTE')
      OR has_function_privilege('service_role',f,'EXECUTE')
      OR has_function_privilege('authenticated',f,'EXECUTE WITH GRANT OPTION') THEN
     RAISE EXCEPTION 'Unexpected appointment RPC grants: %',f;
   END IF;
 END LOOP;
END;
$check$;
COMMIT;
