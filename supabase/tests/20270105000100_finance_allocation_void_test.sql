-- Batal peruntukan: STAGING SAHAJA. Data rekaan; semuanya di-ROLLBACK.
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
  fin uuid := gen_random_uuid(); head uuid := gen_random_uuid(); u uuid; role_name text; al jsonb; o uuid; x uuid; t uuid; ids jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+staging-pic@gmail.com')
     OR EXISTS (SELECT 1 FROM auth.users WHERE lower(email)='uppone.johor+production-pic@gmail.com') THEN
    RAISE EXCEPTION 'STAGING identity markers do not match. STOP';
  END IF;
  DELETE FROM public.user_role_assignments WHERE role_code='unit_head'; -- dipulihkan oleh ROLLBACK
  FOREACH u IN ARRAY ARRAY[fin,head] LOOP
    role_name := CASE u WHEN head THEN 'unit_head' ELSE 'finance' END;
    INSERT INTO auth.users(id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
    VALUES(u,'authenticated','authenticated','v1-'||u::text||'@example.invalid','test-fixture-not-a-password',now(),now(),now());
    INSERT INTO public.user_access_profiles(user_id,status) VALUES(u,'active');
    INSERT INTO public.user_role_assignments(user_id,role_code) VALUES(u,role_name);
    INSERT INTO public.staff_profiles(user_id,full_name,position_code) VALUES(u,'V1 '||role_name,'pk');
    INSERT INTO private.staff_onboarding_evidence(user_id,password_verified_at,activated_at) VALUES(u,now()-interval '2 days',now()-interval '1 day');
    INSERT INTO auth.sessions(id,user_id,created_at,updated_at) VALUES(u,u,now()-interval '1 hour',now()-interval '1 hour');
  END LOOP;
  al := '{"year":2001,"source":"P73","vote_code":"73002","kind":"original","amount":"1000","entry_date":"2001-01-02","reference":"S1","note":null,"to_source":null,"to_vote_code":null}';
  SET LOCAL ROLE authenticated; PERFORM pg_temp.act_as(fin);
  o := (public.record_finance_allocation(gen_random_uuid(),al)->>'id')::uuid;
  PERFORM public.record_finance_allocation(gen_random_uuid(),al||'{"kind":"transfer","amount":"400","to_source":"P73","to_vote_code":"73008"}');
  ids := public.get_finance_allocation(o);
  IF ids->>'total'<>'600.00' OR ids->>'can_void'<>'true' THEN RAISE EXCEPTION 'V01 start %',ids; END IF;
  SELECT (e->>'id')::uuid INTO x FROM jsonb_array_elements(ids->'entries') e WHERE e->>'kind'='original';
  SELECT (e->>'id')::uuid INTO t FROM jsonb_array_elements(ids->'entries') e WHERE e->>'kind'='transfer_out';
  -- V01: sebab wajib, peranan lain ditolak, baki tidak boleh negatif.
  PERFORM pg_temp.must_fail('V01 reason',format('SELECT public.void_finance_allocation(%L,%L)',x,' '),'22023');
  PERFORM pg_temp.must_fail('V01 negative',format('SELECT public.void_finance_allocation(%L,%L)',x,'silap'),'22023');
  PERFORM pg_temp.act_as(head); PERFORM pg_temp.must_fail('V01 head',format('SELECT public.void_finance_allocation(%L,%L)',x,'silap'),'42501');
  IF public.get_finance_allocation(o)->>'can_void'<>'false' THEN RAISE EXCEPTION 'V01 head can'; END IF;
  -- V02: pindahan dibatalkan pada kedua-dua vot.
  PERFORM pg_temp.act_as(fin); PERFORM public.void_finance_allocation(t,'Silap vot');
  IF public.void_finance_allocation(t,'Silap vot')->>'status'<>'unchanged' THEN RAISE EXCEPTION 'V02 retry'; END IF;
  IF (SELECT string_agg((r->>'vote_code')||'='||trim_scale((r->>'allocation')::numeric),' ' ORDER BY r->>'vote_code') FROM jsonb_array_elements(public.get_finance_overview(2001)->'rows') r WHERE r->>'vote_code' IN ('73002','73008'))
     <> '73002=1000 73008=0' THEN RAISE EXCEPTION 'V02 totals'; END IF;
  -- V03: peruntukan asal boleh direkod semula selepas dibatalkan; sejarah kekal.
  PERFORM public.void_finance_allocation(x,'Silap amaun');
  PERFORM public.record_finance_allocation(gen_random_uuid(),al||'{"amount":"2500"}');
  ids := public.get_finance_allocation(o);
  IF ids->>'total'<>'2500.00' OR jsonb_array_length(ids->'entries')<>3
     OR (SELECT count(*) FROM jsonb_array_elements(ids->'entries') e WHERE (e->>'is_void')::boolean AND e->>'void_reason' IS NOT NULL)<>2 THEN RAISE EXCEPTION 'V03 %',ids; END IF;
  PERFORM pg_temp.must_fail('V03 second original',format('SELECT public.record_finance_allocation(%L,%L)',gen_random_uuid(),al),'23505');
  RESET ROLE;
  -- V04: butiran lain kekal terkunci walaupun kepada pentadbir database.
  PERFORM pg_temp.must_fail('V04 amount',format('UPDATE private.finance_entries SET amount=1 WHERE allocation_id=%L',o),'42501');
  PERFORM pg_temp.must_fail('V04 restore',format('UPDATE private.finance_entries SET is_void=false,void_reason=NULL,voided_by=NULL WHERE id=%L',x),'42501');
  PERFORM pg_temp.must_fail('V04 delete',format('DELETE FROM private.finance_entries WHERE id=%L',x),'42501');
END;
$test$;
ROLLBACK;
SELECT 'V01-V04 PASS; staging fixtures rolled back' AS result,
  (SELECT count(*) FROM auth.users WHERE email LIKE 'v1-%@example.invalid') AS fixture_accounts_remaining;
