-- Fasa 5 Projek V1: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
  head uuid := gen_random_uuid(); mgr uuid := gen_random_uuid(); pic uuid := gen_random_uuid(); pic2 uuid := gen_random_uuid();
  clerk uuid := gen_random_uuid(); fin uuid := gen_random_uuid(); viewer uuid := gen_random_uuid(); support uuid := gen_random_uuid();
  u uuid; role_name text; rid uuid := gen_random_uuid(); d jsonb; c jsonb; r jsonb; a uuid; b uuid; ref1 text; cur jsonb; n integer; before jsonb;
  today date := (now() AT TIME ZONE 'Asia/Kuala_Lumpur')::date;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head'; -- dipulihkan oleh ROLLBACK
  FOREACH u IN ARRAY ARRAY[head,mgr,pic,pic2,clerk,fin,viewer,support] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' WHEN mgr THEN 'management' WHEN clerk THEN 'administration' WHEN fin THEN 'finance'
      WHEN viewer THEN 'viewer' WHEN support THEN 'operational_support' ELSE 'technical_officer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','p5-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'P5 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := jsonb_build_object('title','Projek rekaan bumbung','budget_code','73002','kind','new','category','project','owner_agency','JAINJ',
    'implementer','JAINJ','district','Kluang','parliament','Sembrong','location','Sekolah rekaan','scope',E'Baris satu\nBaris dua','ceiling_cost','250000.50',
    'fundings',jsonb_build_array(jsonb_build_object('year',2099,'source','P73','amount','100000.25'),jsonb_build_object('year',2099,'source','LKWA','amount','50000')));
  c := jsonb_build_object('procurement_method','quotation','contractor_name','Syarikat Rekaan','contract_price','240000','award_date',(today-20)::text,
    'start_date',(today-10)::text,'end_date',(today-1)::text,'extended_end_date',NULL);
  SET LOCAL ROLE authenticated;

  PERFORM pg_temp.must_fail('P01 table','SELECT 1 FROM private.projects','42501');
  PERFORM pg_temp.act_as(NULL);
  PERFORM pg_temp.must_fail('P01 no session','SELECT public.list_projects()','42501');

  -- P02: hanya Pegawai Teknikal dan Pentadbiran mendaftar.
  FOREACH u IN ARRAY ARRAY[head,mgr,fin,viewer,support] LOOP
    PERFORM pg_temp.act_as(u);
    PERFORM pg_temp.must_fail('P02 create '||u,format('SELECT public.create_project(%L,2099,%L)',rid,d),'42501');
  END LOOP;

  -- P03: input tidak sah, sumber pendua, jumlah medan tidak lengkap.
  PERFORM pg_temp.act_as(pic);
  IF public.get_project_summary()->>'can_create'<>'true' THEN RAISE EXCEPTION 'P03 can_create'; END IF;
  PERFORM pg_temp.must_fail('P03 money',format('SELECT public.create_project(%L,2099,%L)',rid,d||'{"ceiling_cost":"1,000"}'),'22023');
  PERFORM pg_temp.must_fail('P03 negative',format('SELECT public.create_project(%L,2099,%L)',rid,d||'{"ceiling_cost":"-1"}'),'22023');
  PERFORM pg_temp.must_fail('P03 district',format('SELECT public.create_project(%L,2099,%L)',rid,d||'{"district":"Lain"}'),'22023');
  PERFORM pg_temp.must_fail('P03 missing',format('SELECT public.create_project(%L,2099,%L)',rid,d-'scope'),'22023');
  PERFORM pg_temp.must_fail('P03 source',format('SELECT public.create_project(%L,2099,%L)',rid,d||'{"fundings":[{"year":2099,"source":"X","amount":"1"}]}'),'22023');
  PERFORM pg_temp.must_fail('P03 duplicate',format('SELECT public.create_project(%L,2099,%L)',rid,d||'{"fundings":[{"year":2099,"source":"P73","amount":"1"},{"year":2099,"source":"P73","amount":"2"}]}'),'22023');
  PERFORM pg_temp.must_fail('P03 none',format('SELECT public.create_project(%L,2099,%L)',rid,d||'{"fundings":[]}'),'22023');

  -- P04: daftar, ulang tanpa pendua, nombor berturutan.
  r := public.create_project(rid,2099,d); a := (r->>'id')::uuid;
  IF public.create_project(rid,2099,d)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'P04 replay'; END IF;
  r := public.get_project(a); ref1 := r->>'reference_no';
  IF ref1 !~ '^UPP/2099/[0-9]{3,}$' OR r->>'ceiling_cost'<>'250000.50' OR r->'fundings'->1->>'amount'<>'100000.25'
     OR r->>'approval'<>'pending' OR r->'actions'<>'["edit","note"]'::jsonb THEN RAISE EXCEPTION 'P04 record %',r; END IF;
  PERFORM pg_temp.act_as(clerk);
  r := public.create_project(gen_random_uuid(),2099,d||'{"title":"Projek kedua","implementer":"JKR"}'); b := (r->>'id')::uuid;
  IF split_part(public.get_project(b)->>'reference_no','/',3)::int <> split_part(ref1,'/',3)::int+1 THEN RAISE EXCEPTION 'P04 numbering'; END IF;

  -- P05: Kewangan, Pemerhati dan Pegawai Teknikal lain boleh lihat tetapi tiada tindakan.
  FOREACH u IN ARRAY ARRAY[fin,viewer,pic2] LOOP
    PERFORM pg_temp.act_as(u);
    IF public.get_project(a)->'actions'<>'[]'::jsonb THEN RAISE EXCEPTION 'P05 actions for %',u; END IF;
    PERFORM pg_temp.must_fail('P05 update',format('SELECT public.update_project(%L,1,%L)',a,d),'42501');
    PERFORM pg_temp.must_fail('P05 approve',format('SELECT public.review_project(%L,1,''approve'')',a),'42501');
  END LOOP;

  -- P06: kontrak dan status dikunci sebelum kelulusan; pendaftar tidak boleh meluluskan.
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('P06 contract',format('SELECT public.update_project_contract(%L,1,%L)',a,c),'42501');
  PERFORM pg_temp.must_fail('P06 phase',format('SELECT public.change_project_phase(%L,1,''in_progress'')',a),'42501');
  PERFORM pg_temp.must_fail('P06 approve',format('SELECT public.review_project(%L,1,''approve'')',a),'42501');

  -- P07: Pengurusan memulangkan, pendaftar membetulkan, Ketua Unit meluluskan.
  PERFORM pg_temp.act_as(mgr);
  PERFORM pg_temp.must_fail('P07 reason',format('SELECT public.review_project(%L,1,''return'')',a),'22023');
  PERFORM public.review_project(a,1,'return','Semak siling');
  PERFORM pg_temp.must_fail('P07 mgmt PIC',format('SELECT public.assign_project_pic(%L,2,%L)',a,pic),'42501');
  PERFORM pg_temp.act_as(pic);
  r := public.update_project(a,2,d||'{"ceiling_cost":"260000"}');
  IF r->>'version'<>'3' OR public.get_project(a)->>'approval'<>'pending' THEN RAISE EXCEPTION 'P07 resubmit'; END IF;
  IF public.update_project(a,2,d)->>'status'<>'conflict' THEN RAISE EXCEPTION 'P07 conflict'; END IF;
  PERFORM pg_temp.act_as(head);
  PERFORM public.review_project(a,3,'approve');

  -- P08: hanya Ketua Unit menetapkan PIC; PIC mesti Pegawai Teknikal.
  IF public.list_project_pics()::text NOT LIKE '%'||pic2||'%' OR public.list_project_pics()::text LIKE '%'||viewer||'%' THEN RAISE EXCEPTION 'P08 PIC list'; END IF;
  PERFORM pg_temp.must_fail('P08 viewer PIC',format('SELECT public.assign_project_pic(%L,4,%L)',a,viewer),'22023');
  PERFORM public.assign_project_pic(a,4,pic2);
  PERFORM pg_temp.act_as(pic2);
  IF public.get_project(a)->'actions'<>'["phase","edit","contract","note"]'::jsonb THEN RAISE EXCEPTION 'P08 PIC actions %',public.get_project(a)->'actions'; END IF;

  -- P09: kontrak, status dan kemajuan; siap memerlukan 100%.
  PERFORM pg_temp.must_fail('P09 dates',format('SELECT public.update_project_contract(%L,5,%L)',a,c||jsonb_build_object('end_date',(today-30)::text)),'22023');
  PERFORM pg_temp.must_fail('P09 extension',format('SELECT public.update_project_contract(%L,5,%L)',a,c||jsonb_build_object('end_date',NULL,'extended_end_date',today::text)),'22023');
  PERFORM public.update_project_contract(a,5,c);
  PERFORM public.change_project_phase(a,6,'in_progress');
  IF public.get_project(a)->>'is_late'<>'true' OR (public.get_project_summary()->>'late')::int<1 THEN RAISE EXCEPTION 'P09 late'; END IF;
  PERFORM public.update_project_contract(a,7,c||jsonb_build_object('extended_end_date',(today+30)::text));
  IF public.get_project(a)->>'is_late'<>'false' THEN RAISE EXCEPTION 'P09 extension ignored'; END IF;
  PERFORM public.update_project_progress(a,8,60,'Bumbung dipasang');
  PERFORM pg_temp.must_fail('P09 early completion',format('SELECT public.change_project_phase(%L,9,''completed'')',a),'42501');
  PERFORM public.update_project_progress(a,9,100);
  PERFORM public.change_project_phase(a,10,'completed');
  PERFORM pg_temp.must_fail('P09 PIC close',format('SELECT public.change_project_phase(%L,11,''closed'')',a),'42501');

  -- P10: pindaan selepas lulus memerlukan semakan semula, tetapi kerja tidak terhenti.
  before := public.get_project(a);
  PERFORM public.update_project(a,11,d||'{"ceiling_cost":"270000"}');
  r := public.get_project(a);
  IF r->>'approval'<>'pending' OR NOT r->'actions' ? 'contract' OR r->>'phase'<>'completed' THEN RAISE EXCEPTION 'P10 amendment'; END IF;
  PERFORM pg_temp.act_as(head);
  PERFORM public.review_project(a,12,'approve');
  PERFORM public.change_project_phase(a,13,'closed');
  r := public.get_project(a);
  IF r->'actions'<>'[]'::jsonb OR r->'phase_options'<>'[]'::jsonb THEN RAISE EXCEPTION 'P10 closed actions'; END IF;
  PERFORM pg_temp.act_as(clerk);
  PERFORM pg_temp.must_fail('P10 closed edit',format('SELECT public.update_project(%L,14,%L)',a,d),'42501');

  -- P11: Pentadbiran mengemas kini mana-mana projek; batal perlu sebab.
  PERFORM public.update_project(b,1,d||'{"title":"Projek kedua dipinda","implementer":"JKR"}');
  PERFORM pg_temp.act_as(mgr); PERFORM public.review_project(b,2,'approve');
  PERFORM pg_temp.must_fail('P11 cancel reason',format('SELECT public.change_project_phase(%L,3,''cancelled'')',b),'22023');

  -- P12: penapis, halaman dan carian.
  r := public.list_projects(p_year=>2099,p_limit=>1); cur := r->'next_cursor';
  IF r->'items'->0->>'id'<>b::text OR r->>'has_more'<>'true' THEN RAISE EXCEPTION 'P12 page one'; END IF;
  r := public.list_projects(p_year=>2099,p_limit=>1,p_before_created_at=>(cur->>'created_at')::timestamptz,p_before_id=>(cur->>'id')::uuid);
  IF r->'items'->0->>'id'<>a::text THEN RAISE EXCEPTION 'P12 page two'; END IF;
  IF jsonb_array_length(public.list_projects(p_year=>2099,p_implementer=>'JKR')->'items')<>1
     OR jsonb_array_length(public.list_projects(p_year=>2099,p_source=>'LKWA')->'items')<>2
     OR jsonb_array_length(public.list_projects(p_year=>2099,p_source=>'MAINJ')->'items')<>0
     OR jsonb_array_length(public.list_projects(p_year=>2099,p_search=>'syarikat rekaan')->'items')<>1
     OR jsonb_array_length(public.list_projects(p_year=>2099,p_view=>'active')->'items')<>1 THEN RAISE EXCEPTION 'P12 filters'; END IF;
  PERFORM pg_temp.must_fail('P12 source','SELECT public.list_projects(p_source=>''X'')','22023');
  RESET ROLE;

  -- P13: notifikasi tepat dan umum; audit kekal; peranan asas tidak berubah.
  SELECT count(*) INTO n FROM private.notifications WHERE recipient_user_id=pic2 AND event_code='project_pic_assigned';
  IF n<>1 OR EXISTS (SELECT 1 FROM private.notifications WHERE recipient_user_id IN (head,mgr,pic,pic2,clerk) AND message ILIKE '%rekaan%') THEN RAISE EXCEPTION 'P13 notifications'; END IF;
  IF NOT EXISTS (SELECT 1 FROM private.project_events WHERE project_id=a AND event='updated' AND changes->'ceiling_cost'='[260000.00,270000]'::jsonb) THEN RAISE EXCEPTION 'P13 audit values'; END IF;
  PERFORM pg_temp.must_fail('P13 event delete','DELETE FROM private.project_events','42501');
  PERFORM pg_temp.must_fail('P13 project delete','DELETE FROM private.projects','42501');
  IF (SELECT count(*) FROM public.role_permission_assignments)<>154 THEN RAISE EXCEPTION 'P13 RBAC changed'; END IF;
END;
$test$;
ROLLBACK;
SELECT 'P01-P13 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'p5-%@example.invalid') AS fixture_accounts_remaining;
