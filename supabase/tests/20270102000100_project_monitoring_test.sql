-- Fasa 5 Pemantauan projek V1.1: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
  head uuid := gen_random_uuid(); pic uuid := gen_random_uuid(); pic2 uuid := gen_random_uuid(); clerk uuid := gen_random_uuid();
  clerk2 uuid := gen_random_uuid(); viewer uuid := gen_random_uuid(); u uuid; role_name text;
  d jsonb; c jsonb; v jsonb; r jsonb; a uuid; b uuid; vid uuid; rid uuid := gen_random_uuid(); ph uuid; pth text; tag text := 'JAINJ/SH/'||gen_random_uuid();
  today date := (now() AT TIME ZONE 'Asia/Kuala_Lumpur')::date; n integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head'; -- dipulihkan oleh ROLLBACK
  FOREACH u IN ARRAY ARRAY[head,pic,pic2,clerk,clerk2,viewer] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' WHEN clerk THEN 'administration' WHEN clerk2 THEN 'administration' WHEN viewer THEN 'viewer' ELSE 'technical_officer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','m5-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'M5 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  d := jsonb_build_object('title','Projek rekaan','budget_code','73002','kind','new','category','project','owner_agency','JAINJ','implementer','JAINJ',
    'district','Kluang','parliament',NULL,'location',NULL,'scope',NULL,'ceiling_cost','1000','fundings','[{"year":2099,"source":"P73","amount":"1000"}]'::jsonb);
  c := '{"procurement_method":null,"contractor_name":null,"contract_price":null,"award_date":null,"start_date":null,"end_date":null,"extended_end_date":null}';
  v := jsonb_build_object('kind','site_visit','visit_date',today,'attendees','A, B','note','Baik');
  SET LOCAL ROLE authenticated;

  -- M01: aplikasi lama (tanpa quotation_no) masih berfungsi dan tidak memadam nombor.
  PERFORM pg_temp.act_as(pic);
  a := (public.create_project(gen_random_uuid(),2099,d)->>'id')::uuid;
  b := (public.create_project(gen_random_uuid(),2099,d||jsonb_build_object('quotation_no','  '||tag||'   02 '))->>'id')::uuid;
  IF public.get_project(b)->>'quotation_no' <> tag||' 02' THEN RAISE EXCEPTION 'M01 quotation not normalised'; END IF;
  PERFORM public.update_project(b,1,d||'{"title":"Pinda"}');
  IF public.get_project(b)->>'quotation_no' IS NULL THEN RAISE EXCEPTION 'M01 old client erased quotation'; END IF;

  -- M02: nombor unik tanpa mengira huruf besar; carian menemuinya.
  PERFORM pg_temp.must_fail('M02 duplicate',format('SELECT public.update_project(%L,1,%L)',a,d||jsonb_build_object('quotation_no',lower(tag)||' 02')),'23505');
  PERFORM pg_temp.must_fail('M02 long',format('SELECT public.update_project(%L,1,%L)',a,d||jsonb_build_object('quotation_no',repeat('x',101))),'22023');
  IF jsonb_array_length(public.list_projects(p_search=>tag)->'items')<>1 THEN RAISE EXCEPTION 'M02 search'; END IF;

  -- M03: nombor sahaja tidak memerlukan kelulusan semula; butiran lain perlu.
  PERFORM pg_temp.act_as(head);
  PERFORM public.review_project(a,1,'approve'); PERFORM public.assign_project_pic(a,2,pic);
  PERFORM pg_temp.act_as(pic);
  PERFORM public.update_project(a,3,d||jsonb_build_object('quotation_no',tag||' 01'));
  IF public.get_project(a)->>'approval'<>'approved' THEN RAISE EXCEPTION 'M03 number reset approval'; END IF;
  PERFORM public.update_project_contract(a,4,c||jsonb_build_object('quotation_no',tag||' 03'));
  PERFORM public.update_project_contract(a,5,c||'{"contractor_name":"X"}');
  IF public.get_project(a)->>'quotation_no'<>tag||' 03' THEN RAISE EXCEPTION 'M03 contract quotation'; END IF;

  -- M04: hanya PIC projek dan Pentadbiran boleh merekod.
  FOREACH u IN ARRAY ARRAY[head,pic2,viewer] LOOP
    PERFORM pg_temp.act_as(u);
    IF public.get_project_monitoring(a)->>'can_edit'<>'false' THEN RAISE EXCEPTION 'M04 can_edit %',u; END IF;
    PERFORM pg_temp.must_fail('M04 document',format('SELECT public.set_project_document(%L,''award'',0,true)',a),'42501');
    PERFORM pg_temp.must_fail('M04 visit',format('SELECT public.add_project_visit(%L,%L,%L)',rid,a,v),'42501');
  END LOOP;
  PERFORM pg_temp.act_as(pic); -- pendaftar, tetapi bukan PIC projek b
  PERFORM pg_temp.must_fail('M04 creator not PIC',format('SELECT public.add_project_visit(%L,%L,%L)',rid,b,v),'42501');
  IF public.get_project_monitoring(a)->>'can_edit'<>'true' THEN RAISE EXCEPTION 'M04 PIC denied'; END IF;
  FOREACH u IN ARRAY ARRAY[clerk2,clerk] LOOP
    PERFORM pg_temp.act_as(u);
    IF public.get_project_monitoring(a)->>'can_edit'<>'true' OR public.get_project_monitoring(b)->>'can_edit'<>'true' THEN RAISE EXCEPTION 'M04 clerk denied'; END IF;
  END LOOP;

  -- M05: senarai semak dokumen.
  r := public.set_project_document(a,'award',0,true,'Diterima');
  IF r->>'version'<>'1' OR public.set_project_document(a,'award',0,false)->>'status'<>'conflict' THEN RAISE EXCEPTION 'M05 version'; END IF;
  r := public.get_project_monitoring(a);
  IF jsonb_array_length(r->'documents')<>3 OR r->'documents'->0->>'is_complete'<>'true' OR r->'documents'->1->>'version'<>'0' THEN RAISE EXCEPTION 'M05 list'; END IF;
  PERFORM public.set_project_document(a,'award',1,false,NULL);
  IF public.get_project_monitoring(a)->'documents'->0->>'completed_at' IS NOT NULL THEN RAISE EXCEPTION 'M05 untick'; END IF;
  PERFORM pg_temp.must_fail('M05 code',format('SELECT public.set_project_document(%L,''x'',0,true)',a),'22023');

  -- M06: lawatan; tiada tarikh akan datang, tiada pendua.
  PERFORM pg_temp.must_fail('M06 future',format('SELECT public.add_project_visit(%L,%L,%L)',rid,a,v||jsonb_build_object('visit_date',today+1)),'22023');
  PERFORM pg_temp.must_fail('M06 kind',format('SELECT public.add_project_visit(%L,%L,%L)',rid,a,v||'{"kind":"x"}'),'22023');
  vid := (public.add_project_visit(rid,a,v)->>'id')::uuid;
  IF public.add_project_visit(rid,a,v)->>'status'<>'unchanged' THEN RAISE EXCEPTION 'M06 replay'; END IF;
  PERFORM public.add_project_visit(gen_random_uuid(),a,v||'{"kind":"monitoring"}');
  PERFORM public.add_project_visit(gen_random_uuid(),a,v||'{"kind":"monitoring"}');
  IF jsonb_array_length(public.get_project_monitoring(a)->'visits')<>3 THEN RAISE EXCEPTION 'M06 repeated monitoring'; END IF;
  PERFORM public.update_project_visit(vid,1,v||'{"note":"Dipinda"}');
  IF public.update_project_visit(vid,1,v)->>'status'<>'conflict' THEN RAISE EXCEPTION 'M06 conflict'; END IF;

  -- M07: gambar mengikut RLS storan, bukan sekadar skrin.
  PERFORM pg_temp.must_fail('M07 arbitrary path','INSERT INTO storage.objects(bucket_id,name) VALUES(''upp-project-photos'',''x/y/z.jpg'')','42501');
  PERFORM pg_temp.must_fail('M07 letter bucket','INSERT INTO storage.objects(bucket_id,name) VALUES(''upp-documents'',''x.pdf'')','42501');
  r := public.reserve_project_photo(vid,'Bumbung'); ph := (r->>'id')::uuid; pth := r->>'path';
  PERFORM pg_temp.must_fail('M07 confirm early',format('SELECT public.confirm_project_photo(%L)',ph),'22023');
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('M07 other uploader',format('INSERT INTO storage.objects(bucket_id,name) VALUES(''upp-project-photos'',%L)',pth),'42501');
  PERFORM pg_temp.act_as(clerk);
  INSERT INTO storage.objects(bucket_id,name) VALUES('upp-project-photos',pth);
  PERFORM pg_temp.act_as(viewer);
  SELECT count(*) INTO n FROM storage.objects WHERE name=pth;
  IF n<>0 THEN RAISE EXCEPTION 'M07 pending photo visible'; END IF;
  PERFORM pg_temp.act_as(clerk);
  PERFORM public.confirm_project_photo(ph);
  PERFORM pg_temp.act_as(viewer);
  SELECT count(*) INTO n FROM storage.objects WHERE name=pth;
  IF n<>1 OR jsonb_array_length(public.get_project_monitoring(a)->'visits')<>3 THEN RAISE EXCEPTION 'M07 ready photo hidden'; END IF;
  n := 0;
  BEGIN
    DELETE FROM storage.objects WHERE name=pth;
    GET DIAGNOSTICS n = ROW_COUNT;
  EXCEPTION WHEN insufficient_privilege THEN NULL; -- Supabase boleh menghalang DELETE terus
  END;
  IF n<>0 THEN RAISE EXCEPTION 'M07 viewer deleted photo'; END IF;
  PERFORM pg_temp.must_fail('M07 viewer remove',format('SELECT public.remove_project_photo(%L)',ph),'42501');
  PERFORM pg_temp.act_as(NULL);
  SELECT count(*) INTO n FROM storage.objects WHERE bucket_id='upp-project-photos';
  IF n<>0 THEN RAISE EXCEPTION 'M07 photo without session'; END IF;

  -- M08: had 12 gambar setiap lawatan; gambar dibuang hilang daripada semua.
  PERFORM pg_temp.act_as(clerk);
  FOR n IN 1..11 LOOP PERFORM public.reserve_project_photo(vid); END LOOP;
  PERFORM pg_temp.must_fail('M08 limit',format('SELECT public.reserve_project_photo(%L)',vid),'54000');
  PERFORM public.remove_project_photo(ph);
  PERFORM pg_temp.act_as(viewer);
  SELECT count(*) INTO n FROM storage.objects WHERE name=pth;
  IF n<>0 THEN RAISE EXCEPTION 'M08 removed photo visible'; END IF;
  PERFORM pg_temp.act_as(clerk);
  BEGIN
    DELETE FROM storage.objects WHERE name=pth; -- API storan memadam fail; dalam SQL terus ia mungkin dihalang
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  -- M09: projek dibatalkan: rekod kekal dibaca, tiada pindaan, nombor boleh digunakan semula.
  PERFORM pg_temp.act_as(head); PERFORM public.change_project_phase(a,6,'cancelled','Ujian');
  PERFORM pg_temp.act_as(pic);
  IF public.get_project_monitoring(a)->>'can_edit'<>'false' THEN RAISE EXCEPTION 'M09 closed edit'; END IF;
  PERFORM pg_temp.must_fail('M09 visit',format('SELECT public.add_project_visit(%L,%L,%L)',gen_random_uuid(),a,v),'42501');
  PERFORM public.update_project(b,2,d||jsonb_build_object('quotation_no',tag||' 03'));
  RESET ROLE;
  IF NOT EXISTS (SELECT 1 FROM private.project_events WHERE project_id=a AND event='photo') THEN RAISE EXCEPTION 'M09 audit'; END IF;
END;
$test$;
ROLLBACK;
SELECT 'M01-M09 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'm5-%@example.invalid') AS fixture_accounts_remaining;
