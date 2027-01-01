-- Fasa 6A Kewangan V1: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
CREATE FUNCTION pg_temp.line(p_year integer, p_source text, p_vote text) RETURNS text LANGUAGE sql AS $fn$
  SELECT concat_ws('/', trim_scale(trim_scale((r->>'allocation')::numeric)), trim_scale(trim_scale((r->>'committed')::numeric)), trim_scale(trim_scale((r->>'paid')::numeric)), trim_scale((r->>'uncommitted')::numeric))
  FROM jsonb_array_elements(public.get_finance_overview(p_year)->'rows') r
  WHERE r->>'source' = p_source AND r->>'vote_code' IS NOT DISTINCT FROM p_vote;
$fn$;
CREATE FUNCTION pg_temp.expect(p_label text, p_got text, p_want text) RETURNS void LANGUAGE plpgsql AS $fn$
BEGIN IF p_got IS DISTINCT FROM p_want THEN RAISE EXCEPTION '%: expected %, got %', p_label, p_want, COALESCE(p_got,'NULL'); END IF; END;
$fn$;
GRANT EXECUTE ON FUNCTION pg_temp.line(integer,text,text), pg_temp.expect(text,text,text) TO authenticated;
DO $test$
DECLARE
  head uuid := gen_random_uuid(); pic uuid := gen_random_uuid(); pic2 uuid := gen_random_uuid(); clerk uuid := gen_random_uuid();
  fin uuid := gen_random_uuid(); viewer uuid := gen_random_uuid(); u uuid; role_name text; tag text := gen_random_uuid()::text;
  -- Tahun lampau yang tidak digunakan data staging sebenar.
  y1 integer := 2001; y2 integer := 2002; d jsonb; k jsonb; al jsonb; py jsonb; cl jsonb; r jsonb;
  a uuid; b uuid; m uuid; c1 uuid; c2 uuid; pay1 uuid; rid uuid; v1 uuid;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head'; -- dipulihkan oleh ROLLBACK
  FOREACH u IN ARRAY ARRAY[head,pic,pic2,clerk,fin,viewer] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' WHEN clerk THEN 'administration' WHEN fin THEN 'finance' WHEN viewer THEN 'viewer' ELSE 'technical_officer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','f6-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'F6 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := jsonb_build_object('title','Projek rekaan','budget_code','73002','kind','new','category','project','owner_agency','JAINJ','implementer','JAINJ',
    'district','Kluang','parliament',NULL,'location',NULL,'scope',NULL,'ceiling_cost','300000','fundings',jsonb_build_array(jsonb_build_object('year',y1,'source','P73','amount','300000')));
  k := jsonb_build_object('procurement_method',NULL,'contractor_name','Rekaan','contract_price','250000','award_date',y1||'-02-01','start_date',NULL,'end_date',NULL,'extended_end_date',NULL);
  al := jsonb_build_object('year',y1,'source','P73','vote_code','73002','kind','original','amount','1000000','entry_date',y1||'-01-02','reference',NULL,'note',NULL,'to_source',NULL,'to_vote_code',NULL);
  cl := jsonb_build_object('claim_no','IP1','kind','interim','received_date',y1||'-03-01','amount','80000');
  py := jsonb_build_object('voucher_no','V1-'||tag,'payment_date',y1||'-04-01','source','P73','vote_code','73002','gross','75000','retention',NULL,'lad',NULL,'deduction',NULL,'note',NULL);
  SET LOCAL ROLE authenticated;

  -- F01: siapa boleh melihat dan merekod.
  PERFORM pg_temp.act_as(viewer);
  PERFORM pg_temp.must_fail('F01 viewer',format('SELECT public.get_finance_overview(%s)',y1),'42501');
  PERFORM pg_temp.act_as(clerk);
  PERFORM pg_temp.must_fail('F01 administration',format('SELECT public.get_finance_overview(%s)',y1),'42501');
  PERFORM pg_temp.act_as(NULL);
  PERFORM pg_temp.must_fail('F01 no session',format('SELECT public.get_finance_overview(%s)',y1),'42501');
  PERFORM pg_temp.act_as(head);
  IF public.get_finance_overview(y1)->>'can_manage'<>'false' OR jsonb_array_length(public.get_finance_overview(y1)->'votes')<>10 THEN RAISE EXCEPTION 'F01 head'; END IF;
  PERFORM pg_temp.must_fail('F01 head record',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al),'42501');
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('F01 pic record',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al),'42501');

  -- F02: peruntukan asal, tambah, kurang, pindah; ulangan selamat.
  PERFORM pg_temp.act_as(fin); rid := gen_random_uuid();
  PERFORM public.record_finance_allocation(rid,al);
  IF public.record_finance_allocation(rid,al)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'F02 retry'; END IF;
  PERFORM pg_temp.must_fail('F02 reused key',format('SELECT public.record_finance_allocation(%L,%L)',rid,al||'{"amount":"1"}'),'22023');
  PERFORM pg_temp.must_fail('F02 second original',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al),'23505');
  PERFORM pg_temp.must_fail('F02 reference required',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al||'{"kind":"addition"}'),'22023');
  PERFORM public.record_finance_allocation(gen_random_uuid(),al||'{"kind":"addition","amount":"50000.50","reference":"S1"}');
  PERFORM public.record_finance_allocation(gen_random_uuid(),al||'{"kind":"reduction","amount":"0.50","reference":"S2"}');
  rid := gen_random_uuid(); r := al||'{"kind":"transfer","amount":"150000","reference":"S3","to_source":"P73","to_vote_code":"73008"}';
  PERFORM public.record_finance_allocation(rid,r);
  IF public.record_finance_allocation(rid,r)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'F02 transfer retry'; END IF;
  PERFORM pg_temp.expect('F02 from',pg_temp.line(y1,'P73','73002'),'900000/0/0/900000');
  PERFORM pg_temp.expect('F02 to',pg_temp.line(y1,'P73','73008'),'150000/0/0/150000');
  PERFORM pg_temp.must_fail('F02 negative',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al||'{"kind":"reduction","amount":"900001","reference":"S4"}'),'22023');
  PERFORM pg_temp.must_fail('F02 same vote',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),r||'{"amount":"1","to_vote_code":"73002"}'),'22023');
  PERFORM pg_temp.must_fail('F02 P73 needs vote',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al||'{"vote_code":null}'),'22023');
  PERFORM pg_temp.must_fail('F02 MAINJ without vote',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al||'{"source":"MAINJ"}'),'22023');
  PERFORM pg_temp.must_fail('F02 future date',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al||'{"kind":"addition","reference":"S","entry_date":"2099-01-01"}'),'22023');

  -- F03: komitmen bermula selepas SST, kod projek menentukan vot.
  PERFORM pg_temp.act_as(pic); a := (public.create_project(gen_random_uuid(),y1,d)->>'id')::uuid;
  PERFORM pg_temp.act_as(head); PERFORM public.review_project(a,1,'approve'); PERFORM public.assign_project_pic(a,2,pic);
  PERFORM pg_temp.expect('F03 before SST',pg_temp.line(y1,'P73','73002'),'900000/0/0/900000');
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('F03 claim before SST',format('SELECT public.add_finance_claim(%L,%L,%L)',gen_random_uuid(),a,cl),'22023');
  PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(a,3,k);
  PERFORM pg_temp.expect('F03 after SST',pg_temp.line(y1,'P73','73002'),'900000/250000/0/650000');
  PERFORM pg_temp.expect('F03 carried year',pg_temp.line(y2,'P73','73002'),'0/250000/0/-250000');

  -- F04: APK oleh PIC sahaja; boleh dibatalkan.
  r := jsonb_build_object('reference','APK1','direction','add','amount','15000','approved_date',y1||'-03-01','note',NULL);
  PERFORM pg_temp.act_as(fin); PERFORM pg_temp.must_fail('F04 clerk',format('SELECT public.add_contract_variation(%L,%L,%L)',gen_random_uuid(),a,r),'42501');
  PERFORM pg_temp.act_as(pic2); PERFORM pg_temp.must_fail('F04 other officer',format('SELECT public.add_contract_variation(%L,%L,%L)',gen_random_uuid(),a,r),'42501');
  PERFORM pg_temp.act_as(pic); PERFORM public.add_contract_variation(gen_random_uuid(),a,r);
  PERFORM pg_temp.must_fail('F04 duplicate',format('SELECT public.add_contract_variation(%L,%L,%L)',gen_random_uuid(),a,r||'{"reference":"apk1"}'),'23505');
  v1 := (public.add_contract_variation(gen_random_uuid(),a,r||'{"reference":"APK2","direction":"reduce","amount":"5000"}')->>'id')::uuid;
  PERFORM pg_temp.expect('F04 value',public.get_project_finance(a)->>'contract_value','260000.00');
  PERFORM public.void_contract_variation(v1,'Silap');
  PERFORM pg_temp.expect('F04 void',public.get_project_finance(a)->>'contract_value','265000.00');

  -- F05: aliran tuntutan penuh.
  PERFORM pg_temp.must_fail('F05 pic claim',format('SELECT public.add_finance_claim(%L,%L,%L)',gen_random_uuid(),a,cl),'42501');
  PERFORM pg_temp.act_as(fin); rid := gen_random_uuid();
  c1 := (public.add_finance_claim(rid,a,cl)->>'id')::uuid;
  IF public.add_finance_claim(rid,a,cl)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'F05 retry'; END IF;
  PERFORM pg_temp.must_fail('F05 duplicate number',format('SELECT public.add_finance_claim(%L,%L,%L)',gen_random_uuid(),a,cl||'{"claim_no":"ip1"}'),'23505');
  PERFORM public.advance_finance_claim(c1,1,'check'); PERFORM public.advance_finance_claim(c1,2,'request');
  IF public.advance_finance_claim(c1,2,'query',NULL,'x')->>'status'<>'conflict' THEN RAISE EXCEPTION 'F05 conflict'; END IF;
  PERFORM pg_temp.must_fail('F05 clerk certify',format('SELECT public.advance_finance_claim(%L,3,%L,%L)',c1,'certify','75000'),'42501');
  PERFORM pg_temp.act_as(pic2); PERFORM pg_temp.must_fail('F05 other certify',format('SELECT public.advance_finance_claim(%L,3,%L,%L)',c1,'certify','75000'),'42501');
  PERFORM pg_temp.act_as(pic); PERFORM pg_temp.must_fail('F05 above claim',format('SELECT public.advance_finance_claim(%L,3,%L,%L)',c1,'certify','80000.01'),'22023');
  PERFORM public.advance_finance_claim(c1,3,'certify','75000');
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('F05 documents missing',format('SELECT public.advance_finance_claim(%L,4,%L)',c1,'complete'),'42501');
  PERFORM public.set_finance_claim_document(c1,4,'award',true); PERFORM public.set_finance_claim_document(c1,5,'invoice',true);
  PERFORM public.set_finance_claim_document(c1,6,'certificate',true); PERFORM public.set_finance_claim_document(c1,7,'progress',true);
  PERFORM public.advance_finance_claim(c1,8,'complete');
  PERFORM pg_temp.must_fail('F05 untick required',format('SELECT public.set_finance_claim_document(%L,9,%L,false)',c1,'invoice'),'22023');
  PERFORM pg_temp.must_fail('F05 pay before submit',format('SELECT public.record_finance_payment(%L,%L,%L)',gen_random_uuid(),c1,py),'42501');
  PERFORM public.advance_finance_claim(c1,9,'submit');

  -- F06: bayaran; contoh dokumen 265,000 - 75,000 - 120,000 = 70,000.
  PERFORM pg_temp.must_fail('F06 above certified',format('SELECT public.record_finance_payment(%L,%L,%L)',gen_random_uuid(),c1,py||'{"gross":"75000.01"}'),'22023');
  PERFORM pg_temp.must_fail('F06 deductions',format('SELECT public.record_finance_payment(%L,%L,%L)',gen_random_uuid(),c1,py||'{"retention":"70000","lad":"6000"}'),'22023');
  rid := gen_random_uuid(); pay1 := (public.record_finance_payment(rid,c1,py)->>'id')::uuid;
  IF public.record_finance_payment(rid,c1,py)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'F06 retry'; END IF;
  c2 := (public.add_finance_claim(gen_random_uuid(),a,cl||'{"claim_no":"IP2","amount":"200000"}')->>'id')::uuid;
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('F06 above contract',format('SELECT public.advance_finance_claim(%L,1,%L,%L)',c2,'certify','190000.01'),'22023');
  PERFORM public.advance_finance_claim(c2,1,'certify','120000');
  RESET ROLE; UPDATE private.finance_claims SET status='submitted' WHERE id=c2; SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('F06 voucher reused',format('SELECT public.record_finance_payment(%L,%L,%L)',gen_random_uuid(),c2,py||jsonb_build_object('voucher_no',upper('v1-'||tag),'gross','1')),'23505');
  PERFORM public.record_finance_payment(gen_random_uuid(),c2,py||jsonb_build_object('voucher_no','V2-'||tag,'gross','120000'));
  r := public.get_project_finance(a);
  PERFORM pg_temp.expect('F06 balance',(r->>'settled')||'/'||(r->>'balance'),'195000.00/70000.00');
  PERFORM pg_temp.expect('F06 statuses',(SELECT string_agg(x->>'status',',') FROM jsonb_array_elements(r->'claims') x),'paid,paid');
  PERFORM pg_temp.expect('F06 vote',pg_temp.line(y1,'P73','73002'),'900000/265000/195000/635000');
  PERFORM pg_temp.expect('F06 next year balance only',pg_temp.line(y2,'P73','73002'),'0/70000/0/-70000');

  -- F07: nilai kontrak tidak boleh jatuh di bawah tuntutan direkod.
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('F07 reduce price',format('SELECT public.update_project_contract(%L,4,%L)',a,k||'{"contract_price":"179999"}'),'22023');
  PERFORM pg_temp.must_fail('F07 remove SST',format('SELECT public.update_project_contract(%L,4,%L)',a,k||'{"award_date":null}'),'22023');
  PERFORM pg_temp.must_fail('F07 reduce APK',format('SELECT public.add_contract_variation(%L,%L,%L)',gen_random_uuid(),a,jsonb_build_object('reference','APK9','direction','reduce','amount','70001','approved_date',y1||'-05-01','note',NULL)),'22023');

  -- F08: batal bayaran memulihkan baki dan status.
  PERFORM pg_temp.must_fail('F08 pic void',format('SELECT public.void_finance_payment(%L,%L)',pay1,'x'),'42501');
  PERFORM pg_temp.act_as(fin); PERFORM pg_temp.must_fail('F08 reason',format('SELECT public.void_finance_payment(%L,%L)',pay1,' '),'22023');
  PERFORM public.void_finance_payment(pay1,'Silap baucar');
  PERFORM pg_temp.expect('F08 balance',public.get_project_finance(a)->>'balance','145000.00');
  PERFORM public.record_finance_payment(gen_random_uuid(),c1,py||'{"retention":"7500","lad":"1000"}');
  r := public.get_project_finance(a);
  -- Wang tahanan kekal terhutang; LAD mengurangkan perbelanjaan sahaja.
  PERFORM pg_temp.expect('F08 retention',(r->>'settled')||'/'||(r->>'balance')||'/'||(r->>'retention'),'187500.00/77500.00/7500.00');
  PERFORM pg_temp.expect('F08 vote',pg_temp.line(y1,'P73','73002'),'900000/264000/186500/636000');

  -- F09: projek sambungan: unjuran tahunan, peruntukan tahun itu, baki dibawa.
  PERFORM pg_temp.act_as(pic);
  b := (public.create_project(gen_random_uuid(),y1,d||jsonb_build_object('budget_code',NULL,'kind','continuing','ceiling_cost','1000000','fundings',
    jsonb_build_array(jsonb_build_object('year',y1,'source','P73','amount','300000'),jsonb_build_object('year',y1,'source','MAINJ','amount','100000'))))->>'id')::uuid;
  PERFORM pg_temp.act_as(head); PERFORM public.review_project(b,1,'approve'); PERFORM public.assign_project_pic(b,2,pic);
  PERFORM pg_temp.act_as(pic); PERFORM public.update_project_contract(b,3,k||'{"contract_price":"900000"}');
  PERFORM pg_temp.expect('F09 no vote yet',pg_temp.line(y1,'P73',NULL),'0/675000/0/-675000');
  PERFORM public.set_project_projection(b,0,jsonb_build_array(jsonb_build_object('year',y1,'amount','400000'),jsonb_build_object('year',y2,'amount','600000')));
  IF public.set_project_projection(b,0,'[]')->>'status'<>'conflict' THEN RAISE EXCEPTION 'F09 conflict'; END IF;
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('F09 clerk projection',format('SELECT public.set_project_projection(%L,1,%L)',b,'[]'),'42501');
  PERFORM pg_temp.must_fail('F09 split total',format('SELECT public.set_project_votes(%L,1,%s,%L)',b,y1,'[{"vote_code":"73003","amount":"299999"}]'),'22023');
  PERFORM public.set_project_votes(b,1,y1,'[{"vote_code":"73003","amount":"100000"},{"vote_code":"73004","amount":"200000"}]');
  PERFORM pg_temp.expect('F09 vote A',pg_temp.line(y1,'P73','73003'),'0/100000/0/-100000');
  PERFORM pg_temp.expect('F09 vote B',pg_temp.line(y1,'P73','73004'),'0/200000/0/-200000');
  PERFORM pg_temp.expect('F09 MAINJ',pg_temp.line(y1,'MAINJ',NULL),'0/100000/0/-100000');
  r := public.get_project_finance(b);
  PERFORM pg_temp.expect('F09 years',(SELECT string_agg(concat_ws(':',x->>'year',x->>'projection',x->>'funding'),' ') FROM jsonb_array_elements(r->'years') x),y1||':400000.00:400000.00 '||y2||':600000.00');
  PERFORM pg_temp.expect('F09 ceiling',r->>'ceiling_cost','1000000.00');
  -- Bayaran tahun pertama 250,000 daripada satu vot; baki 650,000 dibawa.
  c2 := (public.add_finance_claim(gen_random_uuid(),b,cl||'{"amount":"250000"}')->>'id')::uuid;
  PERFORM pg_temp.act_as(pic); PERFORM public.advance_finance_claim(c2,1,'certify','250000');
  RESET ROLE; UPDATE private.finance_claims SET status='submitted' WHERE id=c2; SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(fin);
  PERFORM public.record_finance_payment(gen_random_uuid(),c2,py||jsonb_build_object('voucher_no','V3-'||tag,'vote_code','73003','gross','100000'));
  PERFORM public.record_finance_payment(gen_random_uuid(),c2,py||jsonb_build_object('voucher_no','V3-'||tag,'vote_code','73004','gross','150000'));
  PERFORM pg_temp.expect('F09 paid A',pg_temp.line(y1,'P73','73003'),'0/100000/100000/-100000');
  PERFORM pg_temp.expect('F09 paid B',pg_temp.line(y1,'P73','73004'),'0/200000/150000/-200000');
  SELECT to_jsonb(sum((x->>'committed')::numeric)) INTO r FROM jsonb_array_elements(public.get_finance_overview(y2)->'rows') x;
  PERFORM pg_temp.expect('F09 carried total',r#>>'{}','727500.00'); -- 650,000 + 77,500 projek pertama

  -- F10: kuiri memadam perakuan; PIC dimaklumkan; batal dan nombor digunakan semula.
  m := (public.add_finance_claim(gen_random_uuid(),b,cl||'{"claim_no":"IP9","amount":"1000"}')->>'id')::uuid;
  PERFORM pg_temp.act_as(pic); PERFORM public.advance_finance_claim(m,1,'certify','900');
  PERFORM pg_temp.act_as(fin);
  PERFORM pg_temp.must_fail('F10 reason',format('SELECT public.advance_finance_claim(%L,2,%L)',m,'query'),'22023');
  PERFORM public.advance_finance_claim(m,2,'query',NULL,'Invois salah');
  SELECT x INTO r FROM jsonb_array_elements(public.get_project_finance(b)->'claims') x WHERE x->>'id'=m::text;
  PERFORM pg_temp.expect('F10 query',(r->>'status')||'/'||COALESCE(r->>'amount_certified','-')||'/'||(r->>'query_reason'),'queried/-/Invois salah');
  PERFORM public.update_finance_claim(m,3,cl||'{"claim_no":"IP9","amount":"950"}');
  PERFORM public.advance_finance_claim(m,4,'resume'); PERFORM public.advance_finance_claim(m,5,'cancel',NULL,'Ditarik balik');
  PERFORM public.add_finance_claim(gen_random_uuid(),b,cl||'{"claim_no":"IP9","amount":"1000"}');
  PERFORM pg_temp.act_as(pic); PERFORM pg_temp.must_fail('F10 pic cancel',format('SELECT public.advance_finance_claim(%L,6,%L,NULL,%L)',m,'cancel','x'),'42501');

  -- F11: senarai dan carian.
  PERFORM pg_temp.act_as(head);
  IF jsonb_array_length(public.list_finance_commitments(y1,'all','rekaan',100,0)->'items')<2
     OR jsonb_array_length(public.list_finance_claims('paid','v-tiada',20,0)->'items')<>0
     OR public.list_finance_claims('all',NULL,1,0)->>'has_more'<>'true' THEN RAISE EXCEPTION 'F11 lists'; END IF;
  PERFORM pg_temp.must_fail('F11 view','SELECT public.list_finance_claims(''x'')','22023');
  PERFORM pg_temp.act_as(viewer); PERFORM pg_temp.must_fail('F11 viewer',format('SELECT public.get_project_finance(%L)',a),'42501');

  -- F12: pembatalan projek melepaskan baki komitmen apabila tiada tuntutan terbuka.
  PERFORM pg_temp.act_as(head); PERFORM public.change_project_phase(a,4,'cancelled','Ujian');
  PERFORM pg_temp.expect('F12 released',pg_temp.line(y1,'P73','73002'),'900000/186500/186500/713500');
  PERFORM pg_temp.act_as(fin); PERFORM pg_temp.must_fail('F12 closed claim',format('SELECT public.add_finance_claim(%L,%L,%L)',gen_random_uuid(),a,cl||'{"claim_no":"IP3"}'),'22023');
  RESET ROLE;
  PERFORM pg_temp.must_fail('F12 ledger','DELETE FROM private.finance_entries','42501');
  IF NOT EXISTS (SELECT 1 FROM private.notifications WHERE recipient_user_id=pic AND event_code='finance_claim_query')
     OR NOT EXISTS (SELECT 1 FROM private.finance_events WHERE project_id=a AND event='payment') THEN RAISE EXCEPTION 'F12 audit'; END IF;
END;
$test$;
ROLLBACK;
SELECT 'F01-F12 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'f6-%@example.invalid') AS fixture_accounts_remaining;
