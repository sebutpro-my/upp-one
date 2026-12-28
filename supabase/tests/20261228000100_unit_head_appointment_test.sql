-- D2 | STAGING ONLY. Run the entire script as SQL Editor postgres.
-- Synthetic fixtures and temporary replacement of the STAGING head assignment;
-- one transaction, ALWAYS rolls back. Never run on Production.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $test$
DECLARE
 admin_id uuid := gen_random_uuid(); old_id uuid := gen_random_uuid();
 candidate_id uuid := gen_random_uuid(); invalid_id uuid := gen_random_uuid();
 admin_session uuid := gen_random_uuid(); old_session uuid := gen_random_uuid();
 candidate_session uuid := gen_random_uuid(); invalid_session uuid := gen_random_uuid();
 u uuid; sid uuid; preview jsonb; result jsonb; audit jsonb;
 approved_ref constant text := 'D2-STAGING-ROLLBACK-ONLY';
 baseline_head uuid;
BEGIN
 -- Fail closed if the known staging marker is absent or the production marker is present.
 IF NOT EXISTS(SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
 OR EXISTS(SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
   RAISE EXCEPTION 'Staging identity markers do not match; STOP';
 END IF;
 IF (SELECT enabled FROM private.unit_head_appointment_gate WHERE singleton) IS DISTINCT FROM false THEN
   RAISE EXCEPTION 'Start with appointment gate OFF';
 END IF;
 SELECT user_id INTO baseline_head FROM public.user_role_assignments WHERE role_code='unit_head';
 -- Change only the staging snapshot, invisible to other transactions; ROLLBACK restores it.
 IF baseline_head IS NOT NULL THEN
   DELETE FROM public.user_role_assignments WHERE user_id=baseline_head AND role_code='unit_head';
 END IF;
 FOREACH u IN ARRAY ARRAY[admin_id,old_id,candidate_id,invalid_id] LOOP
   sid := CASE u WHEN admin_id THEN admin_session WHEN old_id THEN old_session
           WHEN candidate_id THEN candidate_session ELSE invalid_session END;
   INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
   VALUES(u,'authenticated','authenticated','d2-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
   INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
   INSERT INTO public.user_role_assignments(user_id,role_code)
   VALUES(u,CASE u WHEN admin_id THEN 'system_admin' WHEN old_id THEN 'unit_head' ELSE 'management' END);
   INSERT INTO public.staff_profiles(user_id,full_name,position_code)
   VALUES(u,'D2 fixture '||u::text,CASE WHEN u IN (admin_id,invalid_id) THEN 'pj' ELSE 'ppp' END);
   INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at)
   VALUES(u,now()-interval '2 days',now()-interval '1 day');
   INSERT INTO auth.sessions(id,user_id,created_at,updated_at)
   VALUES(sid,u,now()-interval '1 hour',now()-interval '1 hour');
 END LOOP;
 INSERT INTO private.form_drafts(owner_user_id,draft_kind,revision,payload,updated_at,expires_at)
 SELECT u_id,'staff_registration',gen_random_uuid(),'{}'::jsonb,now(),now()+interval '1 hour'
 FROM unnest(ARRAY[old_id,candidate_id]) AS f(u_id);

 -- Authenticate the synthetic administrator, not the SQL Editor identity.
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',admin_id,'role','authenticated',
   'session_id',admin_session,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
 PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims',true),true);
 PERFORM set_config('request.jwt.claim.sub',admin_id::text,true);
 PERFORM set_config('request.jwt.claim.role','authenticated',true);
 SET LOCAL ROLE authenticated;

 -- T1: gate OFF and eligible preview; write blocked.
 preview := public.preview_unit_head_appointment(candidate_id);
 IF preview->>'enabled' IS DISTINCT FROM 'false' OR preview->>'eligible' IS DISTINCT FROM 'true'
 OR (preview->>'current_holder_id')::uuid IS DISTINCT FROM old_id THEN RAISE EXCEPTION 'T1 preview mismatch'; END IF;
 BEGIN
   PERFORM public.appoint_unit_head(candidate_id,old_id,approved_ref);
   RAISE EXCEPTION 'T1 closed gate accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- T2: ordinary role RPC must still reject protected role.
 BEGIN
   PERFORM public.manage_account_roles(candidate_id,ARRAY['management'],ARRAY['unit_head']);
   RAISE EXCEPTION 'T2 protected role accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

 RESET ROLE;
 UPDATE private.unit_head_appointment_gate SET enabled=true WHERE singleton;
 SET LOCAL ROLE authenticated;

 -- T3: non-PPP candidate, self-target and missing approval blocked.
 preview := public.preview_unit_head_appointment(invalid_id);
 IF preview->>'eligible' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'T3 invalid candidate eligible'; END IF;
 BEGIN
   PERFORM public.appoint_unit_head(invalid_id,old_id,approved_ref);
   RAISE EXCEPTION 'T3 invalid target accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
   PERFORM public.appoint_unit_head(admin_id,old_id,approved_ref);
   RAISE EXCEPTION 'T3 self target accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
   PERFORM public.appoint_unit_head(candidate_id,old_id,' ');
   RAISE EXCEPTION 'T3 blank reference accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

 -- T4: current holder conflict, no mutation.
 result := public.appoint_unit_head(candidate_id,NULL,approved_ref);
 IF result->>'status' IS DISTINCT FROM 'conflict' THEN RAISE EXCEPTION 'T4 stale preview accepted'; END IF;

 -- T5: non-admin management cannot preview or appoint, despite an active password session.
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',invalid_id,'role','authenticated',
   'session_id',invalid_session,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
 PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims',true),true);
 PERFORM set_config('request.jwt.claim.sub',invalid_id::text,true);
 BEGIN
   PERFORM public.preview_unit_head_appointment(candidate_id);
   RAISE EXCEPTION 'T5 non-admin preview accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
   PERFORM public.appoint_unit_head(candidate_id,old_id,approved_ref);
   RAISE EXCEPTION 'T5 non-admin write accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- Restore administrator claims; T6: successful atomic transfer.
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',admin_id,'role','authenticated',
   'session_id',admin_session,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
 PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims',true),true);
 PERFORM set_config('request.jwt.claim.sub',admin_id::text,true);
 result := public.appoint_unit_head(candidate_id,old_id,approved_ref);
 IF result->>'status' IS DISTINCT FROM 'updated' OR result->>'appointment_id' IS NULL THEN
   RAISE EXCEPTION 'T6 transfer failed';
 END IF;
 audit := public.list_account_activity(candidate_id,50);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(audit) a WHERE a->>'appointment_id'=result->>'appointment_id'
               AND a->>'appointment_reference'=approved_ref) THEN RAISE EXCEPTION 'T6 audit RPC missing'; END IF;
 RESET ROLE;
 IF (SELECT array_agg(role_code ORDER BY role_code) FROM public.user_role_assignments WHERE user_id=candidate_id)
     IS DISTINCT FROM ARRAY['unit_head']::text[]
 OR (SELECT array_agg(role_code ORDER BY role_code) FROM public.user_role_assignments WHERE user_id=old_id)
     IS DISTINCT FROM ARRAY['viewer']::text[]
 OR (SELECT status FROM public.user_access_profiles WHERE user_id=old_id) IS DISTINCT FROM 'inactive'
 OR (SELECT status FROM public.user_access_profiles WHERE user_id=candidate_id) IS DISTINCT FROM 'active'
 OR (SELECT count(*) FROM public.user_role_assignments WHERE role_code='unit_head')<>1
 THEN RAISE EXCEPTION 'T6 final roles/status mismatch'; END IF;

 -- T7: sessions/drafts revoked, linked audit and cutoff recorded.
 IF EXISTS(SELECT 1 FROM auth.sessions WHERE user_id IN (old_id,candidate_id))
 OR NOT EXISTS(SELECT 1 FROM auth.sessions WHERE id=admin_session)
 OR EXISTS(SELECT 1 FROM private.form_drafts WHERE owner_user_id IN (old_id,candidate_id))
 OR (SELECT count(*) FROM private.account_activity_log WHERE appointment_id=(result->>'appointment_id')::uuid
     AND appointment_reference=approved_ref AND actor_user_id=admin_id)<>2
 OR NOT EXISTS(SELECT 1 FROM private.account_activity_log WHERE target_user_id=old_id
          AND operation='deactivate' AND old_status='active' AND new_status='inactive')
 OR (SELECT count(*) FROM private.staff_onboarding_evidence
       WHERE user_id IN (old_id,candidate_id) AND activated_at>=transaction_timestamp())<>2
 THEN RAISE EXCEPTION 'T7 security/audit mismatch'; END IF;

 -- Exercise the existing session guard against both pre-transfer JWTs.
 FOREACH u IN ARRAY ARRAY[old_id,candidate_id] LOOP
   sid := CASE WHEN u=old_id THEN old_session ELSE candidate_session END;
   PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated',
      'session_id',sid,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
   PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims',true),true);
   PERFORM set_config('request.jwt.claim.sub',u::text,true);
   SET LOCAL ROLE authenticated;
   IF private.is_authorized_session() IS TRUE THEN RAISE EXCEPTION 'T7 revoked JWT accepted'; END IF;
   RESET ROLE;
 END LOOP;

 -- T8: a second holder cannot be inserted even by accidental direct SQL.
 BEGIN
   INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(invalid_id,'unit_head');
   RAISE EXCEPTION 'T8 second holder accepted';
 EXCEPTION WHEN unique_violation THEN NULL; END;
 -- Gate and all fixture records are reverted by the final transaction rollback.
 RAISE NOTICE 'D2 PASS: T1-T8';
END;
$test$;
SELECT 'D2' AS package, 'PASS — 8/8; rollback follows' AS result;
ROLLBACK;
SELECT
 (SELECT enabled FROM private.unit_head_appointment_gate WHERE singleton) AS gate_enabled_after_rollback,
 (SELECT count(*) FROM auth.users WHERE email LIKE 'd2-%@example.invalid') AS fixture_accounts_remaining,
 (SELECT count(*) FROM public.user_role_assignments WHERE role_code='unit_head') AS unit_head_accounts_after_rollback;
