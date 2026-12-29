-- E2: STAGING ONLY. Synthetic fixtures, all rolled back.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
DO $test$
DECLARE
    pic uuid := gen_random_uuid();
    other_pic uuid := gen_random_uuid();
    manager uuid := gen_random_uuid();
    pic_session uuid := gen_random_uuid();
    other_session uuid := gen_random_uuid();
    manager_session uuid := gen_random_uuid();
    parent uuid := gen_random_uuid();
    active_parent uuid := gen_random_uuid();
    own_first uuid := gen_random_uuid();
    own_second uuid := gen_random_uuid();
    other_completed uuid := gen_random_uuid();
    own_pending uuid := gen_random_uuid();
    u uuid; sid uuid; r jsonb; cursor jsonb;
    fn constant text := 'public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)';
BEGIN
    IF NOT EXISTS(SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
       OR EXISTS(SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
        RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
    END IF;
    IF NOT has_function_privilege('authenticated',fn,'EXECUTE')
       OR has_function_privilege('anon',fn,'EXECUTE')
       OR has_function_privilege('service_role',fn,'EXECUTE') THEN
        RAISE EXCEPTION 'E01 RPC grants incorrect';
    END IF;
    PERFORM set_config('request.jwt.claims','{}',true);
    PERFORM set_config('request.jwt.claim','{}',true);
    PERFORM set_config('request.jwt.claim.sub','',true);
    FOREACH u IN ARRAY ARRAY[pic,other_pic,manager] LOOP
        sid := CASE u WHEN pic THEN pic_session WHEN other_pic THEN other_session ELSE manager_session END;
        INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
        VALUES(u,'authenticated','authenticated','e2-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
        INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
        INSERT INTO public.user_role_assignments(user_id,role_code)
        VALUES(u,CASE WHEN u=manager THEN 'management' ELSE 'technical_officer' END);
        INSERT INTO public.staff_profiles(user_id,full_name,position_code)
        VALUES(u,'E2 fixture',CASE WHEN u=manager THEN 'ppp' ELSE 'pj' END);
        INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at)
        VALUES(u,now()-interval '2 days',now()-interval '1 day');
        INSERT INTO auth.sessions(id,user_id,created_at,updated_at)
        VALUES(sid,u,now()-interval '1 hour',now()-interval '1 hour');
    END LOOP;

    INSERT INTO private.correspondence(id,direction,registration_number,subject,sender,recipient,
        received_date,visibility,status,created_by)
    VALUES(parent,'incoming','E2/'||parent::text,'E2 RESTRICTED SECRET','Fixture','Fixture',current_date,'restricted','in_progress',manager),
          (active_parent,'incoming','E2/'||active_parent::text,'Active fixture','Fixture','Fixture',current_date,'restricted','in_progress',manager);
    INSERT INTO private.correspondence_assignments(id,correspondence_id,assignee_user_id,assigned_by,
        instruction,status,resolution_notes,closed_at,closed_by,created_at)
    VALUES(own_first,parent,pic,manager,'SECRET INSTRUCTION','completed','OWN FIRST',now()-interval '5 minutes',pic,now()-interval '1 day'),
          (own_second,parent,pic,manager,'SECRET INSTRUCTION','completed','OWN SECOND',now()-interval '1 minute',pic,now()-interval '1 day'),
          (other_completed,parent,other_pic,manager,'OTHER INSTRUCTION','completed','OTHER SECRET',now()-interval '2 minutes',other_pic,now()-interval '1 day'),
          (own_pending,active_parent,pic,manager,'ACTIVE INSTRUCTION','pending',NULL,NULL,NULL,now()-interval '1 day');

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',pic,'role','authenticated','session_id',pic_session,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
    PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims'),true);
    PERFORM set_config('request.jwt.claim.sub',pic::text,true);
    PERFORM set_config('request.jwt.claim.role','authenticated',true);
    SET LOCAL ROLE authenticated;

    r := public.list_my_completed_correspondence_assignments(1);
    IF jsonb_array_length(r->'items') <> 1 OR r->>'has_more' IS DISTINCT FROM 'true'
       OR r->'items'->0->>'assignment_id' IS DISTINCT FROM own_second::text
       OR r->'items'->0->>'resolution_notes' IS DISTINCT FROM 'OWN SECOND' THEN
        RAISE EXCEPTION 'E02 newest owned completed row not returned';
    END IF;
    cursor := r->'next_cursor';
    r := public.list_my_completed_correspondence_assignments(1,(cursor->>'created_at')::timestamptz,(cursor->>'id')::uuid);
    IF jsonb_array_length(r->'items') <> 1 OR r->>'has_more' IS DISTINCT FROM 'false'
       OR r->'items'->0->>'assignment_id' IS DISTINCT FROM own_first::text THEN
        RAISE EXCEPTION 'E03 cursor should return own older receipt only';
    END IF;
    r := public.list_my_completed_correspondence_assignments();
    IF jsonb_array_length(r->'items') <> 2 OR EXISTS (
       SELECT 1 FROM jsonb_array_elements(r->'items') AS row_data(item)
       CROSS JOIN LATERAL jsonb_object_keys(row_data.item) AS k(key)
       WHERE k.key NOT IN ('assignment_id','assigned_at','completed_at','due_date','resolution_notes')
    ) OR r::text LIKE '%SECRET%' OR r::text LIKE '%'||parent::text||'%' OR r::text LIKE '%'||other_completed::text||'%' THEN
        RAISE EXCEPTION 'E04 history leaked foreign or restricted data';
    END IF;
    BEGIN
        PERFORM public.get_correspondence(parent);
        RAISE EXCEPTION 'E05 restricted parent unexpectedly visible';
    EXCEPTION WHEN no_data_found THEN NULL; END;
    BEGIN
        PERFORM public.get_correspondence_workflow(parent);
        RAISE EXCEPTION 'E05 restricted workflow unexpectedly visible';
    EXCEPTION WHEN no_data_found THEN NULL; END;
    BEGIN
        PERFORM public.list_correspondence_documents(parent);
        RAISE EXCEPTION 'E05 restricted documents unexpectedly visible';
    EXCEPTION WHEN no_data_found OR insufficient_privilege THEN NULL; END;
    BEGIN
        PERFORM public.list_my_completed_correspondence_assignments(101);
        RAISE EXCEPTION 'E06 invalid limit accepted';
    EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',other_pic,'role','authenticated','session_id',other_session,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
    PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims'),true);
    PERFORM set_config('request.jwt.claim.sub',other_pic::text,true);
    r := public.list_my_completed_correspondence_assignments();
    IF jsonb_array_length(r->'items') <> 1 OR r->'items'->0->>'assignment_id' IS DISTINCT FROM other_completed::text THEN
        RAISE EXCEPTION 'E07 cross-user isolation failed';
    END IF;

    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',manager,'role','authenticated','session_id',manager_session,'amr',jsonb_build_array(jsonb_build_object('method','password')))::text,true);
    PERFORM set_config('request.jwt.claim',current_setting('request.jwt.claims'),true);
    PERFORM set_config('request.jwt.claim.sub',manager::text,true);
    BEGIN
        PERFORM public.list_my_completed_correspondence_assignments();
        RAISE EXCEPTION 'E08 non-PIC accepted';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
    PERFORM set_config('request.jwt.claims','{}',true);
    PERFORM set_config('request.jwt.claim','{}',true);
    PERFORM set_config('request.jwt.claim.sub','',true);
    BEGIN
        PERFORM public.list_my_completed_correspondence_assignments();
        RAISE EXCEPTION 'E09 missing session accepted';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
    RESET ROLE;
END;
$test$;
ROLLBACK;
SELECT 'E01–E09 PASS; staging fixtures rolled back' AS result,
    (SELECT count(*) FROM auth.users WHERE email LIKE 'e2-%@example.invalid') AS fixture_accounts_remaining;
