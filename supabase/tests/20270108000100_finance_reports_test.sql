-- Laporan kewangan: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
    VALUES(u,'authenticated','authenticated','r1-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'R1 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := '{"title":"Projek jimat rekaan","budget_code":"73002","kind":"new","category":"project","owner_agency":"JAINJ","implementer":"JAINJ","district":"Kluang","parliament":null,"location":null,"scope":null,"ceiling_cost":"300000","fundings":[{"year":2001,"source":"P73","amount":"300000"}]}';
  k := '{"procurement_method":null,"contractor_name":"Rekaan","contract_price":"270000","award_date":"2001-02-01","start_date":null,"end_date":null,"extended_end_date":null}';
  SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(pic); a := (public.create_project(gen_random_uuid(),2001,d)->>'id')::uuid;
  -- Tajuk penjimatan: tiada siling sendiri, dibiayai penjimatan projek a.
  b := (public.create_project(gen_random_uuid(),2001,d||'{"title":"Tajuk penjimatan rekaan","ceiling_cost":"0","fundings":[{"year":2001,"source":"P73","amount":"0"}]}')->>'id')::uuid;
  PERFORM pg_temp.act_as(head);
  PERFORM public.review_project(a,1,'approve'); PERFORM public.assign_project_pic(a,2,pic);
  PERFORM public.review_project(b,1,'approve'); PERFORM public.assign_project_pic(b,2,pic);
  PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(a,3,k||'{"start_date":"2001-02-10","end_date":"2001-05-01","extended_end_date":"2001-06-01"}');
  x := (public.add_contract_variation(gen_random_uuid(),a,'{"reference":"VO1","direction":"add","amount":"12000","approved_date":"2001-03-01","note":null}')->>'id')::uuid;
  -- R01: nombor rujukan hanya oleh Kewangan; boleh dikosongkan semula.
  PERFORM pg_temp.must_fail('R01 pic',format('SELECT public.set_finance_reference(%L,%L,%L)','project',a,'{"indent_no":"IK1","indent_print_no":null}'),'42501');
  PERFORM pg_temp.act_as(fin);
  PERFORM public.set_finance_reference('project',a,'{"indent_no":"IK1","indent_print_no":"CI1"}');
  PERFORM public.set_finance_reference('project',a,'{"indent_no":"IK2","indent_print_no":null}');
  PERFORM public.set_finance_reference('variation',x,'{"indent_no":"DB1"}');
  c := (public.add_finance_claim(gen_random_uuid(),a,'{"claim_no":"IP1","kind":"interim","received_date":"2001-04-01","amount":"100000"}')->>'id')::uuid;
  PERFORM public.set_finance_reference('claim',c,'{"order_no":"AB1"}');
  PERFORM pg_temp.must_fail('R01 kind',format('SELECT public.set_finance_reference(%L,%L,%L)','x',a,'{}'),'22023');
  PERFORM pg_temp.must_fail('R01 missing',format('SELECT public.set_finance_reference(%L,%L,%L)','claim',a,'{"order_no":"AB1"}'),'P0002');
  r := public.get_project_finance(a);
  PERFORM pg_temp.expect('R01 values',concat_ws('/',r->>'indent_no',COALESCE(r->>'indent_print_no','-'),r#>>'{variations,0,indent_no}',r#>>'{claims,0,order_no}'),'IK2/-/DB1/AB1');
  -- R02: tajuk penjimatan: 18,000 diterima, kontrak 17,500, baki 500.
  PERFORM public.transfer_project_saving(gen_random_uuid(),a,jsonb_build_object('to_project_id',b,'source','P73','vote_code','73002','amount','18000','transfer_date','2001-04-01','reference','NOC1','note',NULL));
  PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(b,3,k||'{"contract_price":"17500"}');
  PERFORM pg_temp.expect('R02 funded by savings',public.get_project_finance(b)->'saving'->>'balance','500.00');
  PERFORM public.advance_finance_claim(c,2,'certify','100000');
  RESET ROLE; UPDATE private.finance_claims SET status='submitted' WHERE id=c; SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(fin);
  PERFORM public.record_finance_payment(gen_random_uuid(),c,jsonb_build_object('voucher_no','R-'||c,'payment_date','2001-04-20','source','P73','vote_code','73002','gross','100000','retention','5000','lad',NULL,'deduction',NULL,'note',NULL));
  -- R03: data laporan dibaca oleh Ketua Unit; peranan tanpa Kewangan ditolak.
  PERFORM pg_temp.act_as(head); r := public.get_finance_report(2001);
  SELECT v INTO t FROM jsonb_array_elements(r->'projects') v WHERE v->>'id'=a::text;
  PERFORM pg_temp.expect('R03 row',concat_ws('/',t->>'phase',t->>'vote_code',t->>'end_date',t->>'ceiling',t->>'value',t->>'given',t->>'committed',t->>'paid',t->>'settled',t->>'retention',t#>>'{claims,0,order_no}',t#>>'{payments,0,net}'),
    'planning/73002/2001-06-01/300000.00/282000.00/18000.00/282000.00/95000.00/95000.00/5000.00/AB1/95000.00');
  PERFORM pg_temp.expect('R03 next year excludes payments',(SELECT jsonb_array_length(v->'payments')::text FROM jsonb_array_elements(public.get_finance_report(2002)->'projects') v WHERE v->>'id'=a::text),'0');
  RESET ROLE; UPDATE public.user_role_assignments SET role_code='administration' WHERE user_id=fin; SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(fin); PERFORM pg_temp.must_fail('R03 administration','SELECT public.get_finance_report(2001)','42501');
END;
$test$;
ROLLBACK;
SELECT 'R01-R03 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'r1-%@example.invalid') AS fixture_accounts_remaining;
