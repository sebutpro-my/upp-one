-- Penjimatan projek: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
    VALUES(u,'authenticated','authenticated','s1-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'S1 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := '{"title":"Projek jimat rekaan","budget_code":"73002","kind":"new","category":"project","owner_agency":"JAINJ","implementer":"JAINJ","district":"Kluang","parliament":null,"location":null,"scope":null,"ceiling_cost":"300000","fundings":[{"year":2001,"source":"P73","amount":"300000"}]}';
  k := '{"procurement_method":null,"contractor_name":"Rekaan","contract_price":"270000","award_date":"2001-02-01","start_date":null,"end_date":null,"extended_end_date":null}';
  SET LOCAL ROLE authenticated;
  -- a, b: vot 73002. c: vot 73008. e: P73 73002 dan MAINJ.
  FOR i IN 1..4 LOOP
    PERFORM pg_temp.act_as(pic);
    x := (public.create_project(gen_random_uuid(),2001,CASE i WHEN 3 THEN d||'{"budget_code":"73008"}' WHEN 4 THEN d||'{"fundings":[{"year":2001,"source":"P73","amount":"200000"},{"year":2001,"source":"MAINJ","amount":"100000"}]}' ELSE d END)->>'id')::uuid;
    PERFORM pg_temp.act_as(head); PERFORM public.review_project(x,1,'approve'); PERFORM public.assign_project_pic(x,2,pic);
    IF i <> 2 THEN PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(x,3,k); END IF;
    IF i=1 THEN a:=x; ELSIF i=2 THEN b:=x; ELSIF i=3 THEN c:=x; ELSE e:=x; END IF;
  END LOOP;
  -- S01: contoh Projek A: 300,000 - 270,000 = 30,000; APK/VO 12,000; baki 18,000.
  r := public.get_project_finance(a)->'saving';
  PERFORM pg_temp.expect('S01 original',(r->>'original')||'/'||(r->>'variation')||'/'||(r->>'balance'),'30000.00/0.00/30000.00');
  PERFORM public.add_contract_variation(gen_random_uuid(),a,'{"reference":"VO1","direction":"add","amount":"12000","approved_date":"2001-03-01","note":null}');
  r := public.get_project_finance(a)->'saving';
  PERFORM pg_temp.expect('S01 after VO',(r->>'original')||'/'||(r->>'variation')||'/'||(r->>'balance'),'30000.00/12000.00/18000.00');
  IF public.get_project_finance(b)->'saving'->>'balance' IS NOT NULL THEN RAISE EXCEPTION 'S01 no contract'; END IF;
  -- S02: hanya Kewangan; hanya vot yang sama; tidak melebihi baki.
  t := jsonb_build_object('to_project_id',b,'source','P73','vote_code','73002','amount','10000','transfer_date','2001-04-01','reference','K1','note',NULL);
  PERFORM pg_temp.must_fail('S02 pic',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t),'42501');
  PERFORM pg_temp.must_fail('S02 pic targets',format('SELECT public.list_saving_targets(%L)',a),'42501');
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('S02 other vote',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||jsonb_build_object('to_project_id',c)),'22023');
  PERFORM pg_temp.must_fail('S02 false vote',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||jsonb_build_object('to_project_id',c,'vote_code','73008')),'22023');
  PERFORM pg_temp.must_fail('S02 above balance',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||'{"amount":"18000.01"}'),'22023');
  PERFORM pg_temp.must_fail('S02 itself',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t||jsonb_build_object('to_project_id',a)),'22023');
  PERFORM pg_temp.must_fail('S02 giver has no contract',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),b,t||jsonb_build_object('to_project_id',a)),'22023');
  r := public.list_saving_targets(a);
  IF r::text NOT LIKE '%'||b||'%' OR r::text NOT LIKE '%'||e||'%' OR r::text LIKE '%'||c||'%' THEN RAISE EXCEPTION 'S02 targets %',r; END IF;
  -- S03: digunakan sekali sahaja; penerima bertambah; nilai kontrak tidak berubah.
  PERFORM public.transfer_project_saving(rid,a,t);
  IF public.transfer_project_saving(rid,a,t)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'S03 retry'; END IF;
  PERFORM pg_temp.expect('S03 giver',public.get_project_finance(a)->'saving'->>'balance','8000.00');
  PERFORM pg_temp.expect('S03 value',public.get_project_finance(a)->>'contract_value','282000.00');
  PERFORM pg_temp.must_fail('S03 spent twice',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),a,t),'22023');
  PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(b,3,k||'{"contract_price":"305000"}');
  PERFORM pg_temp.expect('S03 receiver',public.get_project_finance(b)->'saving'->>'balance','5000.00');
  -- S04: APK/VO melebihi penjimatan dibenarkan; baki menjadi negatif.
  PERFORM public.add_contract_variation(gen_random_uuid(),b,'{"reference":"VO1","direction":"add","amount":"9000","approved_date":"2001-05-01","note":null}');
  PERFORM pg_temp.expect('S04 over',public.get_project_finance(b)->'saving'->>'balance','-4000.00');
  -- S05: projek dua sumber: 30,000 dibahagi 2/3 dan 1/3.
  PERFORM pg_temp.expect('S05 split',(SELECT string_agg(concat_ws(':',COALESCE(v->>'vote_code',v->>'source'),v->>'amount'),' ' ORDER BY v->>'source') FROM jsonb_array_elements(public.get_project_finance(e)->'saving'->'votes') v),'MAINJ:10000.00 73002:20000.00');
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('S05 vote limit',format('SELECT public.transfer_project_saving(%L,%L,%L)',gen_random_uuid(),e,t||'{"amount":"20000.01"}'),'22023');
  -- S06: senarai dan jumlah. Siling 4 x 300,000; baki 8,000 - 4,000 + 30,000 + 30,000.
  r := public.list_finance_savings(2001,'projek jimat rekaan');
  PERFORM pg_temp.expect('S06 total',(r->'total'->>'ceiling')||'/'||(r->'total'->>'price')||'/'||(r->'total'->>'variation')||'/'||(r->'total'->>'balance'),'1200000.00/1115000.00/21000.00/64000.00');
  PERFORM pg_temp.expect('S06 votes',(SELECT string_agg(concat_ws(':',COALESCE(v->>'vote_code',v->>'source'),v->>'amount'),' ') FROM jsonb_array_elements(r->'votes') v),'73002:24000.00 73008:30000.00 MAINJ:10000.00');
  IF public.list_finance_savings(2001,'projek jimat rekaan',3,0)->>'has_more'<>'true' OR jsonb_array_length(public.list_finance_savings(2001,'projek jimat rekaan',3,3)->'items')<>1 THEN RAISE EXCEPTION 'S06 page'; END IF;
  -- S07: batal memulihkan kedua-dua projek; sejarah kekal.
  x := (public.get_project_finance(a)#>>'{saving,transfers,0,id}')::uuid;
  PERFORM pg_temp.must_fail('S07 reason',format('SELECT public.void_project_saving(%L,%L)',x,' '),'22023');
  PERFORM public.void_project_saving(x,'Silap projek');
  PERFORM pg_temp.expect('S07 giver',public.get_project_finance(a)->'saving'->>'balance','18000.00');
  PERFORM pg_temp.expect('S07 receiver',public.get_project_finance(b)->'saving'->>'balance','-14000.00');
  PERFORM pg_temp.act_as(head);
  IF public.get_project_finance(a)->'saving'->>'can_share'<>'false' OR jsonb_array_length(public.get_project_finance(b)->'saving'->'transfers')<>1 THEN RAISE EXCEPTION 'S07 head'; END IF;
END;
$test$;
ROLLBACK;
SELECT 'S01-S07 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 's1-%@example.invalid') AS fixture_accounts_remaining;
