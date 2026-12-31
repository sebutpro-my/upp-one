-- Fasa 4 Tugasan V1: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $guard$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
END;
$guard$;

-- Tukar pengguna semasa untuk ujian. Skema sementara, hilang selepas ROLLBACK.
CREATE FUNCTION pg_temp.act_as(p_user uuid) RETURNS void LANGUAGE plpgsql AS $fn$
DECLARE c text;
BEGIN
  c := CASE WHEN p_user IS NULL THEN '{}' ELSE jsonb_build_object('sub',p_user,'role','authenticated','session_id',p_user,
    'amr',jsonb_build_array(jsonb_build_object('method','password')))::text END;
  PERFORM set_config('request.jwt.claims',c,true);
  PERFORM set_config('request.jwt.claim',c,true);
  PERFORM set_config('request.jwt.claim.sub',COALESCE(p_user::text,''),true);
  PERFORM set_config('request.jwt.claim.role',CASE WHEN p_user IS NULL THEN '' ELSE 'authenticated' END,true);
END;
$fn$;
-- Jalankan satu arahan dan pastikan SQLSTATE yang dijangka dikembalikan.
CREATE FUNCTION pg_temp.must_fail(p_label text, p_sql text, p_state text) RETURNS void LANGUAGE plpgsql AS $fn$
DECLARE v_state text;
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    v_state := SQLSTATE;
  END;
  IF v_state IS DISTINCT FROM p_state THEN
    RAISE EXCEPTION '%: expected %, got %', p_label, p_state, COALESCE(v_state,'success');
  END IF;
END;
$fn$;
GRANT EXECUTE ON FUNCTION pg_temp.act_as(uuid), pg_temp.must_fail(text,text,text) TO authenticated;

DO $test$
DECLARE
  head uuid := gen_random_uuid(); mgr uuid := gen_random_uuid(); pic uuid := gen_random_uuid();
  pic2 uuid := gen_random_uuid(); clerk uuid := gen_random_uuid(); viewer uuid := gen_random_uuid();
  u uuid; role_name text; rid uuid := gen_random_uuid(); rid2 uuid := gen_random_uuid();
  today date := (now() AT TIME ZONE 'Asia/Kuala_Lumpur')::date;
  d jsonb; r jsonb; tid uuid; tid2 uuid; v bigint; cur jsonb; n integer; code text; f record;
BEGIN
  -- Hanya seorang unit_head dibenarkan; pemegang sebenar dipulihkan oleh ROLLBACK.
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head';
  FOREACH u IN ARRAY ARRAY[head,mgr,pic,pic2,clerk,viewer] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' WHEN mgr THEN 'management' WHEN clerk THEN 'administration'
      WHEN viewer THEN 'viewer' ELSE 'technical_officer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','t4-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'T4 '||role_name,'pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at)
    VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  UPDATE public.staff_profiles SET full_name='T4 PIC Kedua' WHERE user_id=pic2;

  -- T01: hanya authenticated boleh memanggil RPC; tiada akses terus ke table.
  FOR f IN SELECT p.oid FROM pg_proc p JOIN pg_namespace ns ON ns.oid=p.pronamespace WHERE ns.nspname='public' AND p.proname IN
    ('list_tasks','get_task_summary','get_task','list_task_assignees','create_task','update_task','reassign_task','update_task_progress','submit_task','review_task','cancel_task','add_task_note') LOOP
    IF NOT has_function_privilege('authenticated',f.oid,'EXECUTE') OR has_function_privilege('anon',f.oid,'EXECUTE')
       OR has_function_privilege('service_role',f.oid,'EXECUTE') THEN RAISE EXCEPTION 'T01 RPC grants incorrect'; END IF;
  END LOOP;

  SET LOCAL ROLE authenticated;
  PERFORM pg_temp.must_fail('T01 direct table read','SELECT 1 FROM private.tasks','42501');

  -- T02: tanpa sesi.
  PERFORM pg_temp.act_as(NULL);
  PERFORM pg_temp.must_fail('T02 list','SELECT public.list_tasks()','42501');
  PERFORM pg_temp.must_fail('T02 create',format('SELECT public.create_task(%L,%L)',rid,'{}'),'42501');

  -- T03: hanya Ketua Unit mencipta tugasan.
  d := jsonb_build_object('title','Tugasan rekaan','description','Butiran','assignee_user_id',pic,'priority','urgent','due_date',today+3);
  FOREACH u IN ARRAY ARRAY[mgr,pic,clerk,viewer] LOOP
    PERFORM pg_temp.act_as(u);
    PERFORM pg_temp.must_fail('T03 create by '||u,format('SELECT public.create_task(%L,%L)',rid,d),'42501');
  END LOOP;

  -- T04: senarai PIC mengecualikan pelulus, pengurusan dan pemerhati.
  PERFORM pg_temp.act_as(head);
  r := public.list_task_assignees();
  IF r::text NOT LIKE '%'||pic||'%' OR r::text NOT LIKE '%'||clerk||'%' OR r::text LIKE '%'||head||'%'
     OR r::text LIKE '%'||mgr||'%' OR r::text LIKE '%'||viewer||'%' THEN RAISE EXCEPTION 'T04 assignee list incorrect'; END IF;

  -- T05: input tidak sah.
  PERFORM pg_temp.must_fail('T05 past date',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('due_date',today-1)),'22023');
  PERFORM pg_temp.must_fail('T05 bad date',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('due_date','2027-02-30')),'22023');
  PERFORM pg_temp.must_fail('T05 blank title',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('title','  ')),'22023');
  PERFORM pg_temp.must_fail('T05 self',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('assignee_user_id',head)),'22023');
  PERFORM pg_temp.must_fail('T05 viewer PIC',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('assignee_user_id',viewer)),'22023');
  PERFORM pg_temp.must_fail('T05 unknown key',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('status','completed')),'22023');

  -- T06: cipta dan ulang permintaan sama tanpa pendua.
  r := public.create_task(rid,d);
  tid := (r->>'id')::uuid; v := (r->>'version')::bigint;
  IF r->>'status'<>'created' OR v<>1 THEN RAISE EXCEPTION 'T06 create failed'; END IF;
  r := public.create_task(rid,d);
  IF r->>'status'<>'unchanged' OR r->>'id'<>tid::text THEN RAISE EXCEPTION 'T06 replay duplicated'; END IF;
  PERFORM pg_temp.must_fail('T06 key reuse',format('SELECT public.create_task(%L,%L)',rid,d||jsonb_build_object('title','Lain')),'22023');
  r := public.get_task(tid);
  IF r->'actions' <> '["edit","reassign","note","cancel"]'::jsonb OR r->>'is_overdue'<>'false' THEN RAISE EXCEPTION 'T06 head actions %',r->'actions'; END IF;

  -- T07: akses baca mengikut skop.
  PERFORM pg_temp.act_as(pic2);
  PERFORM pg_temp.must_fail('T07 other PIC',format('SELECT public.get_task(%L)',tid),'P0002');
  IF jsonb_array_length(public.list_tasks()->'items')<>0 THEN RAISE EXCEPTION 'T07 other PIC sees task'; END IF;
  PERFORM pg_temp.act_as(viewer);
  PERFORM pg_temp.must_fail('T07 viewer',format('SELECT public.get_task(%L)',tid),'P0002');
  PERFORM pg_temp.act_as(mgr);
  IF public.get_task(tid)->'actions' <> '["reassign","note"]'::jsonb THEN RAISE EXCEPTION 'T07 management actions'; END IF;
  PERFORM pg_temp.act_as(pic);
  r := public.get_task(tid);
  IF r->'actions' <> '["progress","submit","note"]'::jsonb OR r->>'is_mine'<>'true' THEN RAISE EXCEPTION 'T07 PIC actions'; END IF;

  -- T08: PIC mengemas kini kemajuan; versi lama menjadi konflik.
  PERFORM pg_temp.must_fail('T08 range',format('SELECT public.update_task_progress(%L,1,101)',tid),'22023');
  PERFORM pg_temp.must_fail('T08 approve own',format('SELECT public.review_task(%L,1,''approve'')',tid),'42501');
  PERFORM pg_temp.must_fail('T08 cancel',format('SELECT public.cancel_task(%L,1,''x'')',tid),'42501');
  PERFORM pg_temp.must_fail('T08 edit',format('SELECT public.update_task(%L,1,''{"title":"x"}'')',tid),'42501');
  r := public.update_task_progress(tid,1,40,'Separuh siap');
  IF r->>'status'<>'updated' OR r->>'version'<>'2' THEN RAISE EXCEPTION 'T08 progress'; END IF;
  r := public.update_task_progress(tid,1,50,NULL);
  IF r->>'status'<>'conflict' OR r->>'version'<>'2' THEN RAISE EXCEPTION 'T08 conflict missing'; END IF;

  -- T09: hantar perlu catatan, kemudian dikunci daripada PIC.
  PERFORM pg_temp.must_fail('T09 note',format('SELECT public.submit_task(%L,2,''  '')',tid),'22023');
  r := public.submit_task(tid,2,'Siap');
  IF r->>'version'<>'3' OR public.get_task(tid)->'actions'<>'["note"]'::jsonb THEN RAISE EXCEPTION 'T09 submit'; END IF;
  PERFORM pg_temp.must_fail('T09 locked',format('SELECT public.update_task_progress(%L,3,90)',tid),'42501');

  -- T10: pengurusan boleh memulangkan tetapi tidak boleh mengesahkan.
  PERFORM pg_temp.act_as(mgr);
  PERFORM pg_temp.must_fail('T10 mgmt approve',format('SELECT public.review_task(%L,3,''approve'')',tid),'42501');
  PERFORM pg_temp.must_fail('T10 reason',format('SELECT public.review_task(%L,3,''return'')',tid),'22023');
  r := public.review_task(tid,3,'return','Lengkapkan laporan');
  IF r->>'version'<>'4' THEN RAISE EXCEPTION 'T10 return'; END IF;

  -- T11: kitaran kedua dan pengesahan Ketua Unit; rekod tertutup dikunci.
  PERFORM pg_temp.act_as(pic);
  r := public.submit_task(tid,4,'Laporan dilengkapkan');
  PERFORM pg_temp.act_as(head);
  r := public.review_task(tid,5,'approve');
  r := public.get_task(tid);
  IF r->>'status'<>'completed' OR r->>'progress'<>'100' OR r->>'closed_at' IS NULL OR r->'actions'<>'[]'::jsonb
     OR r->>'events_total'<>'6' OR r->'events'->0->>'event'<>'completed' THEN RAISE EXCEPTION 'T11 completion %',r; END IF;
  PERFORM pg_temp.must_fail('T11 closed',format('SELECT public.cancel_task(%L,6,''x'')',tid),'42501');

  -- T12: serah semula menamatkan akses PIC lama; sunting dan batal.
  r := public.create_task(rid2,d||jsonb_build_object('title','Tugasan kedua','priority','normal'));
  tid2 := (r->>'id')::uuid;
  r := public.update_task(tid2,1,jsonb_build_object('due_date',today+5,'priority','critical'));
  IF r->>'version'<>'2' THEN RAISE EXCEPTION 'T12 edit'; END IF;
  r := public.update_task(tid2,2,jsonb_build_object('priority','critical'));
  IF r->>'status'<>'unchanged' THEN RAISE EXCEPTION 'T12 unchanged'; END IF;
  r := public.reassign_task(tid2,2,pic2,'Tukar PIC');
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('T12 former PIC',format('SELECT public.get_task(%L)',tid2),'P0002');
  PERFORM pg_temp.act_as(pic2);
  r := public.add_task_note(tid2,3,'Diterima');
  IF r->>'version'<>'4' THEN RAISE EXCEPTION 'T12 note'; END IF;

  -- T13: penapis, halaman dan ringkasan.
  PERFORM pg_temp.act_as(head);
  r := public.list_tasks(p_limit=>1);
  cur := r->'next_cursor';
  IF r->>'has_more'<>'true' OR r->'items'->0->>'id'<>tid2::text THEN RAISE EXCEPTION 'T13 page one'; END IF;
  r := public.list_tasks(p_limit=>1,p_before_created_at=>(cur->>'created_at')::timestamptz,p_before_id=>(cur->>'id')::uuid);
  IF r->'items'->0->>'id'<>tid::text THEN RAISE EXCEPTION 'T13 page two'; END IF;
  IF jsonb_array_length(public.list_tasks(p_search=>'pic kedua')->'items')<>1
     OR public.list_tasks(p_scope=>'open')->'items'->0->>'id'<>tid2::text
     OR jsonb_array_length(public.list_tasks(p_scope=>'mine')->'items')<>0
     OR jsonb_array_length(public.list_tasks(p_overdue_only=>true)->'items')<>0 THEN RAISE EXCEPTION 'T13 filters'; END IF;
  PERFORM pg_temp.must_fail('T13 limit','SELECT public.list_tasks(p_limit=>101)','22023');
  r := public.get_task_summary();
  IF (r->>'open')::int<1 OR (r->>'completed')::int<1 THEN RAISE EXCEPTION 'T13 summary'; END IF;
  r := public.cancel_task(tid2,4,'Tidak diperlukan');
  RESET ROLE;

  -- T14: notifikasi tepat, tanpa tajuk tugasan, dan PIC lama tanpa ID rekod.
  SELECT count(*) INTO n FROM private.notifications WHERE recipient_user_id=pic;
  -- Tugasan 1: ditetapkan, dikembalikan, selesai. Tugasan 2: ditetapkan, dikemas kini, diserahkan.
  IF n<>6 THEN RAISE EXCEPTION 'T14 PIC notification count %',n; END IF;
  SELECT count(*) INTO n FROM private.notifications WHERE recipient_user_id=head AND event_code='task_submitted';
  IF n<>2 THEN RAISE EXCEPTION 'T14 head notification count %',n; END IF;
  IF EXISTS (SELECT 1 FROM private.notifications WHERE recipient_user_id IN (pic,pic2,head,mgr) AND (message LIKE '%rekaan%' OR message LIKE '%laporan%'))
     OR EXISTS (SELECT 1 FROM private.notifications WHERE event_code='task_unassigned' AND recipient_user_id=pic AND source_record_id IS NOT NULL)
     THEN RAISE EXCEPTION 'T14 notification content'; END IF;

  -- T15: tugasan melepasi tarikh akhir dikira lewat sehingga dihantar.
  INSERT INTO private.tasks(title,due_date,assignee_user_id,created_by,request_id,request_payload)
  VALUES('Lewat',today-1,pic,head,gen_random_uuid(),'{}') RETURNING id INTO tid2;
  SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(pic);
  IF public.list_tasks(p_overdue_only=>true)->'items'->0->>'id'<>tid2::text OR public.get_task_summary()->>'overdue'<>'1' THEN RAISE EXCEPTION 'T15 overdue'; END IF;
  r := public.submit_task(tid2,1,'Siap');
  IF public.get_task_summary()->>'overdue'<>'0' THEN RAISE EXCEPTION 'T15 submitted overdue'; END IF;
  RESET ROLE;

  -- T16: rekod audit dan tugasan tidak boleh dipadam atau diubah.
  PERFORM pg_temp.must_fail('T16 event update','UPDATE private.task_events SET note=''x''','42501');
  PERFORM pg_temp.must_fail('T16 event delete','DELETE FROM private.task_events','42501');
  PERFORM pg_temp.must_fail('T16 task delete','DELETE FROM private.tasks','42501');
  PERFORM pg_temp.must_fail('T16 reopen',format('UPDATE private.tasks SET status=''assigned'' WHERE id=%L',tid),'22023');

  -- T17: akaun digantung terus hilang akses.
  UPDATE public.user_access_profiles SET status='suspended' WHERE user_id=pic;
  SET LOCAL ROLE authenticated;
  PERFORM pg_temp.act_as(pic);
  PERFORM pg_temp.must_fail('T17 suspended','SELECT public.list_tasks()','42501');
  RESET ROLE;
END;
$test$;
ROLLBACK;
SELECT 'T01-T17 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 't4-%@example.invalid') AS fixture_accounts_remaining;
