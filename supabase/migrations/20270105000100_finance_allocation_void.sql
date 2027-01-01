-- UPP ONE | V1.4.1 | Batalkan rekod peruntukan yang tersilap.
-- Rekod yang dibatalkan tidak lagi dikira tetapi kekal dalam sejarah bersama
-- sebabnya. Pindahan dibatalkan pada kedua-dua belah. Tiada rekod dipadam.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
DECLARE f record;
BEGIN
  FOR f IN SELECT * FROM (VALUES ('private.finance_allocation_total(uuid)','bda69e21027dce8ffb3f444b2bfa799f'),
      ('public.get_finance_overview(integer)','d6a329f85d1c31f57412b171eeb9113f'),
      ('public.get_finance_allocation(uuid)','e4c780abcb37d774f2dd6532dd71f9c6')) AS x(sig, hash) LOOP
    IF (SELECT md5(regexp_replace(prosrc, '\s+', '', 'g')) FROM pg_catalog.pg_proc WHERE oid = to_regprocedure(f.sig))
       IS DISTINCT FROM f.hash THEN
      RAISE EXCEPTION 'Function differs from reviewed source: %', f.sig;
    END IF;
  END LOOP;
END;
$preflight$;

ALTER TABLE private.finance_entries
  ADD COLUMN is_void boolean NOT NULL DEFAULT false,
  ADD COLUMN void_reason text CHECK (char_length(void_reason) <= 4000),
  ADD COLUMN voided_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  ADD CONSTRAINT finance_entries_void CHECK (is_void = (void_reason IS NOT NULL) AND is_void = (voided_by IS NOT NULL));
DROP INDEX private.finance_entries_one_original;
CREATE UNIQUE INDEX finance_entries_one_original ON private.finance_entries (allocation_id) WHERE kind = 'original' AND NOT is_void;

-- Hanya pembatalan dibenarkan; amaun dan butiran lain kekal terkunci.
CREATE FUNCTION private.finance_guard_entry() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF TG_OP = 'DELETE' OR OLD.is_void OR NOT NEW.is_void
     OR to_jsonb(NEW) - ARRAY['is_void','void_reason','voided_by'] IS DISTINCT FROM to_jsonb(OLD) - ARRAY['is_void','void_reason','voided_by'] THEN
    RAISE EXCEPTION 'Finance ledger is append-only' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$fn$;
DROP TRIGGER deny_change ON private.finance_entries;
CREATE TRIGGER deny_change BEFORE UPDATE OR DELETE ON private.finance_entries FOR EACH ROW EXECUTE FUNCTION private.finance_guard_entry();

CREATE OR REPLACE FUNCTION private.finance_allocation_total(p_id uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(sum(CASE WHEN e.kind IN ('reduction','transfer_out') THEN -e.amount ELSE e.amount END), 0)
  FROM private.finance_entries e WHERE e.allocation_id = p_id AND NOT e.is_void;
$fn$;


CREATE OR REPLACE FUNCTION public.get_finance_overview(p_year integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_rows jsonb; v_total jsonb; v_attention jsonb;
BEGIN
  PERFORM private.finance_require_access();
  IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 THEN RAISE EXCEPTION 'Invalid year' USING ERRCODE = '22023'; END IF;
  WITH lines AS (
    SELECT l.source, l.vote_code, sum(l.committed) AS committed, sum(l.paid) AS paid FROM private.finance_year_lines(p_year) l GROUP BY 1, 2
  ), entries AS (
    SELECT a.id, a.source, a.vote_code,
      COALESCE(sum(e.amount) FILTER (WHERE NOT e.is_void AND e.kind = 'original'), 0) AS original,
      COALESCE(sum(e.amount) FILTER (WHERE NOT e.is_void AND e.kind = 'addition'), 0) AS addition,
      COALESCE(sum(e.amount) FILTER (WHERE NOT e.is_void AND e.kind = 'reduction'), 0) AS reduction,
      COALESCE(sum(e.amount) FILTER (WHERE NOT e.is_void AND e.kind = 'transfer_in'), 0) - COALESCE(sum(e.amount) FILTER (WHERE NOT e.is_void AND e.kind = 'transfer_out'), 0) AS transfer
    FROM private.finance_allocations a JOIN private.finance_entries e ON e.allocation_id = a.id WHERE a.year = p_year GROUP BY a.id
  ), rows AS (
    SELECT e.id, COALESCE(e.source, l.source) AS source, COALESCE(e.vote_code, l.vote_code) AS vote_code,
      COALESCE(e.original, 0) AS original, COALESCE(e.addition, 0) AS addition, COALESCE(e.reduction, 0) AS reduction, COALESCE(e.transfer, 0) AS transfer,
      COALESCE(e.original + e.addition - e.reduction + e.transfer, 0) AS allocation,
      COALESCE(l.committed, 0) AS committed, COALESCE(l.paid, 0) AS paid
    FROM entries e FULL JOIN lines l ON l.source = e.source AND COALESCE(l.vote_code, '') = COALESCE(e.vote_code, '')
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object('allocation_id', r.id, 'source', r.source, 'vote_code', r.vote_code,
      'vote_name', (SELECT v.name FROM private.finance_votes v WHERE v.code = r.vote_code),
      'original', r.original::text, 'addition', r.addition::text, 'reduction', r.reduction::text, 'transfer', r.transfer::text,
      'allocation', r.allocation::text, 'committed', r.committed::text, 'paid', r.paid::text,
      'uncommitted', (r.allocation - r.committed)::text)
      ORDER BY r.source <> 'P73', r.source, r.vote_code NULLS LAST), '[]'::jsonb),
    jsonb_build_object('allocation', COALESCE(sum(r.allocation), 0)::text, 'committed', COALESCE(sum(r.committed), 0)::text,
      'paid', COALESCE(sum(r.paid), 0)::text, 'uncommitted', COALESCE(sum(r.allocation - r.committed), 0)::text)
  INTO v_rows, v_total FROM rows r;
  SELECT jsonb_build_object(
    'checking', count(*) FILTER (WHERE c.status IN ('received','checking')),
    'certifying', count(*) FILTER (WHERE c.status = 'certifying'),
    'processing', count(*) FILTER (WHERE c.status IN ('complete','submitted')),
    'queried', count(*) FILTER (WHERE c.status = 'queried'),
    'no_claim', (SELECT count(*) FROM private.projects p WHERE p.award_date IS NOT NULL AND p.contract_price IS NOT NULL
      AND p.phase NOT IN ('closed','cancelled')
      AND NOT EXISTS (SELECT 1 FROM private.finance_claims x WHERE x.project_id = p.id AND x.status <> 'cancelled')))
  INTO v_attention FROM private.finance_claims c;
  RETURN jsonb_build_object('year', p_year, 'can_manage', private.finance_is_clerk(), 'rows', v_rows, 'total', v_total, 'attention', v_attention,
    'votes', (SELECT jsonb_agg(jsonb_build_object('code', v.code, 'name', v.name) ORDER BY v.code) FROM private.finance_votes v));
END;
$fn$;


CREATE OR REPLACE FUNCTION public.get_finance_allocation(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE a private.finance_allocations;
BEGIN
  PERFORM private.finance_require_access();
  SELECT x.* INTO a FROM private.finance_allocations x WHERE x.id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Allocation not found' USING ERRCODE = 'P0002'; END IF;
  RETURN jsonb_build_object('id', a.id, 'total', private.finance_allocation_total(a.id)::text, 'can_void', private.finance_is_clerk(),
    'entries', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'amount', e.amount::text, 'entry_date', e.entry_date,
        'reference', e.reference, 'note', e.note,
        'is_void', e.is_void, 'void_reason', e.void_reason, 'created_by_name', private.task_person(e.created_by), 'created_at', e.created_at)
        ORDER BY e.created_at DESC, e.id), '[]'::jsonb) FROM private.finance_entries e WHERE e.allocation_id = a.id));
END;
$fn$;


CREATE FUNCTION public.void_finance_allocation(p_entry_id uuid, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE e private.finance_entries; v_note text;
BEGIN
  PERFORM private.finance_lock_clerk();
  v_note := private.task_note(p_note, true);
  SELECT x.* INTO e FROM private.finance_entries x WHERE x.id = p_entry_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Allocation entry not found' USING ERRCODE = 'P0002'; END IF;
  IF e.is_void THEN RETURN private.project_result('unchanged', e.id, 1); END IF;
  UPDATE private.finance_entries x SET is_void = true, void_reason = v_note, voided_by = auth.uid()
    WHERE x.created_by = e.created_by AND x.request_id = e.request_id;
  IF EXISTS (SELECT 1 FROM private.finance_entries x WHERE x.created_by = e.created_by AND x.request_id = e.request_id
      AND private.finance_allocation_total(x.allocation_id) < 0) THEN
    RAISE EXCEPTION 'Allocation would become negative' USING ERRCODE = '22023';
  END IF;
  PERFORM private.finance_record_event(NULL, NULL, 'allocation', 'Rekod peruntukan dibatalkan: ' || private.finance_money_label(e.amount), v_note,
    jsonb_build_object('entry_id', e.id, 'kind', e.kind));
  RETURN private.project_result('updated', e.id, 1);
END;
$fn$;
REVOKE ALL ON FUNCTION private.finance_guard_entry(), public.void_finance_allocation(uuid,text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.void_finance_allocation(uuid,text) TO authenticated;

DO $verify$
DECLARE r text; f text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    FOREACH f IN ARRAY ARRAY['public.void_finance_allocation(uuid,text)','public.get_finance_overview(integer)','public.get_finance_allocation(uuid)',
        'private.finance_allocation_total(uuid)','private.finance_guard_entry()'] LOOP
      IF has_function_privilege(r, f, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND f LIKE 'public.%') THEN
        RAISE EXCEPTION 'Unexpected privilege: % %', r, f;
      END IF;
    END LOOP;
  END LOOP;
END;
$verify$;
COMMIT;
SELECT 'PEMBATALAN PERUNTUKAN DIPASANG' AS result;
