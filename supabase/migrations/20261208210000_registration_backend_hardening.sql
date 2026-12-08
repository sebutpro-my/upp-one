-- UPP ONE | 1.5B-2B-8C-6G-2
-- Permanent registration backend hardening
BEGIN;
DO $check$
BEGIN
 IF to_regclass('private.staff_registration_requests') IS NULL
 OR to_regprocedure('public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)') IS NULL
 OR to_regprocedure('public.manage_account_status(uuid,text)') IS NULL
 OR to_regprocedure('public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)') IS NULL
 OR to_regprocedure('public.reserve_staff_registration(uuid,text,text,jsonb)') IS NULL
 OR to_regprocedure('public.authorize_account_operation(text)') IS NULL
 OR to_regprocedure('private.is_authorized_session()') IS NULL
 OR to_regprocedure('private.has_live_session()') IS NULL THEN
   RAISE EXCEPTION 'Required backend objects missing';
 END IF;
 IF to_regclass('private.staff_onboarding_evidence') IS NOT NULL
 OR to_regprocedure('private.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)') IS NOT NULL
 OR to_regprocedure('private.manage_account_status(uuid,text)') IS NOT NULL
 OR to_regprocedure('public.record_staff_onboarding()') IS NOT NULL
 OR to_regprocedure('public.get_staff_registration_state(uuid,uuid,uuid)') IS NOT NULL
 OR to_regprocedure('private.require_registration_actor(uuid,uuid)') IS NOT NULL
 OR to_regprocedure('private.registration_target_matches(uuid,uuid,uuid,text,timestamptz)') IS NOT NULL THEN
   RAISE EXCEPTION 'Backend hardening objects already exist';
 END IF;
 IF EXISTS (SELECT 1 FROM private.staff_registration_requests)
 OR EXISTS (SELECT 1 FROM public.staff_profiles)
 OR EXISTS (SELECT 1 FROM public.staff_supervision_areas)
 OR EXISTS (SELECT 1 FROM private.account_activity_log)
 OR (SELECT count(*) FROM public.user_access_profiles) <> 1
 OR (SELECT count(*) FROM public.user_access_profiles WHERE status='active') <> 1
 OR (SELECT count(*) FROM public.user_role_assignments) <> 2
 OR NOT EXISTS (SELECT 1 FROM public.user_access_profiles ap JOIN public.user_role_assignments ra ON ra.user_id=ap.user_id WHERE ap.status='active' AND ra.role_code='system_admin') THEN
   RAISE EXCEPTION 'Unexpected account baseline';
 END IF;
 IF EXISTS (SELECT 1 FROM auth.users WHERE id::text LIKE '15700000-0000-4000-8000-%' OR email LIKE 'upp-hardening-%@example.invalid')
 OR EXISTS (SELECT 1 FROM auth.sessions WHERE id::text LIKE '15700000-0000-4000-9000-%' OR user_id::text LIKE '15700000-0000-4000-8000-%') THEN
   RAISE EXCEPTION 'Temporary test records still exist';
 END IF;
END;
$check$;

ALTER FUNCTION public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb) SET SCHEMA private;
REVOKE ALL PRIVILEGES ON FUNCTION private.provision_staff_account(uuid,uuid,uuid,text,text,jsonb) FROM PUBLIC, anon, authenticated, service_role;
ALTER FUNCTION public.manage_account_status(uuid,text) SET SCHEMA private;
REVOKE ALL PRIVILEGES ON FUNCTION private.manage_account_status(uuid,text) FROM PUBLIC, anon, authenticated, service_role;

ALTER TABLE private.staff_registration_requests ADD CONSTRAINT registration_whitespace_check CHECK (
 COALESCE(profile_data ->> 'full_name' ~ '[^[:space:]]', false)
 AND (NULLIF(btrim(profile_data ->> 'display_name'),'') IS NULL OR profile_data ->> 'display_name' ~ '[^[:space:]]')
 AND (NULLIF(btrim(profile_data ->> 'position_grade'),'') IS NULL OR profile_data ->> 'position_grade' ~ '[^[:space:]]')
);
CREATE TABLE private.staff_onboarding_evidence (
 user_id uuid PRIMARY KEY REFERENCES public.user_access_profiles(user_id) ON DELETE CASCADE,
 password_verified_at timestamptz NOT NULL,
 activated_at timestamptz,
 CONSTRAINT onboarding_activation_time_check CHECK (activated_at IS NULL OR activated_at >= password_verified_at)
);
ALTER TABLE private.staff_onboarding_evidence ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE private.staff_onboarding_evidence FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION private.require_registration_actor(p_actor_user_id uuid,p_actor_session_id uuid)
RETURNS void LANGUAGE plpgsql VOLATILE SECURITY INVOKER SET search_path = '' AS $function$
BEGIN
 IF p_actor_user_id IS NULL OR p_actor_session_id IS NULL OR NOT EXISTS (
 SELECT 1 FROM auth.sessions s WHERE s.id=p_actor_session_id AND s.user_id=p_actor_user_id AND (s.not_after IS NULL OR s.not_after>clock_timestamp())
 ) THEN RAISE EXCEPTION 'Invalid administrator session' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.user_access_profiles ap JOIN public.user_role_assignments ra ON ra.user_id=ap.user_id JOIN public.role_permission_assignments rp ON rp.role_code=ra.role_code WHERE ap.user_id=p_actor_user_id AND ap.status='active' AND rp.permission_code='accounts.create') THEN
 RAISE EXCEPTION 'Registration access denied' USING ERRCODE='42501'; END IF;
END;
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION private.require_registration_actor(uuid,uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION private.registration_target_matches(p_request_id uuid,p_claim_id uuid,p_target_user_id uuid,p_login_email text,p_claimed_at timestamptz)
RETURNS boolean LANGUAGE sql STABLE SECURITY INVOKER SET search_path = '' AS $function$
 SELECT EXISTS (SELECT 1 FROM auth.users u WHERE u.id=p_target_user_id AND lower(btrim(u.email))=p_login_email AND u.invited_at IS NOT NULL AND u.created_at>=p_claimed_at AND u.raw_app_meta_data->>'upp_one_registration_request_id'=p_request_id::text AND u.raw_app_meta_data->>'upp_one_registration_claim_id'=p_claim_id::text);
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION private.registration_target_matches(uuid,uuid,uuid,text,timestamptz) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.get_staff_registration_state(p_actor_user_id uuid,p_actor_session_id uuid,p_request_id uuid)
RETURNS jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE v_request private.staff_registration_requests%ROWTYPE;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 PERFORM private.require_registration_actor(p_actor_user_id,p_actor_session_id);
 SELECT * INTO v_request FROM private.staff_registration_requests WHERE request_id=p_request_id AND actor_user_id=p_actor_user_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Registration request unavailable' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('request_id',v_request.request_id,'status',v_request.status,'claim_id',v_request.claim_id,'target_user_id',v_request.target_user_id,'claimed_at',v_request.claimed_at,'completed_at',v_request.completed_at);
END;
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION public.get_staff_registration_state(uuid,uuid,uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_staff_registration_state(uuid,uuid,uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.advance_staff_registration(p_actor_user_id uuid,p_actor_session_id uuid,p_request_id uuid,p_claim_id uuid,p_operation text,p_target_user_id uuid)
RETURNS text LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE v_request private.staff_registration_requests%ROWTYPE; v_provisioned boolean;
BEGIN
 IF p_actor_user_id IS NULL OR p_actor_session_id IS NULL OR p_request_id IS NULL OR p_claim_id IS NULL OR p_operation IS NULL OR p_operation NOT IN ('claim','bind_auth','complete','mark_recovery') THEN
 RAISE EXCEPTION 'Invalid registration operation' USING ERRCODE='22023'; END IF;
 IF (p_operation='bind_auth' AND p_target_user_id IS NULL) OR (p_operation<>'bind_auth' AND p_target_user_id IS NOT NULL) THEN
 RAISE EXCEPTION 'Invalid target input' USING ERRCODE='22023'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 PERFORM private.require_registration_actor(p_actor_user_id,p_actor_session_id);
 SELECT * INTO v_request FROM private.staff_registration_requests WHERE request_id=p_request_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Registration request not found' USING ERRCODE='P0002'; END IF;
 IF v_request.actor_user_id<>p_actor_user_id THEN RAISE EXCEPTION 'Request ownership denied' USING ERRCODE='42501'; END IF;
 IF p_operation='claim' THEN
   IF v_request.status='completed' THEN RETURN 'completed'; END IF;
   IF v_request.status<>'reserved' THEN RETURN 'already_claimed'; END IF;
   IF EXISTS (SELECT 1 FROM auth.users u WHERE lower(btrim(u.email))=v_request.login_email) THEN RAISE EXCEPTION 'Authentication account already exists' USING ERRCODE='23505'; END IF;
   IF NOT EXISTS (SELECT 1 FROM public.organization_positions WHERE code=btrim(v_request.profile_data->>'position_code') AND is_active IS TRUE) THEN RAISE EXCEPTION 'Organization position unavailable' USING ERRCODE='22023'; END IF;
   UPDATE private.staff_registration_requests SET status='processing',claim_id=p_claim_id,claimed_at=clock_timestamp(),updated_at=clock_timestamp() WHERE request_id=p_request_id;
   RETURN 'claimed';
 END IF;
 IF v_request.claim_id IS DISTINCT FROM p_claim_id THEN RAISE EXCEPTION 'Registration claim denied' USING ERRCODE='42501'; END IF;
 IF v_request.status='completed' THEN
   IF p_operation='complete' THEN RETURN 'completed'; END IF;
   RAISE EXCEPTION 'Completed request cannot be modified' USING ERRCODE='22023';
 END IF;
 IF p_operation='bind_auth' THEN
   IF v_request.status='auth_created' AND v_request.target_user_id=p_target_user_id THEN RETURN 'auth_created'; END IF;
   IF v_request.status<>'processing' THEN RAISE EXCEPTION 'Invalid authentication binding state' USING ERRCODE='22023'; END IF;
   IF p_target_user_id=p_actor_user_id THEN RAISE EXCEPTION 'Self binding denied' USING ERRCODE='42501'; END IF;
   IF private.registration_target_matches(p_request_id,p_claim_id,p_target_user_id,v_request.login_email,v_request.claimed_at) IS NOT TRUE THEN RAISE EXCEPTION 'Authentication ownership mismatch' USING ERRCODE='22023'; END IF;
   IF EXISTS (SELECT 1 FROM public.user_access_profiles WHERE user_id=p_target_user_id) THEN RAISE EXCEPTION 'Account already provisioned' USING ERRCODE='23505'; END IF;
   UPDATE private.staff_registration_requests SET target_user_id=p_target_user_id,status='auth_created',updated_at=clock_timestamp() WHERE request_id=p_request_id;
   RETURN 'auth_created';
 END IF;
 IF p_operation='complete' THEN
   IF v_request.status NOT IN ('auth_created','recovery_required') OR v_request.target_user_id IS NULL THEN RAISE EXCEPTION 'Authentication binding required' USING ERRCODE='22023'; END IF;
   IF private.registration_target_matches(p_request_id,p_claim_id,v_request.target_user_id,v_request.login_email,v_request.claimed_at) IS NOT TRUE THEN RAISE EXCEPTION 'Authentication ownership mismatch' USING ERRCODE='22023'; END IF;
   SELECT private.provision_staff_account(p_actor_user_id,p_actor_session_id,v_request.target_user_id,v_request.login_email,v_request.role_code,v_request.profile_data) INTO v_provisioned;
   IF v_provisioned IS NOT TRUE THEN RAISE EXCEPTION 'Account provisioning failed'; END IF;
   UPDATE private.staff_registration_requests SET status='completed',completed_at=clock_timestamp(),updated_at=clock_timestamp() WHERE request_id=p_request_id;
   RETURN 'completed';
 END IF;
 IF p_operation='mark_recovery' THEN
   IF v_request.status='recovery_required' THEN RETURN 'recovery_required'; END IF;
   IF v_request.status NOT IN ('processing','auth_created') THEN RAISE EXCEPTION 'Invalid recovery state' USING ERRCODE='22023'; END IF;
   UPDATE private.staff_registration_requests SET status='recovery_required',updated_at=clock_timestamp() WHERE request_id=p_request_id;
   RETURN 'recovery_required';
 END IF;
 RAISE EXCEPTION 'Unsupported operation' USING ERRCODE='22023';
END;
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid) TO service_role;

CREATE FUNCTION public.record_staff_onboarding()
RETURNS boolean LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE v_user uuid; v_status text;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 v_user:=auth.uid();
 IF v_user IS NULL OR private.is_authorized_session() IS NOT TRUE OR auth.jwt()->>'sub'<>v_user::text THEN RAISE EXCEPTION 'Password session required' USING ERRCODE='42501'; END IF;
 SELECT status INTO v_status FROM public.user_access_profiles WHERE user_id=v_user FOR UPDATE;
 IF NOT FOUND OR v_status NOT IN ('pending','inactive','suspended') THEN RAISE EXCEPTION 'Onboarding unavailable' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id=v_user AND u.email_confirmed_at IS NOT NULL AND NULLIF(btrim(u.encrypted_password),'') IS NOT NULL) THEN RAISE EXCEPTION 'Confirmed password account required' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.staff_profiles WHERE user_id=v_user) THEN RAISE EXCEPTION 'Staff profile required' USING ERRCODE='22023'; END IF;
 IF EXISTS (SELECT 1 FROM private.staff_registration_requests WHERE target_user_id=v_user AND status<>'completed') THEN RAISE EXCEPTION 'Registration incomplete' USING ERRCODE='22023'; END IF;
 INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at) VALUES(v_user,clock_timestamp()) ON CONFLICT(user_id) DO NOTHING;
 RETURN true;
END;
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION public.record_staff_onboarding() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.record_staff_onboarding() TO authenticated;

CREATE FUNCTION public.manage_account_status(p_user_id uuid,p_operation text)
RETURNS boolean LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE v_result boolean;
BEGIN
 IF p_user_id IS NULL OR p_operation IS NULL OR p_operation NOT IN ('activate','suspend','deactivate') THEN RAISE EXCEPTION 'Invalid account status operation' USING ERRCODE='22023'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 IF auth.uid() IS NULL OR public.authorize_account_operation(p_operation) IS NOT TRUE THEN RAISE EXCEPTION 'Access denied' USING ERRCODE='42501'; END IF;
 IF p_operation='activate' THEN
   IF NOT EXISTS (SELECT 1 FROM private.staff_onboarding_evidence e JOIN auth.users u ON u.id=e.user_id WHERE e.user_id=p_user_id AND u.email_confirmed_at IS NOT NULL AND NULLIF(btrim(u.encrypted_password),'') IS NOT NULL) THEN RAISE EXCEPTION 'Password onboarding required' USING ERRCODE='22023'; END IF;
 END IF;
 SELECT private.manage_account_status(p_user_id,p_operation) INTO v_result;
 IF v_result IS NOT TRUE THEN RAISE EXCEPTION 'Account status operation failed'; END IF;
 IF p_operation='activate' THEN
   UPDATE private.staff_onboarding_evidence SET activated_at=clock_timestamp() WHERE user_id=p_user_id;
   DELETE FROM auth.sessions WHERE user_id=p_user_id;
 END IF;
 RETURN true;
END;
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION public.manage_account_status(uuid,text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.manage_account_status(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION private.has_live_session()
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE v_claims jsonb; v_session_id text; v_subject text;
 v_uuid_pattern constant text := '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
BEGIN
 v_claims:=auth.jwt();
 IF jsonb_typeof(v_claims) IS DISTINCT FROM 'object' THEN RETURN false; END IF;
 IF v_claims->>'role' IS DISTINCT FROM 'authenticated' THEN RETURN false; END IF;
 v_subject:=v_claims->>'sub'; v_session_id:=v_claims->>'session_id';
 IF v_subject IS NULL OR v_subject !~ v_uuid_pattern OR v_session_id IS NULL OR v_session_id !~ v_uuid_pattern THEN RETURN false; END IF;
 RETURN EXISTS (SELECT 1 FROM auth.sessions s WHERE s.id=v_session_id::uuid AND s.user_id=v_subject::uuid AND (s.not_after IS NULL OR s.not_after>pg_catalog.now()) AND NOT EXISTS (SELECT 1 FROM private.staff_onboarding_evidence e WHERE e.user_id=s.user_id AND e.activated_at IS NOT NULL AND (s.created_at IS NULL OR s.created_at<=e.activated_at)));
END;
$function$;
REVOKE ALL PRIVILEGES ON FUNCTION private.has_live_session() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION private.has_live_session() TO authenticated;

-- Final migration checks. Any failure aborts the transaction.
DO $check$
DECLARE f record; v_oid oid; v_role text; v_allowed boolean;
BEGIN
 IF to_regprocedure('public.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)') IS NOT NULL THEN RAISE EXCEPTION 'Public provisioning bypass still exists'; END IF;
 FOR f IN SELECT * FROM (VALUES
 ('private.provision_staff_account(uuid,uuid,uuid,text,text,jsonb)',true,'v',NULL::text),
 ('private.manage_account_status(uuid,text)',true,'v',NULL),
 ('private.require_registration_actor(uuid,uuid)',false,'v',NULL),
 ('private.registration_target_matches(uuid,uuid,uuid,text,timestamptz)',false,'s',NULL),
 ('public.get_staff_registration_state(uuid,uuid,uuid)',true,'v','service_role'),
 ('public.advance_staff_registration(uuid,uuid,uuid,uuid,text,uuid)',true,'v','service_role'),
 ('public.record_staff_onboarding()',true,'v','authenticated'),
 ('public.manage_account_status(uuid,text)',true,'v','authenticated'),
 ('private.has_live_session()',true,'s','authenticated')
 ) AS functions(signature,expected_definer,expected_volatility,allowed_role)
 LOOP
   v_oid:=to_regprocedure(f.signature);
   IF v_oid IS NULL THEN RAISE EXCEPTION 'Required function missing: %',f.signature; END IF;
   IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_proc p WHERE p.oid=v_oid AND pg_get_userbyid(p.proowner)='postgres' AND p.prosecdef=f.expected_definer AND p.provolatile::text=f.expected_volatility AND EXISTS (SELECT 1 FROM unnest(p.proconfig) c WHERE c IN ('search_path=','search_path=""'))) THEN RAISE EXCEPTION 'Unexpected function configuration: %',f.signature; END IF;
   IF EXISTS (SELECT 1 FROM pg_catalog.pg_proc p CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid=v_oid AND a.grantee=0) THEN RAISE EXCEPTION 'Unexpected PUBLIC function privileges: %',f.signature; END IF;
   FOREACH v_role IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
     v_allowed:=v_role IS NOT DISTINCT FROM f.allowed_role;
     IF has_function_privilege(v_role,v_oid,'EXECUTE') IS DISTINCT FROM v_allowed THEN RAISE EXCEPTION 'Unexpected execution privilege: % / %',f.signature,v_role; END IF;
     IF has_function_privilege(v_role,v_oid,'EXECUTE WITH GRANT OPTION') THEN RAISE EXCEPTION 'Unexpected execution delegation: % / %',f.signature,v_role; END IF;
   END LOOP;
 END LOOP;
 FOR f IN SELECT * FROM (VALUES ('private.staff_registration_requests'),('private.staff_onboarding_evidence'),('private.account_activity_log')) AS tables(table_name) LOOP
   v_oid:=to_regclass(f.table_name);
   IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE oid=v_oid AND relrowsecurity IS TRUE) THEN RAISE EXCEPTION 'Private table RLS missing: %',f.table_name; END IF;
   IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c CROSS JOIN LATERAL aclexplode(COALESCE(c.relacl,acldefault('r',c.relowner))) a WHERE c.oid=v_oid AND a.grantee=0) THEN RAISE EXCEPTION 'Unexpected PUBLIC table privileges: %',f.table_name; END IF;
   FOREACH v_role IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
     IF has_table_privilege(v_role,v_oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN RAISE EXCEPTION 'Unexpected private table privileges: % / %',f.table_name,v_role; END IF;
   END LOOP;
 END LOOP;
 IF (SELECT count(*) FROM information_schema.columns WHERE table_schema='private' AND table_name='staff_onboarding_evidence' AND column_name IN ('user_id','password_verified_at','activated_at'))<>3 THEN RAISE EXCEPTION 'Onboarding evidence columns incomplete'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint WHERE conrelid=to_regclass('private.staff_onboarding_evidence') AND contype='f' AND confrelid=to_regclass('public.user_access_profiles') AND confdeltype='c' AND convalidated IS TRUE) THEN RAISE EXCEPTION 'Onboarding foreign key missing'; END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint WHERE conrelid=to_regclass('private.staff_registration_requests') AND conname='registration_whitespace_check' AND convalidated IS TRUE) THEN RAISE EXCEPTION 'Registration whitespace validation missing'; END IF;
 IF (SELECT count(*) FROM public.access_roles)<>8 OR (SELECT count(*) FROM public.access_permissions)<>56 OR (SELECT count(*) FROM public.role_permission_assignments)<>154 OR (SELECT count(*) FROM pg_policies WHERE schemaname='public')<>16 OR (SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE')<>8 THEN RAISE EXCEPTION 'Existing authorization baseline changed'; END IF;
 IF (SELECT count(*) FROM public.user_access_profiles)<>1 OR (SELECT count(*) FROM public.user_access_profiles WHERE status='active')<>1 OR (SELECT count(*) FROM public.user_role_assignments)<>2 OR EXISTS (SELECT 1 FROM public.staff_profiles) OR EXISTS (SELECT 1 FROM public.staff_supervision_areas) OR EXISTS (SELECT 1 FROM private.staff_registration_requests) OR EXISTS (SELECT 1 FROM private.staff_onboarding_evidence) OR EXISTS (SELECT 1 FROM private.account_activity_log) THEN RAISE EXCEPTION 'Original application baseline changed'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.user_access_profiles ap JOIN public.user_role_assignments ra ON ra.user_id=ap.user_id WHERE ap.status='active' AND ra.role_code='system_admin') THEN RAISE EXCEPTION 'Original administrator unavailable'; END IF;
END;
$check$;

COMMENT ON TABLE private.staff_onboarding_evidence IS 'UPP ONE private password onboarding evidence and activation session cutoff. Direct client access is prohibited.';
COMMENT ON FUNCTION private.provision_staff_account(uuid,uuid,uuid,text,text,jsonb) IS 'Private transactional provisioning function. Accessible through authorized registration state management only within the application backend.';
COMMENT ON FUNCTION private.manage_account_status(uuid,text) IS 'Original internal account status management implementation. Public access must use the hardened account status wrapper.';
COMMENT ON FUNCTION public.get_staff_registration_state(uuid,uuid,uuid) IS 'Backend-only registration state and claim retrieval. Requires a verified administrator identity, live session, permission and request ownership.';
COMMENT ON FUNCTION public.record_staff_onboarding() IS 'Records password-session evidence for eligible staff onboarding. Does not activate the account or grant application access.';
COMMENT ON FUNCTION public.manage_account_status(uuid,text) IS 'Hardened account status management wrapper. Requires password onboarding before activation and revokes pre-activation sessions.';
COMMENT ON FUNCTION private.has_live_session() IS 'Verifies server-side session existence, ownership, expiry and activation cutoff.';
COMMIT;
