-- UPP ONE | V1.4.3 | Penjimatan tahunan tidak boleh merentas tahun.
-- P73, Pejabat Menteri Besar dan LKWA: hanya antara projek yang dibiayai oleh
-- vot / sumber sama pada TAHUN penggunaan. MAINJ, L171 dan L172 dikecualikan.
-- Rekod sedia ada tidak diubah.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
DO $preflight$
DECLARE f record;
BEGIN
  FOR f IN SELECT * FROM (VALUES ('public.list_saving_targets(uuid)','657c22532a4f3726b17c8af7b95048ef'), ('public.transfer_project_saving(uuid,uuid,jsonb)','a913bf59a069c4edf8864eb47841e9f8')) AS x(sig, hash) LOOP
    IF (SELECT md5(regexp_replace(prosrc, '\s+', '', 'g')) FROM pg_catalog.pg_proc WHERE oid = to_regprocedure(f.sig)) IS DISTINCT FROM f.hash THEN
      RAISE EXCEPTION 'Function differs from reviewed source: %', f.sig;
    END IF;
  END LOOP;
END;
$preflight$;

CREATE FUNCTION private.finance_source_carries(p_source text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT COALESCE(p_source IN ('MAINJ','L171','L172'), false);
$fn$;

CREATE FUNCTION private.finance_funded_in(p_id uuid, p_source text, p_vote text, p_year integer) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT EXISTS (SELECT 1 FROM private.project_fundings f JOIN private.projects p ON p.id = f.project_id
    WHERE f.project_id = p_id AND f.source = p_source AND f.year = p_year
      AND (p_source <> 'P73' OR CASE
        WHEN EXISTS (SELECT 1 FROM private.finance_project_votes v WHERE v.project_id = p_id AND v.year = p_year)
          THEN EXISTS (SELECT 1 FROM private.finance_project_votes v WHERE v.project_id = p_id AND v.year = p_year AND v.vote_code = p_vote)
        ELSE btrim(p.budget_code) = p_vote END));
$fn$;
REVOKE ALL ON FUNCTION private.finance_source_carries(text), private.finance_funded_in(uuid,text,text,integer) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.list_saving_targets(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  PERFORM private.finance_require_access();
  IF NOT private.finance_is_clerk() THEN RAISE EXCEPTION 'Finance recording denied' USING ERRCODE = '42501'; END IF;
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  RETURN (SELECT COALESCE(jsonb_agg(jsonb_build_object('project_id', o.id, 'source', s.source, 'vote_code', s.vote_code,
      'project_no', COALESCE(o.quotation_no, o.reference_no), 'title', o.title) ORDER BY s.source, s.vote_code, o.created_at DESC), '[]'::jsonb)
    FROM private.finance_savings(p) s
    JOIN private.projects o ON o.id <> p.id AND o.phase NOT IN ('closed','cancelled') AND o.approved_at IS NOT NULL
    WHERE s.amount > 0 AND (s.source <> 'P73' OR s.vote_code IS NOT NULL)
      AND EXISTS (SELECT 1 FROM private.finance_project_buckets(o.id) b WHERE b.source = s.source AND b.vote_code IS NOT DISTINCT FROM s.vote_code)
      AND (private.finance_source_carries(s.source) OR EXISTS (
        SELECT 1 FROM private.project_fundings f WHERE f.project_id = p.id AND private.finance_funded_in(p.id, s.source, s.vote_code, f.year)
          AND private.finance_funded_in(o.id, s.source, s.vote_code, f.year))));
END;
$fn$;


CREATE OR REPLACE FUNCTION public.transfer_project_saving(p_request_id uuid, p_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; o private.projects; t private.finance_saving_transfers; v_payload jsonb; v_event uuid;
  v_source text; v_vote text; v_amount numeric; v_target text;
BEGIN
  PERFORM private.finance_lock_clerk();
  p := private.finance_lock_project(p_id);
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Invalid request' USING ERRCODE = '22023'; END IF;
  v_payload := jsonb_build_object('project_id', p.id, 'data', p_data);
  SELECT x.* INTO t FROM private.finance_saving_transfers x WHERE x.created_by = auth.uid() AND x.request_id = p_request_id;
  IF FOUND THEN
    IF t.request_payload IS DISTINCT FROM v_payload THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN private.project_result('unchanged', t.id, 1);
  END IF;
  PERFORM private.project_check_keys(p_data, ARRAY['to_project_id','source','vote_code','amount','transfer_date','reference','note']);
  v_source := private.project_text(p_data, 'source', 10, true); v_vote := private.project_text(p_data, 'vote_code', 5);
  PERFORM private.finance_bucket(v_source, v_vote);
  v_amount := private.project_money(p_data->'amount', true);
  v_target := private.project_text(p_data, 'to_project_id', 36, true);
  IF v_target !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' OR v_target::uuid = p.id THEN
    RAISE EXCEPTION 'Invalid target project' USING ERRCODE = '22023'; END IF;
  o := private.finance_lock_project(v_target::uuid);
  IF p.phase = 'cancelled' OR p.award_date IS NULL OR p.contract_price IS NULL OR o.phase IN ('closed','cancelled') OR o.approved_at IS NULL THEN
    RAISE EXCEPTION 'Project cannot share or receive savings' USING ERRCODE = '22023'; END IF;
  IF NOT EXISTS (SELECT 1 FROM private.finance_project_buckets(p.id) b WHERE b.source = v_source AND b.vote_code IS NOT DISTINCT FROM v_vote)
     OR NOT EXISTS (SELECT 1 FROM private.finance_project_buckets(o.id) b WHERE b.source = v_source AND b.vote_code IS NOT DISTINCT FROM v_vote) THEN
    RAISE EXCEPTION 'Savings may only move within the same vote' USING ERRCODE = '22023'; END IF;
  -- Peruntukan tahunan luput: kedua-dua projek mesti dibiayai pada tahun itu.
  IF NOT private.finance_source_carries(v_source) AND NOT (
      private.finance_funded_in(p.id, v_source, v_vote, extract(year FROM private.finance_day(p_data, 'transfer_date'))::integer)
      AND private.finance_funded_in(o.id, v_source, v_vote, extract(year FROM private.finance_day(p_data, 'transfer_date'))::integer)) THEN
    RAISE EXCEPTION 'Annual savings may not cross years' USING ERRCODE = '22023'; END IF;
  IF v_amount <= 0 OR v_amount > COALESCE((SELECT s.amount FROM private.finance_savings(p) s
      WHERE s.source = v_source AND s.vote_code IS NOT DISTINCT FROM v_vote), 0) THEN
    RAISE EXCEPTION 'Amount exceeds remaining savings' USING ERRCODE = '22023'; END IF;
  INSERT INTO private.finance_saving_transfers(from_project_id, to_project_id, source, vote_code, amount, transfer_date, reference, note, created_by, request_id, request_payload)
  VALUES (p.id, o.id, v_source, v_vote, v_amount, private.finance_day(p_data, 'transfer_date'), private.project_text(p_data, 'reference', 100, true),
    private.task_note(p_data->>'note', false), auth.uid(), p_request_id, v_payload) RETURNING * INTO t;
  v_event := private.finance_record_event(p.id, NULL, 'saving', 'Penjimatan ' || private.finance_money_label(v_amount) || ' digunakan untuk ' || COALESCE(o.quotation_no, o.reference_no), t.note, p_data);
  PERFORM private.project_notify(p.pic_user_id, p.id, v_event, 'finance_saving', 'Penjimatan satu projek anda telah digunakan untuk projek lain.');
  v_event := private.finance_record_event(o.id, NULL, 'saving', 'Penjimatan ' || private.finance_money_label(v_amount) || ' diterima daripada ' || COALESCE(p.quotation_no, p.reference_no), t.note, p_data);
  PERFORM private.project_notify(o.pic_user_id, o.id, v_event, 'finance_saving', 'Satu projek anda menerima penjimatan daripada projek lain.');
  RETURN private.project_result('created', t.id, 1);
END;
$fn$;


DO $verify$
DECLARE r text; f text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    FOREACH f IN ARRAY ARRAY['public.list_saving_targets(uuid)','public.transfer_project_saving(uuid,uuid,jsonb)',
        'private.finance_source_carries(text)','private.finance_funded_in(uuid,text,text,integer)'] LOOP
      IF has_function_privilege(r, f, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND f LIKE 'public.%') THEN
        RAISE EXCEPTION 'Unexpected privilege: % %', r, f; END IF;
    END LOOP;
  END LOOP;
END;
$verify$;
COMMIT;
SELECT 'PERATURAN TAHUN PENJIMATAN DIPASANG' AS result;
