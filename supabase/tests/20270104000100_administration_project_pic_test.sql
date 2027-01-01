-- PIC Pentadbiran: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
CREATE FUNCTION pg_temp.act_as(p_user uuid) RETURNS void LANGUAGE plpgsql AS $fn$
DECLARE c text := CASE WHEN p_user IS NULL THEN '{}' ELSE jsonb_build_object('sub',p_user,'role','authenticated','session_id',p_user,
  'amr',jsonb_build_array(jsonb_build_object('method','password')))::text END;
BEGIN
  PERFORM set_config('request.jwt.claims',c,true);
  PERFORM set_config('request.jwt.claim',c,true);
  PERFORM set_config('request.jwt.claim.sub',COALESCE(p_user::text,''),true);
  PERFORM set_config('request.jwt.claim.role',CASE WHEN p_user IS NULL THEN '' ELSE 'authenticated' END,true);
END;
$fn$;
CREATE FUNCTION pg_temp.must_fail(p_label text, p_sql text, p_state text) RETURNS void LANGUAGE plpgsql AS $fn$
DECLARE v_state text;
BEGIN
  BEGIN EXECUTE p_sql; EXCEPTION WHEN OTHERS THEN v_state := SQLSTATE; END;
  IF v_state IS DISTINCT FROM p_state THEN RAISE EXCEPTION '%: expected %, got %', p_label, p_state, COALESCE(v_state,'success'); END IF;
END;
$fn$;
GRANT EXECUTE ON FUNCTION pg_temp.act_as(uuid), pg_temp.must_fail(text,text,text) TO authenticated;
DO $test$
DECLARE
  head uuid := gen_random_uuid(); pic uuid := gen_random_uuid(); clerk uuid := gen_random_uuid(); off uuid := gen_random_uuid();
  fin uuid := gen_random_uuid(); viewer uuid := gen_random_uuid(); u uuid; role_name text; d jsonb; k jsonb; a uuid; c uuid; pics text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head'; -- dipulihkan oleh ROLLBACK
  FOREACH u IN ARRAY ARRAY[head,pic,clerk,off,fin,viewer] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' WHEN clerk THEN 'administration' WHEN off THEN 'administration' WHEN fin THEN 'finance' WHEN viewer THEN 'viewer' ELSE 'technical_officer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','g1-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,CASE WHEN u=off THEN 'pending' ELSE 'active' END);
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'G1 '||role_name,'pt');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := '{"title":"Projek rekaan","budget_code":"73002","kind":"new","category":"project","owner_agency":"JAINJ","implementer":"JAINJ","district":"Kluang","parliament":null,"location":null,"scope":null,"ceiling_cost":"1000","fundings":[{"year":2001,"source":"P73","amount":"1000"}]}';
  k := '{"procurement_method":null,"contractor_name":"Rekaan","contract_price":"1000","award_date":"2001-02-01","start_date":null,"end_date":null,"extended_end_date":null}';
  SET LOCAL ROLE authenticated;
  -- G01: senarai mengandungi Teknikal dan Pentadbiran aktif sahaja.
  PERFORM pg_temp.act_as(head); pics := public.list_project_pics()::text;
  IF pics NOT LIKE '%'||pic||'%' OR pics NOT LIKE '%'||clerk||'%' OR pics LIKE '%'||off||'%' OR pics LIKE '%'||fin||'%'
     OR pics LIKE '%'||viewer||'%' OR pics LIKE '%'||head||'%' THEN RAISE EXCEPTION 'G01 list'; END IF;
  -- G02: penetapan berjaya dan akaun tidak aktif ditolak.
  PERFORM pg_temp.act_as(pic); a := (public.create_project(gen_random_uuid(),2001,d)->>'id')::uuid;
  PERFORM pg_temp.act_as(head); PERFORM public.review_project(a,1,'approve');
  PERFORM pg_temp.must_fail('G02 inactive',format('SELECT public.assign_project_pic(%L,2,%L)',a,off),'22023');
  PERFORM pg_temp.must_fail('G02 finance',format('SELECT public.assign_project_pic(%L,2,%L)',a,fin),'22023');
  PERFORM public.assign_project_pic(a,2,clerk);
  PERFORM pg_temp.act_as(clerk); PERFORM public.update_project_contract(a,3,k);
  IF public.get_project_summary()->>'mine'<>'1' THEN RAISE EXCEPTION 'G02 mine'; END IF;
  -- G03: PIC Pentadbiran tidak mendapat kuasa kewangan; PIC teknikal boleh.
  PERFORM pg_temp.act_as(fin); c := (public.add_finance_claim(gen_random_uuid(),a,'{"claim_no":"1","kind":"interim","received_date":"2001-03-01","amount":"500"}')->>'id')::uuid;
  PERFORM pg_temp.act_as(clerk);
  PERFORM pg_temp.must_fail('G03 view',format('SELECT public.get_project_finance(%L)',a),'42501');
  PERFORM pg_temp.must_fail('G03 certify',format('SELECT public.advance_finance_claim(%L,1,%L,%L)',c,'certify','500'),'42501');
  PERFORM pg_temp.must_fail('G03 projection',format('SELECT public.set_project_projection(%L,0,%L)',a,'[]'),'42501');
  PERFORM pg_temp.act_as(head); PERFORM public.assign_project_pic(a,4,pic);
  PERFORM pg_temp.act_as(pic); PERFORM public.advance_finance_claim(c,1,'certify','500');
END;
$test$;
ROLLBACK;
SELECT 'G01-G03 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'g1-%@example.invalid') AS fixture_accounts_remaining;
