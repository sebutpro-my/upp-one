-- UPP ONE | V1.4.2 | Penjimatan projek.
-- Penjimatan = siling - nilai kontrak semasa (selepas APK/VO). Ia boleh
-- digunakan untuk projek lain HANYA di bawah vot yang sama (atau sumber yang
-- sama bagi sumber tanpa vot). Setiap penggunaan direkod supaya penjimatan
-- tidak dikira dua kali. Siling dan peruntukan asal projek tidak diubah.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF to_regclass('private.finance_saving_transfers') IS NOT NULL THEN RAISE EXCEPTION 'Project savings already exists'; END IF;
  IF to_regprocedure('public.void_finance_allocation(uuid,text)') IS NULL THEN RAISE EXCEPTION 'Install 20270105000100 first'; END IF;
  IF (SELECT md5(regexp_replace(prosrc, '\s+', '', 'g')) FROM pg_catalog.pg_proc WHERE oid = to_regprocedure('public.get_project_finance(uuid)'))
     IS DISTINCT FROM '2776731f62b68476644156f8840bc35a' THEN RAISE EXCEPTION 'Project finance differs from reviewed source'; END IF;
END;
$preflight$;

CREATE TABLE private.finance_saving_transfers (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  from_project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  to_project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  source text NOT NULL CHECK (source IN ('P73','MAINJ','PMB','L171','L172','LKWA')),
  vote_code text REFERENCES private.finance_votes(code) ON DELETE RESTRICT,
  amount numeric(14,2) NOT NULL CHECK (amount > 0),
  transfer_date date NOT NULL,
  reference text NOT NULL CHECK (char_length(reference) BETWEEN 1 AND 100),
  note text CHECK (char_length(note) <= 4000),
  is_void boolean NOT NULL DEFAULT false,
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT finance_saving_request UNIQUE (created_by, request_id),
  CONSTRAINT finance_saving_projects CHECK (from_project_id <> to_project_id),
  CONSTRAINT finance_saving_vote CHECK ((source = 'P73') = (vote_code IS NOT NULL))
);
CREATE INDEX finance_saving_from_idx ON private.finance_saving_transfers (from_project_id) WHERE NOT is_void;
CREATE INDEX finance_saving_to_idx ON private.finance_saving_transfers (to_project_id) WHERE NOT is_void;
ALTER TABLE private.finance_saving_transfers ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.finance_saving_transfers FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER deny_delete BEFORE DELETE ON private.finance_saving_transfers FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.finance_saving_transfers FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();

-- Vot / sumber projek dan wajarannya (semua tahun peruntukan).
CREATE FUNCTION private.finance_project_buckets(p_id uuid) RETURNS TABLE (source text, vote_code text, weight numeric)
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT x.source, x.vote_code, sum(x.amount) FROM (
    SELECT f.source, NULL::text AS vote_code, f.amount FROM private.project_fundings f WHERE f.project_id = p_id AND f.source <> 'P73'
    UNION ALL
    SELECT 'P73', v.vote_code, v.amount FROM private.finance_project_votes v
      WHERE v.project_id = p_id AND EXISTS (SELECT 1 FROM private.project_fundings f WHERE f.project_id = p_id AND f.year = v.year AND f.source = 'P73')
    UNION ALL
    SELECT 'P73', (SELECT o.code FROM private.finance_votes o JOIN private.projects p ON btrim(p.budget_code) = o.code WHERE p.id = p_id), f.amount
      FROM private.project_fundings f WHERE f.project_id = p_id AND f.source = 'P73'
      AND NOT EXISTS (SELECT 1 FROM private.finance_project_votes v WHERE v.project_id = p_id AND v.year = f.year)) x
  GROUP BY 1, 2;
$fn$;

-- Baki penjimatan bagi setiap vot. Jumlahnya tepat ke sen.
CREATE FUNCTION private.finance_savings(p_row private.projects) RETURNS TABLE (source text, vote_code text, amount numeric)
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  WITH base AS (SELECT p_row.ceiling_cost - private.finance_contract_value(p_row) AS total),
  part AS (
    SELECT b.source, b.vote_code, CASE WHEN sum(b.weight) OVER () > 0 THEN b.weight / sum(b.weight) OVER () ELSE 1.0 / count(*) OVER () END AS share
    FROM private.finance_project_buckets(p_row.id) b
  ), running AS (
    SELECT p.*, sum(p.share) OVER w AS upto, row_number() OVER w = count(*) OVER () AS is_last
    FROM part p WINDOW w AS (ORDER BY p.source, p.vote_code NULLS FIRST)
  ), own AS (
    SELECT r.source, r.vote_code,
      CASE WHEN r.is_last THEN b.total ELSE round(b.total * r.upto, 2) END - round(b.total * (r.upto - r.share), 2) AS amount
    FROM running r CROSS JOIN base b
  ), moved AS (
    SELECT t.source, t.vote_code, CASE WHEN t.to_project_id = p_row.id THEN t.amount ELSE -t.amount END AS amount
    FROM private.finance_saving_transfers t WHERE NOT t.is_void AND p_row.id IN (t.from_project_id, t.to_project_id)
  )
  SELECT x.source, x.vote_code, sum(x.amount) FROM (SELECT * FROM own UNION ALL SELECT * FROM moved) x
  WHERE p_row.contract_price IS NOT NULL GROUP BY 1, 2;
$fn$;

CREATE FUNCTION private.finance_saving_moved(p_id uuid, p_received boolean) RETURNS numeric
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(sum(t.amount), 0) FROM private.finance_saving_transfers t
  WHERE NOT t.is_void AND CASE WHEN p_received THEN t.to_project_id ELSE t.from_project_id END = p_id;
$fn$;

CREATE FUNCTION private.finance_saving_json(p_row private.projects) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object(
    'original', (p_row.ceiling_cost - p_row.contract_price)::text,
    'variation', (private.finance_contract_value(p_row) - p_row.contract_price)::text,
    'received', private.finance_saving_moved(p_row.id, true)::text,
    'given', private.finance_saving_moved(p_row.id, false)::text,
    'balance', (p_row.ceiling_cost - private.finance_contract_value(p_row) + private.finance_saving_moved(p_row.id, true)
      - private.finance_saving_moved(p_row.id, false))::text,
    'can_share', private.finance_is_clerk() AND p_row.award_date IS NOT NULL AND p_row.contract_price IS NOT NULL AND p_row.phase <> 'cancelled',
    'can_void', private.finance_is_clerk(),
    'votes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('source', s.source, 'vote_code', s.vote_code, 'amount', s.amount::text)
      ORDER BY s.source, s.vote_code), '[]'::jsonb) FROM private.finance_savings(p_row) s),
    'transfers', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', t.id, 'is_out', t.from_project_id = p_row.id, 'amount', t.amount::text,
        'source', t.source, 'vote_code', t.vote_code, 'transfer_date', t.transfer_date, 'reference', t.reference, 'note', t.note, 'is_void', t.is_void,
        'other_no', COALESCE(o.quotation_no, o.reference_no), 'other_title', o.title) ORDER BY t.created_at DESC, t.id), '[]'::jsonb)
      FROM private.finance_saving_transfers t
      JOIN private.projects o ON o.id = CASE WHEN t.from_project_id = p_row.id THEN t.to_project_id ELSE t.from_project_id END
      WHERE p_row.id IN (t.from_project_id, t.to_project_id)));
$fn$;

CREATE OR REPLACE FUNCTION public.get_project_finance(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; v_value numeric; v_settled numeric; v_open boolean;
BEGIN
  PERFORM private.finance_require_access();
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  v_value := private.finance_contract_value(p); v_settled := private.finance_settled(p.id);
  v_open := p.phase NOT IN ('closed','cancelled');
  RETURN jsonb_build_object('id', p.id, 'title', p.title, 'project_no', COALESCE(p.quotation_no, p.reference_no), 'kind', p.kind,
    'contractor_name', p.contractor_name, 'progress', p.progress, 'is_awarded', p.award_date IS NOT NULL AND p.contract_price IS NOT NULL,
    'ceiling_cost', p.ceiling_cost::text, 'contract_price', p.contract_price::text, 'contract_value', v_value::text,
    'settled', v_settled::text, 'balance', (v_value - v_settled)::text,
    'retention', (SELECT COALESCE(sum(y.retention), 0)::text FROM private.finance_payments y WHERE y.project_id = p.id AND NOT y.is_void),
    'saving', private.finance_saving_json(p),
    'plan_version', COALESCE((SELECT n.version FROM private.finance_plans n WHERE n.project_id = p.id), 0),
    'can_project', v_open AND private.finance_is_pic(p),
    'can_vary', v_open AND private.finance_is_pic(p) AND p.contract_price IS NOT NULL,
    'can_vote', v_open AND (private.finance_is_clerk() OR private.finance_is_pic(p)),
    'can_claim', v_open AND private.finance_is_clerk() AND p.award_date IS NOT NULL AND p.contract_price IS NOT NULL,
    'can_void', private.finance_is_clerk(),
    'votes', (SELECT jsonb_agg(jsonb_build_object('code', v.code, 'name', v.name) ORDER BY v.code) FROM private.finance_votes v),
    'default_vote', (SELECT v.code FROM private.finance_votes v WHERE v.code = btrim(p.budget_code)),
    'sources', (SELECT COALESCE(jsonb_agg(DISTINCT f.source), '[]'::jsonb) FROM private.project_fundings f WHERE f.project_id = p.id),
    'years', (SELECT COALESCE(jsonb_agg(jsonb_build_object('year', y.year,
        'projection', (SELECT j.amount::text FROM private.finance_projections j WHERE j.project_id = p.id AND j.year = y.year),
        'funding', (SELECT sum(f.amount)::text FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = y.year),
        'p73', (SELECT f.amount::text FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = y.year AND f.source = 'P73'),
        'paid', (SELECT COALESCE(sum(z.settled - z.lad), 0)::text FROM private.finance_payments z WHERE z.project_id = p.id AND NOT z.is_void AND extract(year FROM z.payment_date) = y.year),
        'votes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('code', v.vote_code, 'amount', v.amount::text) ORDER BY v.vote_code), '[]'::jsonb)
          FROM private.finance_project_votes v WHERE v.project_id = p.id AND v.year = y.year)) ORDER BY y.year), '[]'::jsonb)
      FROM (SELECT f.year FROM private.project_fundings f WHERE f.project_id = p.id
        UNION SELECT j.year FROM private.finance_projections j WHERE j.project_id = p.id
        UNION SELECT extract(year FROM z.payment_date)::integer FROM private.finance_payments z WHERE z.project_id = p.id AND NOT z.is_void) y),
    'variations', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', v.id, 'reference', v.reference, 'amount', v.amount::text,
        'approved_date', v.approved_date, 'note', v.note, 'is_void', v.is_void) ORDER BY v.approved_date, v.created_at), '[]'::jsonb)
      FROM private.finance_variations v WHERE v.project_id = p.id),
    'claims', (SELECT COALESCE(jsonb_agg(private.finance_claim_json(c, p) ORDER BY c.received_date DESC, c.created_at DESC), '[]'::jsonb)
      FROM private.finance_claims c WHERE c.project_id = p.id),
    'payments', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', y.id, 'claim_id', y.claim_id, 'voucher_no', y.voucher_no, 'payment_date', y.payment_date,
        'source', y.source, 'vote_code', y.vote_code, 'gross', y.gross::text, 'retention', y.retention::text, 'lad', y.lad::text,
        'deduction', y.deduction::text, 'net', (y.gross - y.retention - y.lad - y.deduction)::text, 'note', y.note, 'is_void', y.is_void)
        ORDER BY y.payment_date DESC, y.created_at DESC), '[]'::jsonb) FROM private.finance_payments y WHERE y.project_id = p.id),
    'events', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'summary', e.summary, 'note', e.note,
        'actor_name', private.task_person(e.actor_user_id), 'created_at', e.created_at) ORDER BY e.created_at DESC, e.id DESC), '[]'::jsonb)
      FROM (SELECT x.* FROM private.finance_events x WHERE x.project_id = p.id ORDER BY x.created_at DESC, x.id DESC LIMIT 50) e));
END;
$fn$;


-- Projek penerima yang dibenarkan: berkongsi vot atau sumber yang sama.
CREATE FUNCTION public.list_saving_targets(p_id uuid) RETURNS jsonb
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
      AND EXISTS (SELECT 1 FROM private.finance_project_buckets(o.id) b WHERE b.source = s.source AND b.vote_code IS NOT DISTINCT FROM s.vote_code));
END;
$fn$;

CREATE FUNCTION public.transfer_project_saving(p_request_id uuid, p_id uuid, p_data jsonb) RETURNS jsonb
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

CREATE FUNCTION public.void_project_saving(p_transfer_id uuid, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE t private.finance_saving_transfers; v_note text;
BEGIN
  PERFORM private.finance_lock_clerk();
  v_note := private.task_note(p_note, true);
  UPDATE private.finance_saving_transfers SET is_void = true WHERE id = p_transfer_id AND NOT is_void RETURNING * INTO t;
  IF NOT FOUND THEN
    IF EXISTS (SELECT 1 FROM private.finance_saving_transfers x WHERE x.id = p_transfer_id) THEN RETURN private.project_result('unchanged', p_transfer_id, 1); END IF;
    RAISE EXCEPTION 'Transfer not found' USING ERRCODE = 'P0002';
  END IF;
  PERFORM private.finance_record_event(x.id, NULL, 'saving', 'Penggunaan penjimatan ' || private.finance_money_label(t.amount) || ' dibatalkan', v_note)
    FROM unnest(ARRAY[t.from_project_id, t.to_project_id]) AS x(id);
  RETURN private.project_result('updated', t.id, 1);
END;
$fn$;

-- Projek yang mempunyai peruntukan pada tahun dipilih dan sudah ada kontrak.
CREATE FUNCTION public.list_finance_savings(p_year integer, p_search text DEFAULT NULL, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_search text; v jsonb;
BEGIN
  PERFORM private.finance_require_access();
  v_search := private.finance_page(p_limit, p_offset, p_search);
  IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 THEN RAISE EXCEPTION 'Invalid year' USING ERRCODE = '22023'; END IF;
  WITH rows AS MATERIALIZED (
    SELECT p, p.id, p.created_at, p.ceiling_cost AS ceiling, p.contract_price AS price, private.finance_contract_value(p) AS value,
      private.finance_saving_moved(p.id, true) AS received, private.finance_saving_moved(p.id, false) AS given
    FROM private.projects p
    WHERE p.award_date IS NOT NULL AND p.contract_price IS NOT NULL AND p.phase <> 'cancelled' AND private.finance_project_match(p, v_search)
      AND EXISTS (SELECT 1 FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = p_year)
  ), page AS (SELECT * FROM rows ORDER BY created_at DESC, id DESC LIMIT p_limit OFFSET p_offset)
  SELECT jsonb_build_object(
    'has_more', (SELECT count(*) > p_offset + p_limit FROM rows),
    'total', (SELECT jsonb_build_object('ceiling', COALESCE(sum(r.ceiling), 0)::text, 'price', COALESCE(sum(r.price), 0)::text,
        'variation', COALESCE(sum(r.value - r.price), 0)::text, 'balance', COALESCE(sum(r.ceiling - r.value + r.received - r.given), 0)::text) FROM rows r),
    'votes', (SELECT COALESCE(jsonb_agg(jsonb_build_object('source', g.source, 'vote_code', g.vote_code, 'amount', g.amount::text) ORDER BY g.source <> 'P73', g.source, g.vote_code), '[]'::jsonb)
        FROM (SELECT s.source, s.vote_code, sum(s.amount) AS amount FROM rows r CROSS JOIN LATERAL private.finance_savings(r.p) s GROUP BY 1, 2) g),
    'items', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'project_no', COALESCE((r.p).quotation_no, (r.p).reference_no), 'title', (r.p).title,
        'contractor_name', (r.p).contractor_name, 'ceiling', r.ceiling::text, 'price', r.price::text, 'original', (r.ceiling - r.price)::text,
        'variation', (r.value - r.price)::text, 'received', r.received::text, 'given', r.given::text,
        'balance', (r.ceiling - r.value + r.received - r.given)::text,
        'votes', (SELECT COALESCE(jsonb_agg(COALESCE(b.vote_code, b.source) ORDER BY b.source, b.vote_code), '[]'::jsonb) FROM private.finance_project_buckets(r.id) b))
        ORDER BY r.created_at DESC, r.id DESC), '[]'::jsonb) FROM page r)) INTO v;
  RETURN v;
END;
$fn$;

DO $harden$
DECLARE f record; r text; n integer := 0;
BEGIN
  FOR f IN SELECT p.oid, p.oid::regprocedure AS sig, s.nspname FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace s ON s.oid = p.pronamespace
    WHERE (s.nspname = 'private' AND p.proname IN ('finance_project_buckets','finance_savings','finance_saving_moved','finance_saving_json'))
       OR (s.nspname = 'public' AND p.proname IN ('list_saving_targets','transfer_project_saving','void_project_saving','list_finance_savings','get_project_finance')) LOOP
    n := n + 1;
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role', f.sig);
    IF f.nspname = 'public' THEN EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig); END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      IF has_function_privilege(r, f.oid, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND f.nspname = 'public')
         OR has_table_privilege(r, 'private.finance_saving_transfers', 'SELECT,INSERT,UPDATE,DELETE') THEN
        RAISE EXCEPTION 'Unexpected privilege: % %', r, f.sig; END IF;
    END LOOP;
  END LOOP;
  IF n <> 9 THEN RAISE EXCEPTION 'Unexpected function count: %', n; END IF;
  IF (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;
$harden$;
COMMIT;
SELECT 'PENJIMATAN PROJEK DIPASANG' AS result;
