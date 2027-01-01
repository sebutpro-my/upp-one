-- Tahun penjimatan: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
CREATE FUNCTION pg_temp.expect(p_label text, p_got text, p_want text) RETURNS void LANGUAGE plpgsql AS $fn$
BEGIN IF p_got IS DISTINCT FROM p_want THEN RAISE EXCEPTION '%: expected %, got %', p_label, p_want, COALESCE(p_got,'NULL'); END IF; END;
$fn$;
GRANT EXECUTE ON FUNCTION pg_temp.expect(text,text,text) TO authenticated;
DO $test$
DECLARE
  head uuid := gen_random_uuid(); pic uuid := gen_random_uuid(); fin uuid := gen_random_uuid(); u uuid; role_name text; rid uuid := gen_random_uuid();
  d jsonb; k jsonb; t jsonb; r jsonb; a uuid; b uuid; c uuid; e uuid; x uuid; i integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head'; -- dipulihkan oleh ROLLBACK
  FOREACH u IN ARRAY ARRAY[head,pic,fin] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' WHEN fin THEN 'finance' ELSE 'technical_officer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','y1-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'Y1 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := '{"title":"Projek jimat rekaan","budget_code":"73002","kind":"new","category":"project","owner_agency":"JAINJ","implementer":"JAINJ","district":"Kluang","parliament":null,"location":null,"scope":null,"ceiling_cost":"300000","fundings":[{"year":2001,"source":"P73","amount":"300000"}]}';
  k := '{"procurement_method":null,"contractor_name":"Rekaan","contract_price":"270000","award_date":"2001-02-01","start_date":null,"end_date":null,"extended_end_date":null}';
  SET LOCAL ROLE authenticated;
  -- a: 2001. b: 2001. c: 2002. e: 2001 dan 2002. Setiap sumber diuji.
  FOREACH role_name IN ARRAY ARRAY['P73','PMB','LKWA','MAINJ','L171','L172'] LOOP
    FOR i IN 1..4 LOOP
      PERFORM pg_temp.act_as(pic);
      x := (public.create_project(gen_random_uuid(),2001,d||jsonb_build_object('fundings',(SELECT jsonb_agg(jsonb_build_object('year',yr,'source',role_name,'amount','150000'))
        FROM unnest(CASE i WHEN 3 THEN ARRAY[2002] WHEN 4 THEN ARRAY[2001,2002] ELSE ARRAY[2001] END) yr)))->>'id')::uuid;
      PERFORM pg_temp.act_as(head); PERFORM public.review_project(x,1,'approve'); PERFORM public.assign_project_pic(x,2,pic);
      IF i=1 THEN a:=x; PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(x,3,k); ELSIF i=2 THEN b:=x; ELSIF i=3 THEN c:=x; ELSE e:=x; END IF;
    END LOOP;
    PERFORM pg_temp.act_as(fin);
    t := jsonb_build_object('to_project_id',b,'source',role_name,'vote_code',CASE WHEN role_name='P73' THEN '73002' END,'amount','100','transfer_date','2001-04-01','reference','K1','note',NULL);
    r := public.list_saving_targets(a);
    IF r::text NOT LIKE '%'||b||'%' OR r::text NOT LIKE '%'||e||'%' OR (r::text LIKE '%'||c||'%') <> (role_name IN ('MAINJ','L171','L172')) THEN RAISE EXCEPTION 'Y01 % %',role_name,r; END IF;
    PERFORM public.transfer_project_saving(gen_random_uuid(),a,t);
    PERFORM public.transfer_project_saving(gen_random_uuid(),a,t||jsonb_build_object('to_project_id',e));
    IF role_name IN ('MAINJ','L171','L172') THEN
      -- Y02: dikecualikan, boleh merentas tahun.
      PERFORM public.transfer_project_saving(gen_random_uuid(),a,t||jsonb_build_object('to_project_id',c,'transfer_date','2002-04-01'));
    ELSE
      -- Y03: projek tahun berikutnya dan tarikh tahun berikutnya ditolak.
      PERFORM pg_temp.must_fail('Y03 next year project '||role_name,format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||jsonb_build_object('to_project_id',c)),'22023');
      PERFORM pg_temp.must_fail('Y03 late date '||role_name,format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||'{"transfer_date":"2002-01-01"}'),'22023');
      PERFORM pg_temp.must_fail('Y03 both '||role_name,format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||jsonb_build_object('to_project_id',e,'transfer_date','2002-04-01')),'22023');
    END IF;
  END LOOP;
END;
$test$;
ROLLBACK;
SELECT 'Y01-Y03 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'y1-%@example.invalid') AS fixture_accounts_remaining;
