-- STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '60s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
CREATE FUNCTION pg_temp.act_as(p_user uuid) RETURNS void LANGUAGE plpgsql AS $fn$
DECLARE c text := jsonb_build_object('sub',p_user,'role','authenticated','session_id',p_user,
  'amr',jsonb_build_array(jsonb_build_object('method','password')))::text;
BEGIN
  PERFORM set_config('request.jwt.claims',c,true);
  PERFORM set_config('request.jwt.claim',c,true);
  PERFORM set_config('request.jwt.claim.sub',p_user::text,true);
  PERFORM set_config('request.jwt.claim.role','authenticated',true);
END;
$fn$;
GRANT EXECUTE ON FUNCTION pg_temp.act_as(uuid) TO authenticated;
DO $test$
DECLARE
  clerk uuid := gen_random_uuid(); pic uuid := gen_random_uuid(); viewer uuid := gen_random_uuid();
  u uuid; role_name text; tag text := 'K2-'||gen_random_uuid(); fa uuid; fi uuid; letter uuid; r jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  FOREACH u IN ARRAY ARRAY[clerk,pic,viewer] LOOP
    role_name := CASE u WHEN clerk THEN 'administration' WHEN pic THEN 'technical_officer' ELSE 'viewer' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','k2-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'K2 fixture','pj');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  INSERT INTO private.file_references(file_number,title,created_by) VALUES(tag||'/A','Aktif',clerk) RETURNING id INTO fa;
  INSERT INTO private.file_references(file_number,title,created_by,is_active) VALUES(tag||'/B','Tidak aktif',clerk,false) RETURNING id INTO fi;
  INSERT INTO private.correspondence(direction,registration_number,subject,sender,recipient,received_date,visibility,status,created_by,file_reference_id)
  VALUES('incoming',tag,'Surat terhad','X','Y',current_date,'restricted','registered',clerk,fa) RETURNING id INTO letter;
  SET LOCAL ROLE authenticated;

  PERFORM pg_temp.act_as(pic);
  r := public.list_file_references(tag,false);
  IF jsonb_array_length(r->'items')<>1 OR r->'items'->0->>'id'<>fa::text THEN RAISE EXCEPTION 'K01 technical officer must see active files only'; END IF;
  r := public.create_outgoing_correspondence(gen_random_uuid(),jsonb_build_object('subject','Draf','sender','A','recipient','B','file_reference_id',fa));
  IF r->>'status'<>'created' THEN RAISE EXCEPTION 'K02 outgoing letter with file'; END IF;
  BEGIN PERFORM public.create_outgoing_correspondence(gen_random_uuid(),jsonb_build_object('subject','Draf','sender','A','recipient','B','file_reference_id',fi));
    RAISE EXCEPTION 'K03 inactive file accepted'; EXCEPTION WHEN no_data_found THEN NULL; END;
  BEGIN PERFORM public.create_file_reference(gen_random_uuid(),jsonb_build_object('file_number',tag||'/C','title','X'));
    RAISE EXCEPTION 'K04 technical officer created file'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.update_file_reference(fa,1,'{"title":"X"}');
    RAISE EXCEPTION 'K04 technical officer changed file'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.get_correspondence(letter);
    RAISE EXCEPTION 'K05 restricted letter exposed'; EXCEPTION WHEN no_data_found THEN NULL; END;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements(public.list_correspondence(p_file_reference_id=>fa)->'items') i WHERE i->>'id'=letter::text) THEN
    RAISE EXCEPTION 'K05 restricted letter listed'; END IF;

  PERFORM pg_temp.act_as(viewer);
  IF jsonb_array_length(public.list_file_references(tag,false)->'items')<>0 THEN RAISE EXCEPTION 'K06 viewer catalogue widened'; END IF;
  PERFORM pg_temp.act_as(clerk);
  IF jsonb_array_length(public.list_file_references(tag,false)->'items')<>2 THEN RAISE EXCEPTION 'K07 administration catalogue changed'; END IF;
  RESET ROLE;
END;
$test$;
ROLLBACK;
SELECT 'K01-K07 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'k2-%@example.invalid') AS fixture_accounts_remaining;
