-- UPP ONE | V1.5 | Laporan kewangan.
-- Menambah no. inden, cetak inden dan arahan bayaran (seperti fail REPORT P73
-- yang digunakan sekarang) serta satu bacaan data untuk semua laporan.
-- Laporan: finance.view + reports.export. Nombor rujukan: Pembantu Kewangan.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
DO $preflight$
DECLARE f record;
BEGIN
  IF to_regclass('private.finance_indents') IS NOT NULL THEN RAISE EXCEPTION 'Finance reports already exist'; END IF;
  FOR f IN SELECT * FROM (VALUES ('public.get_project_finance(uuid)','2962c02010993efe32927c99cfefc2b6'), ('private.finance_claim_json(private.finance_claims,private.projects)','5845a07d081594a7e2a91bf9866deebd')) AS x(sig, hash) LOOP
    IF (SELECT md5(regexp_replace(prosrc, '\s+', '', 'g')) FROM pg_catalog.pg_proc WHERE oid = to_regprocedure(f.sig)) IS DISTINCT FROM f.hash THEN
      RAISE EXCEPTION 'Function differs from reviewed source: %', f.sig; END IF;
  END LOOP;
END;
$preflight$;

CREATE TABLE private.finance_indents (
  project_id uuid PRIMARY KEY REFERENCES private.projects(id) ON DELETE RESTRICT,
  indent_no text CHECK (char_length(indent_no) BETWEEN 1 AND 100),
  indent_print_no text CHECK (char_length(indent_print_no) BETWEEN 1 AND 100)
);
ALTER TABLE private.finance_indents ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.finance_indents FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER deny_delete BEFORE DELETE ON private.finance_indents FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.finance_indents FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();
ALTER TABLE private.finance_variations ADD COLUMN indent_no text CHECK (char_length(indent_no) BETWEEN 1 AND 100);
ALTER TABLE private.finance_claims ADD COLUMN order_no text CHECK (char_length(order_no) BETWEEN 1 AND 100);

CREATE OR REPLACE FUNCTION private.finance_claim_json(p_claim private.finance_claims, p_project private.projects) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object('id', p_claim.id, 'project_id', p_claim.project_id, 'claim_no', p_claim.claim_no, 'kind', p_claim.kind,
    'received_date', p_claim.received_date, 'amount_claimed', p_claim.amount_claimed::text, 'amount_certified', p_claim.amount_certified::text,
    'certified_by_name', CASE WHEN p_claim.certified_by IS NOT NULL THEN private.task_person(p_claim.certified_by) END,
    'status', p_claim.status, 'query_reason', p_claim.query_reason, 'order_no', p_claim.order_no, 'documents', to_jsonb(p_claim.documents),
    'version', p_claim.version, 'actions', to_jsonb(private.finance_claim_actions(p_claim, p_project)),
    'paid', (SELECT COALESCE(sum(y.gross), 0)::text FROM private.finance_payments y WHERE y.claim_id = p_claim.id AND NOT y.is_void),
    'project_title', p_project.title, 'project_no', COALESCE(p_project.quotation_no, p_project.reference_no),
    'contractor_name', p_project.contractor_name);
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
    'indent_no', (SELECT i.indent_no FROM private.finance_indents i WHERE i.project_id = p.id),
    'indent_print_no', (SELECT i.indent_print_no FROM private.finance_indents i WHERE i.project_id = p.id),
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
        'approved_date', v.approved_date, 'note', v.note, 'indent_no', v.indent_no, 'is_void', v.is_void) ORDER BY v.approved_date, v.created_at), '[]'::jsonb)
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


-- Nombor rujukan daripada sistem kewangan rasmi. Boleh dipinda atau dikosongkan.
CREATE FUNCTION public.set_finance_reference(p_kind text, p_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_project uuid; v_claim uuid; v_label text;
BEGIN
  PERFORM private.finance_lock_clerk();
  IF p_kind = 'project' THEN
    PERFORM private.finance_lock_project(p_id);
    PERFORM private.project_check_keys(p_data, ARRAY['indent_no','indent_print_no']);
    INSERT INTO private.finance_indents(project_id, indent_no, indent_print_no)
    VALUES (p_id, private.project_text(p_data, 'indent_no', 100), private.project_text(p_data, 'indent_print_no', 100))
      ON CONFLICT (project_id) DO UPDATE SET indent_no = EXCLUDED.indent_no, indent_print_no = EXCLUDED.indent_print_no;
    v_project := p_id; v_label := 'No. inden projek dikemas kini';
  ELSIF p_kind = 'variation' THEN
    PERFORM private.project_check_keys(p_data, ARRAY['indent_no']);
    UPDATE private.finance_variations SET indent_no = private.project_text(p_data, 'indent_no', 100) WHERE id = p_id AND NOT is_void
      RETURNING project_id, 'No. inden APK/VO ' || reference || ' dikemas kini' INTO v_project, v_label;
  ELSIF p_kind = 'claim' THEN
    PERFORM private.project_check_keys(p_data, ARRAY['order_no']);
    UPDATE private.finance_claims SET order_no = private.project_text(p_data, 'order_no', 100), version = version + 1 WHERE id = p_id AND status <> 'cancelled'
      RETURNING project_id, id, 'No. arahan bayaran tuntutan ' || claim_no || ' dikemas kini' INTO v_project, v_claim, v_label;
  ELSE
    RAISE EXCEPTION 'Invalid reference kind' USING ERRCODE = '22023';
  END IF;
  IF v_project IS NULL THEN RAISE EXCEPTION 'Record not found' USING ERRCODE = 'P0002'; END IF;
  PERFORM private.finance_record_event(v_project, v_claim, 'reference', v_label, NULL, p_data);
  RETURN private.project_result('updated', p_id, 1);
END;
$fn$;

-- Semua data laporan bagi satu tahun. Projek berbilang vot diletakkan di bawah
-- vot dengan peruntukan terbesar dan ditanda.
CREATE FUNCTION public.get_finance_report(p_year integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_overview jsonb; v_projects jsonb;
BEGIN
  PERFORM private.finance_require_access();
  IF private.has_permission('reports.export') IS NOT TRUE THEN RAISE EXCEPTION 'Report access denied' USING ERRCODE = '42501'; END IF;
  v_overview := public.get_finance_overview(p_year);
  WITH lines AS (
    SELECT l.project_id, sum(l.committed) AS committed, sum(l.paid) AS paid FROM private.finance_year_lines(p_year) l GROUP BY 1
  ), rows AS (
    SELECT p, p.id, l.committed, l.paid, b.source, b.vote_code, b.buckets, private.finance_contract_value(p) AS value
    FROM private.projects p LEFT JOIN lines l ON l.project_id = p.id
    CROSS JOIN LATERAL (SELECT (array_agg(x.source ORDER BY x.weight DESC, x.source, x.vote_code))[1] AS source,
        (array_agg(x.vote_code ORDER BY x.weight DESC, x.source, x.vote_code))[1] AS vote_code,
        jsonb_agg(COALESCE(x.vote_code, x.source) ORDER BY x.source, x.vote_code) AS buckets
      FROM private.finance_project_buckets(p.id) x) b
    WHERE l.project_id IS NOT NULL OR (p.approved_at IS NOT NULL AND p.phase <> 'cancelled'
      AND EXISTS (SELECT 1 FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = p_year))
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'id', r.id, 'project_no', COALESCE((r.p).quotation_no, (r.p).reference_no), 'title', (r.p).title, 'kind', (r.p).kind, 'phase', (r.p).phase,
      'contractor_name', (r.p).contractor_name, 'source', r.source, 'vote_code', r.vote_code, 'buckets', r.buckets,
      'start_date', (r.p).start_date, 'end_date', COALESCE((r.p).extended_end_date, (r.p).end_date),
      'is_awarded', (r.p).award_date IS NOT NULL AND (r.p).contract_price IS NOT NULL,
      'ceiling', (r.p).ceiling_cost::text,
      'funding', (SELECT COALESCE(sum(f.amount), 0)::text FROM private.project_fundings f WHERE f.project_id = r.id AND f.year = p_year),
      'price', (r.p).contract_price::text, 'value', r.value::text,
      'received', private.finance_saving_moved(r.id, true)::text, 'given', private.finance_saving_moved(r.id, false)::text,
      'committed', COALESCE(r.committed, 0)::text, 'paid', COALESCE(r.paid, 0)::text, 'settled', private.finance_settled(r.id)::text,
      'retention', (SELECT COALESCE(sum(y.retention), 0)::text FROM private.finance_payments y WHERE y.project_id = r.id AND NOT y.is_void),
      'indent_no', i.indent_no, 'indent_print_no', i.indent_print_no,
      'variations', (SELECT COALESCE(jsonb_agg(jsonb_build_object('reference', v.reference, 'amount', v.amount::text, 'indent_no', v.indent_no)
          ORDER BY v.approved_date, v.created_at), '[]'::jsonb) FROM private.finance_variations v WHERE v.project_id = r.id AND NOT v.is_void),
      'claims', (SELECT COALESCE(jsonb_agg(jsonb_build_object('claim_no', c.claim_no, 'kind', c.kind, 'received_date', c.received_date,
          'amount_claimed', c.amount_claimed::text, 'amount_certified', c.amount_certified::text, 'status', c.status, 'query_reason', c.query_reason,
          'order_no', c.order_no, 'paid', (SELECT COALESCE(sum(y.gross), 0)::text FROM private.finance_payments y WHERE y.claim_id = c.id AND NOT y.is_void))
          ORDER BY c.received_date, c.created_at), '[]'::jsonb) FROM private.finance_claims c WHERE c.project_id = r.id AND c.status <> 'cancelled'),
      'payments', (SELECT COALESCE(jsonb_agg(jsonb_build_object('claim_no', c.claim_no, 'voucher_no', y.voucher_no, 'payment_date', y.payment_date,
          'source', y.source, 'vote_code', y.vote_code, 'gross', y.gross::text, 'retention', y.retention::text, 'lad', y.lad::text,
          'deduction', y.deduction::text, 'net', (y.gross - y.retention - y.lad - y.deduction)::text) ORDER BY y.payment_date, y.created_at), '[]'::jsonb)
        FROM private.finance_payments y JOIN private.finance_claims c ON c.id = y.claim_id
        WHERE y.project_id = r.id AND NOT y.is_void AND extract(year FROM y.payment_date) = p_year))
      ORDER BY r.source <> 'P73', r.source, r.vote_code, (r.p).created_at, r.id), '[]'::jsonb)
  INTO v_projects FROM rows r LEFT JOIN private.finance_indents i ON i.project_id = r.id;
  RETURN jsonb_build_object('overview', v_overview, 'projects', v_projects, 'generated_at', pg_catalog.clock_timestamp());
END;
$fn$;
REVOKE ALL ON FUNCTION public.set_finance_reference(text,uuid,jsonb), public.get_finance_report(integer) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.set_finance_reference(text,uuid,jsonb), public.get_finance_report(integer) TO authenticated;

DO $verify$
DECLARE r text; f text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    IF has_table_privilege(r, 'private.finance_indents', 'SELECT,INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'Unexpected table grant'; END IF;
    FOREACH f IN ARRAY ARRAY['public.set_finance_reference(text,uuid,jsonb)','public.get_finance_report(integer)','public.get_project_finance(uuid)',
        'private.finance_claim_json(private.finance_claims,private.projects)'] LOOP
      IF has_function_privilege(r, f, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND f LIKE 'public.%') THEN
        RAISE EXCEPTION 'Unexpected privilege: % %', r, f; END IF;
    END LOOP;
  END LOOP;
  IF (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;
$verify$;
COMMIT;
SELECT 'LAPORAN KEWANGAN DIPASANG' AS result;
