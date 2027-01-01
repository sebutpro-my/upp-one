-- UPP ONE | Fasa 6A | Peruntukan & Kewangan V1.
-- Peruntukan ikut vot, pecahan vot dan unjuran projek, APK, komitmen automatik,
-- tuntutan kontraktor dan rekod bayaran. Sistem ini merekod sahaja; bayaran
-- sebenar dibuat melalui sistem kewangan rasmi.
-- Migration tambahan sahaja. 154 kebenaran peranan TIDAK diubah:
--   finance.create           -> Pembantu Kewangan (peruntukan, tuntutan, bayaran)
--   projects.update + PIC    -> perakuan, APK dan unjuran
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN RAISE EXCEPTION 'Run as postgres'; END IF;
  IF to_regclass('private.finance_votes') IS NOT NULL THEN
    RAISE EXCEPTION 'Finance module already exists; inspect before proceeding';
  END IF;
  IF to_regclass('private.project_visits') IS NULL
     OR to_regprocedure('private.project_notify(uuid,uuid,uuid,text,text)') IS NULL THEN
    RAISE EXCEPTION 'Project monitoring (20270102000100) must be installed first';
  END IF;
  IF (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN
    RAISE EXCEPTION 'Foundation baseline mismatch';
  END IF;
  IF (SELECT array_agg(role_code ORDER BY role_code) FROM public.role_permission_assignments
      WHERE permission_code = 'finance.create') IS DISTINCT FROM ARRAY['finance']::text[] THEN
    RAISE EXCEPTION 'Unexpected finance.create assignment';
  END IF;
END;
$preflight$;

-- 1. STORAGE -----------------------------------------------------------------
CREATE TABLE private.finance_votes (
  code text PRIMARY KEY CHECK (code ~ '^[0-9]{5}$'),
  name text NOT NULL,
  source text NOT NULL DEFAULT 'P73' CHECK (source = 'P73')
);
INSERT INTO private.finance_votes(code, name) VALUES
  ('73001','Pusat Islam Iskandar Johor'),
  ('73002','Sekolah Agama dan Pejabat Pendidikan Islam Negeri Johor'),
  ('73003','Kenderaan Penguatkuasaan dan Jentera'),
  ('73004','Kelengkapan Masjid-Masjid'),
  ('73005','Rumah Pegawai, Guru-Guru Agama dan Kakitangan Jabatan Agama Islam'),
  ('73006','Kelengkapan dan Kemudahan di Makam Diraja dan Tanah Perkuburan'),
  ('73007','Bangunan-Bangunan Pejabat Agama Islam Negeri Johor'),
  ('73008','Masjid-Masjid Johor'),
  ('73009','Bangunan-Bangunan Mahkamah Syariah Negeri Johor'),
  ('73010','Bangunan-Bangunan Jabatan Mufti Johor');

CREATE TABLE private.finance_allocations (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  year integer NOT NULL CHECK (year BETWEEN 2000 AND 2100),
  source text NOT NULL CHECK (source IN ('P73','MAINJ','PMB','L171','L172','LKWA')),
  vote_code text REFERENCES private.finance_votes(code) ON DELETE RESTRICT,
  CONSTRAINT finance_allocations_vote CHECK ((source = 'P73') = (vote_code IS NOT NULL))
);
CREATE UNIQUE INDEX finance_allocations_key ON private.finance_allocations (year, source, COALESCE(vote_code, ''));

-- Lejar tambah-sahaja: kesilapan dibetulkan dengan rekod baharu, bukan dipadam.
CREATE TABLE private.finance_entries (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  allocation_id uuid NOT NULL REFERENCES private.finance_allocations(id) ON DELETE RESTRICT,
  kind text NOT NULL CHECK (kind IN ('original','addition','reduction','transfer_in','transfer_out')),
  amount numeric(14,2) NOT NULL CHECK (amount > 0),
  entry_date date NOT NULL,
  reference text CHECK (char_length(reference) <= 100),
  note text CHECK (char_length(note) <= 4000),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT finance_entries_request UNIQUE (created_by, request_id, kind)
);
CREATE INDEX finance_entries_allocation_idx ON private.finance_entries (allocation_id, created_at);
CREATE UNIQUE INDEX finance_entries_one_original ON private.finance_entries (allocation_id) WHERE kind = 'original';

CREATE TABLE private.finance_plans (
  project_id uuid PRIMARY KEY REFERENCES private.projects(id) ON DELETE RESTRICT,
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0)
);

CREATE TABLE private.finance_projections (
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  year integer NOT NULL CHECK (year BETWEEN 2000 AND 2100),
  amount numeric(14,2) NOT NULL CHECK (amount > 0),
  PRIMARY KEY (project_id, year)
);

CREATE TABLE private.finance_project_votes (
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  year integer NOT NULL CHECK (year BETWEEN 2000 AND 2100),
  vote_code text NOT NULL REFERENCES private.finance_votes(code) ON DELETE RESTRICT,
  amount numeric(14,2) NOT NULL CHECK (amount > 0),
  PRIMARY KEY (project_id, year, vote_code)
);

-- Arahan Perubahan Kerja yang TELAH diluluskan. Negatif bagi pengurangan.
CREATE TABLE private.finance_variations (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  reference text NOT NULL CHECK (char_length(reference) BETWEEN 1 AND 100),
  amount numeric(14,2) NOT NULL CHECK (amount <> 0),
  approved_date date NOT NULL,
  note text CHECK (char_length(note) <= 4000),
  is_void boolean NOT NULL DEFAULT false,
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT finance_variations_request UNIQUE (created_by, request_id)
);
CREATE UNIQUE INDEX finance_variations_reference ON private.finance_variations (project_id, lower(reference)) WHERE NOT is_void;

CREATE TABLE private.finance_claims (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  claim_no text NOT NULL CHECK (char_length(claim_no) BETWEEN 1 AND 100),
  kind text NOT NULL CHECK (kind IN ('interim','completion','final')),
  received_date date NOT NULL,
  amount_claimed numeric(14,2) NOT NULL CHECK (amount_claimed > 0),
  amount_certified numeric(14,2) CHECK (amount_certified > 0 AND amount_certified <= amount_claimed),
  certified_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  certified_at timestamptz,
  status text NOT NULL DEFAULT 'received' CHECK (status IN ('received','checking','certifying','complete','submitted','paid','queried','cancelled')),
  query_reason text CHECK (char_length(query_reason) <= 4000),
  documents text[] NOT NULL DEFAULT '{}' CHECK (documents <@ ARRAY['award','invoice','certificate','completion','variation','extension','progress','other']::text[]),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  CONSTRAINT finance_claims_request UNIQUE (created_by, request_id),
  CONSTRAINT finance_claims_certified CHECK ((amount_certified IS NULL) = (certified_by IS NULL) AND (certified_by IS NULL) = (certified_at IS NULL)),
  CONSTRAINT finance_claims_ready CHECK (status NOT IN ('complete','submitted','paid') OR amount_certified IS NOT NULL),
  CONSTRAINT finance_claims_query CHECK (status <> 'queried' OR query_reason IS NOT NULL)
);
CREATE UNIQUE INDEX finance_claims_number ON private.finance_claims (project_id, lower(claim_no)) WHERE status <> 'cancelled';
CREATE INDEX finance_claims_status_idx ON private.finance_claims (status, received_date, id);

-- settled: nilai kontrak yang selesai. Wang tahanan masih terhutang kepada
-- kontraktor, jadi ia kekal dalam baki kontrak sehingga dilepaskan.
CREATE TABLE private.finance_payments (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  claim_id uuid NOT NULL REFERENCES private.finance_claims(id) ON DELETE RESTRICT,
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  voucher_no text NOT NULL CHECK (char_length(voucher_no) BETWEEN 1 AND 100),
  payment_date date NOT NULL,
  source text NOT NULL CHECK (source IN ('P73','MAINJ','PMB','L171','L172','LKWA')),
  vote_code text REFERENCES private.finance_votes(code) ON DELETE RESTRICT,
  gross numeric(14,2) NOT NULL CHECK (gross > 0),
  retention numeric(14,2) NOT NULL DEFAULT 0 CHECK (retention >= 0),
  lad numeric(14,2) NOT NULL DEFAULT 0 CHECK (lad >= 0),
  deduction numeric(14,2) NOT NULL DEFAULT 0 CHECK (deduction >= 0),
  settled numeric(14,2) GENERATED ALWAYS AS (gross - retention) STORED,
  note text CHECK (char_length(note) <= 4000),
  is_void boolean NOT NULL DEFAULT false,
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT finance_payments_request UNIQUE (created_by, request_id),
  CONSTRAINT finance_payments_vote CHECK ((source = 'P73') = (vote_code IS NOT NULL)),
  CONSTRAINT finance_payments_net CHECK (retention + lad + deduction <= gross)
);
CREATE UNIQUE INDEX finance_payments_voucher ON private.finance_payments (lower(voucher_no), source, COALESCE(vote_code, '')) WHERE NOT is_void;
CREATE INDEX finance_payments_project_idx ON private.finance_payments (project_id, payment_date) WHERE NOT is_void;
CREATE INDEX finance_payments_claim_idx ON private.finance_payments (claim_id) WHERE NOT is_void;

CREATE TABLE private.finance_events (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  project_id uuid REFERENCES private.projects(id) ON DELETE RESTRICT,
  claim_id uuid REFERENCES private.finance_claims(id) ON DELETE RESTRICT,
  event text NOT NULL,
  actor_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  summary text NOT NULL CHECK (char_length(summary) <= 300),
  note text CHECK (char_length(note) <= 4000),
  changes jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX finance_events_project_idx ON private.finance_events (project_id, created_at DESC, id DESC);

-- 2. PERATURAN --------------------------------------------------------------------
CREATE FUNCTION private.finance_require_access() RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
BEGIN
  IF auth.uid() IS NULL OR private.is_authorized_session() IS NOT TRUE
     OR private.is_access_eligible() IS NOT TRUE
     OR private.has_permission('finance.view') IS NOT TRUE THEN
    RAISE EXCEPTION 'Finance access denied' USING ERRCODE = '42501';
  END IF;
  RETURN auth.uid();
END;
$fn$;

CREATE FUNCTION private.finance_is_clerk() RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(private.has_permission('finance.view') IS TRUE AND private.has_permission('finance.create') IS TRUE, false);
$fn$;

CREATE FUNCTION private.finance_is_pic(p_row private.projects) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(p_row.pic_user_id = auth.uid() AND private.has_permission('finance.view') IS TRUE
    AND private.has_permission('finance.update') IS TRUE AND private.has_permission('projects.update') IS TRUE, false);
$fn$;

CREATE FUNCTION private.finance_lock_clerk() RETURNS uuid
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE v uuid;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  v := private.finance_require_access();
  IF NOT private.finance_is_clerk() THEN RAISE EXCEPTION 'Finance recording denied' USING ERRCODE = '42501'; END IF;
  RETURN v;
END;
$fn$;

CREATE FUNCTION private.finance_lock_project(p_id uuid) RETURNS private.projects
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  PERFORM private.finance_require_access();
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  RETURN p;
END;
$fn$;

CREATE FUNCTION private.finance_contract_value(p_row private.projects) RETURNS numeric
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT p_row.contract_price + COALESCE((SELECT sum(v.amount) FROM private.finance_variations v
    WHERE v.project_id = p_row.id AND NOT v.is_void), 0);
$fn$;

CREATE FUNCTION private.finance_settled(p_project uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(sum(y.settled), 0) FROM private.finance_payments y WHERE y.project_id = p_project AND NOT y.is_void;
$fn$;

-- Nilai kontrak yang sudah diperakukan. Wang tahanan boleh dituntut semula.
CREATE FUNCTION private.finance_certified(p_project uuid, p_except uuid DEFAULT NULL) RETURNS numeric
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE((SELECT sum(c.amount_certified) FROM private.finance_claims c
      WHERE c.project_id = p_project AND c.status <> 'cancelled' AND c.id IS DISTINCT FROM p_except), 0)
    - COALESCE((SELECT sum(y.retention) FROM private.finance_payments y
      WHERE y.project_id = p_project AND NOT y.is_void AND y.claim_id IS DISTINCT FROM p_except), 0);
$fn$;

CREATE FUNCTION private.finance_allocation_total(p_id uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(sum(CASE WHEN e.kind IN ('reduction','transfer_out') THEN -e.amount ELSE e.amount END), 0)
  FROM private.finance_entries e WHERE e.allocation_id = p_id;
$fn$;

-- Komitmen dan bayaran bagi setiap projek, sumber dan vot dalam satu tahun.
-- Komitmen bermula apabila SST / Inden direkod (tarikh dan harga kontrak).
--   Projek satu tahun / tahun akhir : baki kontrak belum dibayar pada awal tahun.
--   Projek dengan tahun berikutnya  : terhad kepada peruntukan tahun itu.
--   Ditutup / dibatalkan            : hanya yang sudah dibayar (baki dilepaskan).
CREATE FUNCTION private.finance_year_lines(p_year integer)
RETURNS TABLE (project_id uuid, source text, vote_code text, committed numeric, paid numeric)
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  WITH pay AS (
    SELECT y.project_id, y.source, y.vote_code,
      COALESCE(sum(y.settled) FILTER (WHERE extract(year FROM y.payment_date) < p_year), 0) AS before,
      COALESCE(sum(y.settled) FILTER (WHERE extract(year FROM y.payment_date) = p_year), 0) AS settled,
      COALESCE(sum(y.lad) FILTER (WHERE extract(year FROM y.payment_date) = p_year), 0) AS lad
    FROM private.finance_payments y WHERE NOT y.is_void GROUP BY 1, 2, 3
  ), total AS (
    SELECT t.project_id, sum(t.before) AS before, sum(t.settled) AS settled FROM pay t GROUP BY 1
  ), base AS (
    SELECT p.id, NULLIF(btrim(p.budget_code), '') AS budget_code, COALESCE(t.settled, 0) AS settled,
      private.finance_contract_value(p) - COALESCE(t.before, 0) AS balance,
      (SELECT COALESCE(sum(f.amount), 0) FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = p_year) AS funded,
      EXISTS (SELECT 1 FROM private.project_fundings f WHERE f.project_id = p.id AND f.year > p_year AND f.amount > 0)
        OR EXISTS (SELECT 1 FROM private.finance_projections j WHERE j.project_id = p.id AND j.year > p_year) AS continues,
      p.phase IN ('closed','cancelled') AND NOT EXISTS (SELECT 1 FROM private.finance_claims c
        WHERE c.project_id = p.id AND c.status NOT IN ('paid','cancelled')) AS released,
      COALESCE((SELECT max(f.year) FROM private.project_fundings f WHERE f.project_id = p.id AND f.year <= p_year),
        (SELECT min(f.year) FROM private.project_fundings f WHERE f.project_id = p.id)) AS fund_year
    FROM private.projects p LEFT JOIN total t ON t.project_id = p.id
    WHERE COALESCE(t.settled, 0) > 0 OR (p.award_date IS NOT NULL AND p.contract_price IS NOT NULL
      AND extract(year FROM p.award_date) <= p_year
      AND (p_year <= extract(year FROM private.task_today())
        OR EXISTS (SELECT 1 FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = p_year)))
  ), need AS (
    SELECT b.*, CASE WHEN b.released THEN b.settled
      ELSE greatest(CASE WHEN b.continues THEN least(b.balance, b.funded) ELSE b.balance END, b.settled, 0) END AS amount
    FROM base b
  ), weight AS (
    SELECT n.id, f.source, NULL::text AS vote_code, f.amount AS weight
    FROM need n JOIN private.project_fundings f ON f.project_id = n.id AND f.year = n.fund_year WHERE f.source <> 'P73'
    UNION ALL
    SELECT n.id, 'P73', s.vote_code, f.amount * s.share
    FROM need n JOIN private.project_fundings f ON f.project_id = n.id AND f.year = n.fund_year AND f.source = 'P73'
    CROSS JOIN LATERAL (
      SELECT v.vote_code, v.amount / sum(v.amount) OVER () AS share FROM private.finance_project_votes v
      WHERE v.project_id = n.id AND v.year = n.fund_year
      UNION ALL
      SELECT (SELECT o.code FROM private.finance_votes o WHERE o.code = n.budget_code), 1
      WHERE NOT EXISTS (SELECT 1 FROM private.finance_project_votes v WHERE v.project_id = n.id AND v.year = n.fund_year)) s
  ), target AS (
    SELECT w.id, w.source, w.vote_code,
      n.amount * CASE WHEN sum(w.weight) OVER (PARTITION BY w.id) > 0
        THEN w.weight / sum(w.weight) OVER (PARTITION BY w.id)
        ELSE 1.0 / count(*) OVER (PARTITION BY w.id) END AS amount
    FROM weight w JOIN need n ON n.id = w.id
  ), line AS (
    SELECT COALESCE(t.id, y.project_id) AS id, COALESCE(t.source, y.source) AS source, COALESCE(t.vote_code, y.vote_code) AS vote_code,
      COALESCE(y.settled, 0) AS settled, COALESCE(y.lad, 0) AS lad,
      greatest(COALESCE(t.amount, 0) - COALESCE(y.settled, 0), 0) AS room
    FROM target t FULL JOIN (SELECT * FROM pay WHERE settled > 0) y
      ON y.project_id = t.id AND y.source = t.source AND COALESCE(y.vote_code, '') = COALESCE(t.vote_code, '')
  ), spread AS (
    SELECT l.*, n.amount - n.settled AS extra,
      sum(l.room) OVER w AS running, sum(l.room) OVER (PARTITION BY l.id) AS room_total
    FROM line l JOIN need n ON n.id = l.id
    WINDOW w AS (PARTITION BY l.id ORDER BY l.source, l.vote_code NULLS FIRST)
  )
  SELECT s.id, s.source, s.vote_code,
    s.settled - s.lad + CASE WHEN s.room_total > 0
      THEN round(s.extra * s.running / s.room_total, 2) - round(s.extra * (s.running - s.room) / s.room_total, 2) ELSE 0 END,
    s.settled - s.lad
  FROM spread s WHERE s.settled > 0 OR s.extra > 0;
$fn$;

-- Nilai kontrak tidak boleh jatuh di bawah jumlah yang sudah dibayar.
CREATE FUNCTION private.finance_guard_contract() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF (NEW.contract_price, NEW.award_date) IS DISTINCT FROM (OLD.contract_price, OLD.award_date)
     AND EXISTS (SELECT 1 FROM private.finance_claims c WHERE c.project_id = NEW.id AND c.status <> 'cancelled')
     AND (NEW.contract_price IS NULL OR NEW.award_date IS NULL
       OR private.finance_contract_value(NEW) < greatest(private.finance_settled(NEW.id), private.finance_certified(NEW.id))) THEN
    RAISE EXCEPTION 'Contract is below recorded claims' USING ERRCODE = '22023';
  END IF;
  RETURN NEW;
END;
$fn$;
CREATE TRIGGER finance_guard_contract BEFORE UPDATE ON private.projects FOR EACH ROW EXECUTE FUNCTION private.finance_guard_contract();

CREATE FUNCTION private.finance_record_event(p_project uuid, p_claim uuid, p_event text, p_summary text, p_note text DEFAULT NULL, p_changes jsonb DEFAULT '{}'::jsonb) RETURNS uuid
LANGUAGE sql VOLATILE SET search_path = '' AS $fn$
  INSERT INTO private.finance_events(project_id, claim_id, event, actor_user_id, summary, note, changes)
  VALUES (p_project, p_claim, p_event, auth.uid(), left(p_summary, 300), p_note, COALESCE(p_changes, '{}'::jsonb)) RETURNING id;
$fn$;

CREATE FUNCTION private.finance_money_label(p_amount numeric) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT CASE WHEN p_amount < 0 THEN '-' ELSE '' END || 'RM ' || pg_catalog.to_char(abs(p_amount), 'FM999,999,999,990.00');
$fn$;

CREATE FUNCTION private.finance_day(p_data jsonb, p_key text) RETURNS date
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE d date := private.project_date(p_data, p_key);
BEGIN
  IF d IS NULL OR d < DATE '2000-01-01' OR d > private.task_today() THEN
    RAISE EXCEPTION 'Invalid date' USING ERRCODE = '22023';
  END IF;
  RETURN d;
END;
$fn$;

CREATE FUNCTION private.finance_bucket(p_source text, p_vote text) RETURNS void
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
BEGIN
  IF p_source IS NULL OR p_source NOT IN ('P73','MAINJ','PMB','L171','L172','LKWA') OR (p_source = 'P73') <> (p_vote IS NOT NULL)
     OR (p_vote IS NOT NULL AND NOT EXISTS (SELECT 1 FROM private.finance_votes v WHERE v.code = p_vote)) THEN
    RAISE EXCEPTION 'Invalid source or vote' USING ERRCODE = '22023';
  END IF;
END;
$fn$;

CREATE FUNCTION private.finance_claim_actions(p_claim private.finance_claims, p_project private.projects) RETURNS text[]
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  WITH ctx AS (SELECT private.finance_is_clerk() AS clerk, private.finance_is_pic(p_project) AS pic, p_claim.status AS s,
    EXISTS (SELECT 1 FROM private.finance_payments y WHERE y.claim_id = p_claim.id AND NOT y.is_void) AS has_payment)
  SELECT COALESCE(array_agg(a.code ORDER BY a.ord) FILTER (WHERE a.allowed), '{}'::text[])
  FROM ctx CROSS JOIN LATERAL (VALUES
    (1,'certify', pic AND s IN ('received','checking','certifying','complete') AND NOT has_payment),
    (2,'check', clerk AND s = 'received'),
    (3,'request', clerk AND s = 'checking'),
    (4,'complete', clerk AND s IN ('checking','certifying') AND p_claim.amount_certified IS NOT NULL
        AND p_claim.documents @> ARRAY['award','invoice','certificate','progress']::text[]),
    (5,'submit', clerk AND s = 'complete'),
    (6,'pay', clerk AND s = 'submitted'),
    (7,'query', clerk AND s IN ('received','checking','certifying','complete','submitted') AND NOT has_payment),
    (8,'resume', clerk AND s = 'queried'),
    (9,'edit', clerk AND s IN ('received','checking','certifying','queried') AND p_claim.amount_certified IS NULL),
    (10,'documents', clerk AND s NOT IN ('paid','cancelled')),
    (11,'cancel', clerk AND s NOT IN ('paid','cancelled') AND NOT has_payment)) AS a(ord, code, allowed);
$fn$;

CREATE FUNCTION private.finance_claim_json(p_claim private.finance_claims, p_project private.projects) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object('id', p_claim.id, 'project_id', p_claim.project_id, 'claim_no', p_claim.claim_no, 'kind', p_claim.kind,
    'received_date', p_claim.received_date, 'amount_claimed', p_claim.amount_claimed::text, 'amount_certified', p_claim.amount_certified::text,
    'certified_by_name', CASE WHEN p_claim.certified_by IS NOT NULL THEN private.task_person(p_claim.certified_by) END,
    'status', p_claim.status, 'query_reason', p_claim.query_reason, 'documents', to_jsonb(p_claim.documents),
    'version', p_claim.version, 'actions', to_jsonb(private.finance_claim_actions(p_claim, p_project)),
    'paid', (SELECT COALESCE(sum(y.gross), 0)::text FROM private.finance_payments y WHERE y.claim_id = p_claim.id AND NOT y.is_void),
    'project_title', p_project.title, 'project_no', COALESCE(p_project.quotation_no, p_project.reference_no),
    'contractor_name', p_project.contractor_name);
$fn$;

CREATE FUNCTION private.finance_page(p_limit integer, p_offset integer, p_search text) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
DECLARE v text := lower(NULLIF(btrim(p_search), ''));
BEGIN
  IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000
     OR char_length(v) > 200 OR v ~ '[[:cntrl:]]' THEN
    RAISE EXCEPTION 'Invalid finance filter' USING ERRCODE = '22023';
  END IF;
  RETURN v;
END;
$fn$;

CREATE FUNCTION private.finance_project_match(p_row private.projects, p_search text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT p_search IS NULL OR strpos(lower(concat_ws(' ', p_row.title, p_row.reference_no, p_row.quotation_no, p_row.contractor_name, p_row.budget_code)), p_search) > 0;
$fn$;

-- 3. BACAAN ---------------------------------------------------------------------------
CREATE FUNCTION public.get_finance_overview(p_year integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_rows jsonb; v_total jsonb; v_attention jsonb;
BEGIN
  PERFORM private.finance_require_access();
  IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 THEN RAISE EXCEPTION 'Invalid year' USING ERRCODE = '22023'; END IF;
  WITH lines AS (
    SELECT l.source, l.vote_code, sum(l.committed) AS committed, sum(l.paid) AS paid FROM private.finance_year_lines(p_year) l GROUP BY 1, 2
  ), entries AS (
    SELECT a.id, a.source, a.vote_code,
      COALESCE(sum(e.amount) FILTER (WHERE e.kind = 'original'), 0) AS original,
      COALESCE(sum(e.amount) FILTER (WHERE e.kind = 'addition'), 0) AS addition,
      COALESCE(sum(e.amount) FILTER (WHERE e.kind = 'reduction'), 0) AS reduction,
      COALESCE(sum(e.amount) FILTER (WHERE e.kind = 'transfer_in'), 0) - COALESCE(sum(e.amount) FILTER (WHERE e.kind = 'transfer_out'), 0) AS transfer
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

CREATE FUNCTION public.get_finance_allocation(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE a private.finance_allocations;
BEGIN
  PERFORM private.finance_require_access();
  SELECT x.* INTO a FROM private.finance_allocations x WHERE x.id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Allocation not found' USING ERRCODE = 'P0002'; END IF;
  RETURN jsonb_build_object('id', a.id, 'total', private.finance_allocation_total(a.id)::text,
    'entries', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'amount', e.amount::text, 'entry_date', e.entry_date,
        'reference', e.reference, 'note', e.note, 'created_by_name', private.task_person(e.created_by), 'created_at', e.created_at)
        ORDER BY e.created_at DESC, e.id), '[]'::jsonb) FROM private.finance_entries e WHERE e.allocation_id = a.id));
END;
$fn$;

CREATE FUNCTION public.list_finance_commitments(p_year integer, p_view text DEFAULT 'all', p_search text DEFAULT NULL, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_search text; v jsonb;
BEGIN
  PERFORM private.finance_require_access();
  v_search := private.finance_page(p_limit, p_offset, p_search);
  IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 OR p_view IS NULL OR p_view NOT IN ('all','no_claim','no_vote') THEN
    RAISE EXCEPTION 'Invalid finance filter' USING ERRCODE = '22023';
  END IF;
  WITH lines AS (
    SELECT l.project_id, sum(l.committed) AS committed, sum(l.paid) AS paid, bool_or(l.source = 'P73' AND l.vote_code IS NULL) AS no_vote,
      jsonb_agg(COALESCE(l.vote_code, l.source) ORDER BY l.source, l.vote_code) AS votes
    FROM private.finance_year_lines(p_year) l GROUP BY 1
  ), page AS (
    SELECT p, l.committed, l.paid, l.votes, p.created_at, p.id FROM private.projects p LEFT JOIN lines l ON l.project_id = p.id
    WHERE private.finance_project_match(p, v_search) AND CASE p_view
      WHEN 'no_claim' THEN p.award_date IS NOT NULL AND p.contract_price IS NOT NULL AND p.phase NOT IN ('closed','cancelled')
        AND NOT EXISTS (SELECT 1 FROM private.finance_claims x WHERE x.project_id = p.id AND x.status <> 'cancelled')
      WHEN 'no_vote' THEN l.no_vote
      ELSE l.project_id IS NOT NULL END
    ORDER BY p.created_at DESC, p.id DESC LIMIT p_limit + 1 OFFSET p_offset
  ), shown AS (SELECT * FROM page ORDER BY created_at DESC, id DESC LIMIT p_limit)
  SELECT jsonb_build_object('has_more', (SELECT count(*) > p_limit FROM page), 'items', COALESCE(jsonb_agg(jsonb_build_object(
      'id', s.id, 'project_no', COALESCE((s.p).quotation_no, (s.p).reference_no), 'title', (s.p).title, 'contractor_name', (s.p).contractor_name,
      'kind', (s.p).kind, 'ceiling_cost', (s.p).ceiling_cost::text, 'contract_value', private.finance_contract_value(s.p)::text,
      'committed', COALESCE(s.committed, 0)::text, 'paid', COALESCE(s.paid, 0)::text, 'votes', COALESCE(s.votes, '[]'::jsonb),
      'balance', (private.finance_contract_value(s.p) - private.finance_settled(s.id))::text) ORDER BY s.created_at DESC, s.id DESC), '[]'::jsonb))
  INTO v FROM shown s;
  RETURN v;
END;
$fn$;

CREATE FUNCTION public.list_finance_claims(p_view text DEFAULT 'open', p_search text DEFAULT NULL, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_search text; v jsonb;
BEGIN
  PERFORM private.finance_require_access();
  v_search := private.finance_page(p_limit, p_offset, p_search);
  IF p_view IS NULL OR p_view NOT IN ('open','checking','certifying','processing','queried','paid','all') THEN
    RAISE EXCEPTION 'Invalid finance filter' USING ERRCODE = '22023';
  END IF;
  WITH page AS (
    SELECT c, p, c.received_date, c.id FROM private.finance_claims c JOIN private.projects p ON p.id = c.project_id
    WHERE CASE p_view WHEN 'open' THEN c.status NOT IN ('paid','cancelled') WHEN 'checking' THEN c.status IN ('received','checking')
        WHEN 'processing' THEN c.status IN ('complete','submitted') WHEN 'all' THEN true ELSE c.status = p_view END
      AND (private.finance_project_match(p, v_search) OR strpos(lower(c.claim_no), v_search) > 0)
    ORDER BY c.received_date DESC, c.id DESC LIMIT p_limit + 1 OFFSET p_offset
  ), shown AS (SELECT * FROM page ORDER BY received_date DESC, id DESC LIMIT p_limit)
  SELECT jsonb_build_object('has_more', (SELECT count(*) > p_limit FROM page),
    'items', COALESCE(jsonb_agg(private.finance_claim_json(s.c, s.p) ORDER BY s.received_date DESC, s.id DESC), '[]'::jsonb)) INTO v FROM shown s;
  RETURN v;
END;
$fn$;

CREATE FUNCTION public.get_project_finance(p_id uuid) RETURNS jsonb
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

-- 4. PERUNTUKAN ---------------------------------------------------------------------------
CREATE FUNCTION private.finance_allocation_id(p_year integer, p_source text, p_vote text) RETURNS uuid
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE v uuid;
BEGIN
  PERFORM private.finance_bucket(p_source, p_vote);
  SELECT a.id INTO v FROM private.finance_allocations a WHERE a.year = p_year AND a.source = p_source AND a.vote_code IS NOT DISTINCT FROM p_vote;
  IF v IS NULL THEN
    INSERT INTO private.finance_allocations(year, source, vote_code) VALUES (p_year, p_source, p_vote) RETURNING id INTO v;
  END IF;
  RETURN v;
END;
$fn$;

CREATE FUNCTION public.record_finance_allocation(p_request_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid; v_kind text; v_year integer; v_amount numeric; v_date date; v_ref text; v_note text; a uuid; b uuid; e private.finance_entries;
BEGIN
  v_actor := private.finance_lock_clerk();
  PERFORM private.project_check_keys(p_data, ARRAY['year','source','vote_code','kind','amount','entry_date','reference','note','to_source','to_vote_code']);
  IF p_request_id IS NULL OR jsonb_typeof(p_data->'year') <> 'number' OR (p_data->>'year') !~ '^20[0-9]{2}$' THEN
    RAISE EXCEPTION 'Invalid allocation request' USING ERRCODE = '22023';
  END IF;
  SELECT x.* INTO e FROM private.finance_entries x WHERE x.created_by = v_actor AND x.request_id = p_request_id ORDER BY x.kind DESC LIMIT 1;
  IF FOUND THEN
    IF e.request_payload IS DISTINCT FROM p_data THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN private.project_result('unchanged', e.allocation_id, 1);
  END IF;
  v_year := (p_data->>'year')::integer;
  v_kind := private.project_text(p_data, 'kind', 20, true);
  v_amount := private.project_money(p_data->'amount', true);
  v_date := private.finance_day(p_data, 'entry_date');
  v_ref := private.project_text(p_data, 'reference', 100, v_kind <> 'original');
  v_note := private.task_note(p_data->>'note', false);
  IF v_kind NOT IN ('original','addition','reduction','transfer') OR v_amount <= 0 THEN
    RAISE EXCEPTION 'Invalid allocation entry' USING ERRCODE = '22023';
  END IF;
  a := private.finance_allocation_id(v_year, private.project_text(p_data, 'source', 10, true), private.project_text(p_data, 'vote_code', 5));
  IF v_kind IN ('reduction','transfer') AND private.finance_allocation_total(a) < v_amount THEN
    RAISE EXCEPTION 'Allocation would become negative' USING ERRCODE = '22023';
  END IF;
  IF v_kind = 'transfer' THEN
    b := private.finance_allocation_id(v_year, private.project_text(p_data, 'to_source', 10, true), private.project_text(p_data, 'to_vote_code', 5));
    IF a = b THEN RAISE EXCEPTION 'Transfer needs two votes' USING ERRCODE = '22023'; END IF;
    INSERT INTO private.finance_entries(allocation_id, kind, amount, entry_date, reference, note, created_by, request_id, request_payload)
    VALUES (a, 'transfer_out', v_amount, v_date, v_ref, v_note, v_actor, p_request_id, p_data),
           (b, 'transfer_in', v_amount, v_date, v_ref, v_note, v_actor, p_request_id, p_data);
  ELSE
    IF private.project_text(p_data, 'to_source', 10) IS NOT NULL OR private.project_text(p_data, 'to_vote_code', 5) IS NOT NULL THEN
      RAISE EXCEPTION 'Unexpected transfer target' USING ERRCODE = '22023';
    END IF;
    INSERT INTO private.finance_entries(allocation_id, kind, amount, entry_date, reference, note, created_by, request_id, request_payload)
    VALUES (a, v_kind, v_amount, v_date, v_ref, v_note, v_actor, p_request_id, p_data);
  END IF;
  PERFORM private.finance_record_event(NULL, NULL, 'allocation', 'Peruntukan ' || v_year || ': ' || v_kind || ' ' || private.finance_money_label(v_amount), v_note, p_data);
  RETURN private.project_result('created', a, 1);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Original allocation already recorded' USING ERRCODE = '23505';
END;
$fn$;

-- 5. RANCANGAN PROJEK ------------------------------------------------------------------------
CREATE FUNCTION private.finance_plan_version(p_project uuid, p_expected bigint) RETURNS boolean
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE v bigint;
BEGIN
  SELECT COALESCE((SELECT n.version FROM private.finance_plans n WHERE n.project_id = p_project), 0) INTO v;
  IF p_expected IS NULL THEN RAISE EXCEPTION 'Invalid plan version' USING ERRCODE = '22023'; END IF;
  IF v <> p_expected THEN RETURN false; END IF;
  INSERT INTO private.finance_plans(project_id) VALUES (p_project)
    ON CONFLICT (project_id) DO UPDATE SET version = private.finance_plans.version + 1;
  RETURN true;
END;
$fn$;

CREATE FUNCTION public.set_project_projection(p_id uuid, p_expected_version bigint, p_items jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; i jsonb; v_old jsonb;
BEGIN
  p := private.finance_lock_project(p_id);
  IF p.phase IN ('closed','cancelled') OR NOT private.finance_is_pic(p) THEN RAISE EXCEPTION 'Projection denied' USING ERRCODE = '42501'; END IF;
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) > 20 THEN RAISE EXCEPTION 'Invalid projection' USING ERRCODE = '22023'; END IF;
  IF NOT private.finance_plan_version(p.id, p_expected_version) THEN RETURN private.project_result('conflict', p.id, p_expected_version + 1); END IF;
  SELECT COALESCE(jsonb_object_agg(j.year, j.amount::text), '{}'::jsonb) INTO v_old FROM private.finance_projections j WHERE j.project_id = p.id;
  DELETE FROM private.finance_projections WHERE project_id = p.id;
  FOR i IN SELECT value FROM jsonb_array_elements(p_items) LOOP
    PERFORM private.project_check_keys(i, ARRAY['year','amount']);
    IF jsonb_typeof(i->'year') <> 'number' OR (i->>'year') !~ '^20[0-9]{2}$' THEN RAISE EXCEPTION 'Invalid projection year' USING ERRCODE = '22023'; END IF;
    INSERT INTO private.finance_projections(project_id, year, amount) VALUES (p.id, (i->>'year')::integer, private.project_money(i->'amount', true));
  END LOOP;
  PERFORM private.finance_record_event(p.id, NULL, 'projection', 'Unjuran tahunan dikemas kini', NULL, jsonb_build_object('before', v_old, 'after', p_items));
  RETURN private.project_result('updated', p.id, p_expected_version + 1);
EXCEPTION WHEN unique_violation OR check_violation THEN
  RAISE EXCEPTION 'Invalid projection' USING ERRCODE = '22023';
END;
$fn$;

CREATE FUNCTION public.set_project_votes(p_id uuid, p_expected_version bigint, p_year integer, p_items jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; i jsonb; v_old jsonb; v_fund numeric;
BEGIN
  p := private.finance_lock_project(p_id);
  IF p.phase IN ('closed','cancelled') OR NOT (private.finance_is_clerk() OR private.finance_is_pic(p)) THEN RAISE EXCEPTION 'Vote split denied' USING ERRCODE = '42501'; END IF;
  SELECT f.amount INTO v_fund FROM private.project_fundings f WHERE f.project_id = p.id AND f.year = p_year AND f.source = 'P73';
  IF v_fund IS NULL OR p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) NOT BETWEEN 1 AND 10 THEN
    RAISE EXCEPTION 'Invalid vote split' USING ERRCODE = '22023';
  END IF;
  IF NOT private.finance_plan_version(p.id, p_expected_version) THEN RETURN private.project_result('conflict', p.id, p_expected_version + 1); END IF;
  SELECT COALESCE(jsonb_object_agg(v.vote_code, v.amount::text), '{}'::jsonb) INTO v_old FROM private.finance_project_votes v WHERE v.project_id = p.id AND v.year = p_year;
  DELETE FROM private.finance_project_votes WHERE project_id = p.id AND year = p_year;
  FOR i IN SELECT value FROM jsonb_array_elements(p_items) LOOP
    PERFORM private.project_check_keys(i, ARRAY['vote_code','amount']);
    INSERT INTO private.finance_project_votes(project_id, year, vote_code, amount)
    VALUES (p.id, p_year, private.project_text(i, 'vote_code', 5, true), private.project_money(i->'amount', true));
  END LOOP;
  IF (SELECT sum(v.amount) FROM private.finance_project_votes v WHERE v.project_id = p.id AND v.year = p_year) <> v_fund THEN
    RAISE EXCEPTION 'Vote split must equal P73 funding' USING ERRCODE = '22023';
  END IF;
  PERFORM private.finance_record_event(p.id, NULL, 'votes', 'Pecahan vot ' || p_year || ' dikemas kini', NULL, jsonb_build_object('before', v_old, 'after', p_items));
  RETURN private.project_result('updated', p.id, p_expected_version + 1);
EXCEPTION WHEN unique_violation OR check_violation OR foreign_key_violation THEN
  RAISE EXCEPTION 'Invalid vote split' USING ERRCODE = '22023';
END;
$fn$;

CREATE FUNCTION public.add_contract_variation(p_request_id uuid, p_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; v private.finance_variations; v_payload jsonb; v_amount numeric; v_direction text; v_event uuid;
BEGIN
  p := private.finance_lock_project(p_id);
  IF p.phase IN ('closed','cancelled') OR p.contract_price IS NULL OR NOT private.finance_is_pic(p) THEN RAISE EXCEPTION 'Variation denied' USING ERRCODE = '42501'; END IF;
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Invalid request' USING ERRCODE = '22023'; END IF;
  v_payload := jsonb_build_object('project_id', p.id, 'data', p_data);
  SELECT x.* INTO v FROM private.finance_variations x WHERE x.created_by = auth.uid() AND x.request_id = p_request_id;
  IF FOUND THEN
    IF v.request_payload IS DISTINCT FROM v_payload THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN private.project_result('unchanged', v.id, 1);
  END IF;
  PERFORM private.project_check_keys(p_data, ARRAY['reference','direction','amount','approved_date','note']);
  v_direction := private.project_text(p_data, 'direction', 10, true);
  v_amount := private.project_money(p_data->'amount', true);
  IF v_direction NOT IN ('add','reduce') OR v_amount <= 0 THEN RAISE EXCEPTION 'Invalid variation' USING ERRCODE = '22023'; END IF;
  IF v_direction = 'reduce' THEN v_amount := -v_amount; END IF;
  INSERT INTO private.finance_variations(project_id, reference, amount, approved_date, note, created_by, request_id, request_payload)
  VALUES (p.id, private.project_text(p_data, 'reference', 100, true), v_amount, private.finance_day(p_data, 'approved_date'),
    private.task_note(p_data->>'note', false), auth.uid(), p_request_id, v_payload) RETURNING * INTO v;
  IF private.finance_contract_value(p) < greatest(private.finance_settled(p.id), private.finance_certified(p.id), 0) THEN
    RAISE EXCEPTION 'Contract is below recorded claims' USING ERRCODE = '22023';
  END IF;
  v_event := private.finance_record_event(p.id, NULL, 'variation', 'APK ' || v.reference || ': ' || private.finance_money_label(v.amount), v.note, p_data);
  PERFORM private.project_notify_permission('finance.create', p.id, v_event, 'finance_variation', 'Nilai kontrak satu projek telah berubah melalui APK.');
  RETURN private.project_result('created', v.id, 1);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Variation number already used' USING ERRCODE = '23505';
END;
$fn$;

CREATE FUNCTION public.void_contract_variation(p_variation_id uuid, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; v private.finance_variations; v_note text;
BEGIN
  p := private.finance_lock_project((SELECT x.project_id FROM private.finance_variations x WHERE x.id = p_variation_id));
  IF p.phase IN ('closed','cancelled') OR NOT private.finance_is_pic(p) THEN RAISE EXCEPTION 'Variation denied' USING ERRCODE = '42501'; END IF;
  v_note := private.task_note(p_note, true);
  UPDATE private.finance_variations SET is_void = true WHERE id = p_variation_id AND NOT is_void RETURNING * INTO v;
  IF NOT FOUND THEN RETURN private.project_result('unchanged', p_variation_id, 1); END IF;
  IF private.finance_contract_value(p) < greatest(private.finance_settled(p.id), private.finance_certified(p.id), 0) THEN
    RAISE EXCEPTION 'Contract is below recorded claims' USING ERRCODE = '22023';
  END IF;
  PERFORM private.finance_record_event(p.id, NULL, 'variation', 'APK ' || v.reference || ' dibatalkan', v_note);
  RETURN private.project_result('updated', v.id, 1);
END;
$fn$;

-- 6. TUNTUTAN DAN BAYARAN ------------------------------------------------------------------------
CREATE FUNCTION private.finance_claim_input(p_row private.finance_claims, p_data jsonb) RETURNS private.finance_claims
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE r private.finance_claims := p_row;
BEGIN
  PERFORM private.project_check_keys(p_data, ARRAY['claim_no','kind','received_date','amount']);
  r.claim_no := private.project_text(p_data, 'claim_no', 100, true);
  r.kind := private.project_text(p_data, 'kind', 20, true);
  r.received_date := private.finance_day(p_data, 'received_date');
  r.amount_claimed := private.project_money(p_data->'amount', true);
  IF r.kind NOT IN ('interim','completion','final') OR r.amount_claimed <= 0 THEN RAISE EXCEPTION 'Invalid claim' USING ERRCODE = '22023'; END IF;
  RETURN r;
END;
$fn$;

CREATE FUNCTION public.add_finance_claim(p_request_id uuid, p_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; c private.finance_claims; v_payload jsonb; v_event uuid;
BEGIN
  PERFORM private.finance_lock_clerk();
  p := private.finance_lock_project(p_id);
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Invalid request' USING ERRCODE = '22023'; END IF;
  v_payload := jsonb_build_object('project_id', p.id, 'data', p_data);
  SELECT x.* INTO c FROM private.finance_claims x WHERE x.created_by = auth.uid() AND x.request_id = p_request_id;
  IF FOUND THEN
    IF c.request_payload IS DISTINCT FROM v_payload THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN private.project_result('unchanged', c.id, c.version);
  END IF;
  IF p.phase IN ('closed','cancelled') OR p.award_date IS NULL OR p.contract_price IS NULL THEN
    RAISE EXCEPTION 'Project has no active contract' USING ERRCODE = '22023';
  END IF;
  c := private.finance_claim_input(c, p_data);
  INSERT INTO private.finance_claims(project_id, claim_no, kind, received_date, amount_claimed, created_by, request_id, request_payload)
  VALUES (p.id, c.claim_no, c.kind, c.received_date, c.amount_claimed, auth.uid(), p_request_id, v_payload) RETURNING * INTO c;
  v_event := private.finance_record_event(p.id, c.id, 'claim', 'Tuntutan ' || c.claim_no || ' diterima: ' || private.finance_money_label(c.amount_claimed), NULL, p_data);
  PERFORM private.project_notify(p.pic_user_id, p.id, v_event, 'finance_claim_received', 'Satu tuntutan kontraktor telah diterima bagi projek anda.');
  RETURN private.project_result('created', c.id, c.version);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Claim number already used' USING ERRCODE = '23505';
END;
$fn$;

CREATE FUNCTION private.finance_lock_claim(p_id uuid) RETURNS private.finance_claims
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE c private.finance_claims;
BEGIN
  PERFORM private.finance_lock_project((SELECT x.project_id FROM private.finance_claims x WHERE x.id = p_id));
  SELECT x.* INTO c FROM private.finance_claims x WHERE x.id = p_id FOR UPDATE;
  RETURN c;
END;
$fn$;

CREATE FUNCTION private.finance_require_claim_action(p_claim private.finance_claims, p_action text) RETURNS private.projects
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_claim.project_id;
  IF p_action IS NULL OR NOT (p_action = ANY (private.finance_claim_actions(p_claim, p))) THEN
    RAISE EXCEPTION 'Claim action not allowed' USING ERRCODE = '42501';
  END IF;
  RETURN p;
END;
$fn$;

CREATE FUNCTION public.update_finance_claim(p_claim_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.finance_claims; n private.finance_claims;
BEGIN
  o := private.finance_lock_claim(p_claim_id);
  IF p_expected_version IS NULL OR o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.finance_require_claim_action(o, 'edit');
  n := private.finance_claim_input(o, p_data);
  UPDATE private.finance_claims SET claim_no = n.claim_no, kind = n.kind, received_date = n.received_date, amount_claimed = n.amount_claimed,
    version = version + 1 WHERE id = o.id RETURNING * INTO n;
  PERFORM private.finance_record_event(n.project_id, n.id, 'claim', 'Tuntutan ' || n.claim_no || ' dipinda', NULL,
    jsonb_build_object('before', jsonb_build_object('claim_no', o.claim_no, 'kind', o.kind, 'received_date', o.received_date, 'amount', o.amount_claimed::text), 'after', p_data));
  RETURN private.project_result('updated', n.id, n.version);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Claim number already used' USING ERRCODE = '23505';
END;
$fn$;

CREATE FUNCTION public.set_finance_claim_document(p_claim_id uuid, p_expected_version bigint, p_code text, p_complete boolean) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE c private.finance_claims;
BEGIN
  c := private.finance_lock_claim(p_claim_id);
  IF p_expected_version IS NULL OR c.version <> p_expected_version THEN RETURN private.project_result('conflict', c.id, c.version); END IF;
  PERFORM private.finance_require_claim_action(c, 'documents');
  IF p_complete IS NULL OR p_code IS NULL OR p_code NOT IN ('award','invoice','certificate','completion','variation','extension','progress','other')
     OR (NOT p_complete AND c.status IN ('complete','submitted') AND p_code IN ('award','invoice','certificate','progress')) THEN
    RAISE EXCEPTION 'Invalid claim document' USING ERRCODE = '22023';
  END IF;
  IF (p_code = ANY (c.documents)) = p_complete THEN RETURN private.project_result('unchanged', c.id, c.version); END IF;
  UPDATE private.finance_claims SET documents = CASE WHEN p_complete THEN array_append(c.documents, p_code) ELSE array_remove(c.documents, p_code) END,
    version = version + 1 WHERE id = c.id RETURNING * INTO c;
  PERFORM private.finance_record_event(c.project_id, c.id, 'document', 'Semakan dokumen tuntutan ' || c.claim_no, NULL, jsonb_build_object('code', p_code, 'complete', p_complete));
  RETURN private.project_result('updated', c.id, c.version);
END;
$fn$;

CREATE FUNCTION public.advance_finance_claim(p_claim_id uuid, p_expected_version bigint, p_action text, p_amount text DEFAULT NULL, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE c private.finance_claims; p private.projects; v_note text; v_amount numeric; v_event uuid; v_label text;
BEGIN
  c := private.finance_lock_claim(p_claim_id);
  IF p_expected_version IS NULL OR c.version <> p_expected_version THEN RETURN private.project_result('conflict', c.id, c.version); END IF;
  IF p_action IS NULL OR p_action NOT IN ('certify','check','request','complete','submit','query','resume','cancel') THEN
    RAISE EXCEPTION 'Invalid claim action' USING ERRCODE = '22023';
  END IF;
  p := private.finance_require_claim_action(c, p_action);
  v_note := private.task_note(p_note, p_action IN ('query','cancel'));
  IF (p_action = 'certify') <> (p_amount IS NOT NULL) THEN RAISE EXCEPTION 'Invalid certified amount' USING ERRCODE = '22023'; END IF;
  IF p_action = 'certify' THEN
    v_amount := private.project_money(to_jsonb(p_amount), true);
    IF v_amount <= 0 OR v_amount > c.amount_claimed
       OR private.finance_certified(p.id, c.id) + v_amount > private.finance_contract_value(p) THEN
      RAISE EXCEPTION 'Certified amount exceeds claim or contract' USING ERRCODE = '22023';
    END IF;
    UPDATE private.finance_claims SET amount_certified = v_amount, certified_by = auth.uid(), certified_at = pg_catalog.clock_timestamp(),
      version = version + 1 WHERE id = c.id RETURNING * INTO c;
  ELSE
    UPDATE private.finance_claims SET status = CASE p_action WHEN 'check' THEN 'checking' WHEN 'request' THEN 'certifying' WHEN 'complete' THEN 'complete'
        WHEN 'submit' THEN 'submitted' WHEN 'query' THEN 'queried' WHEN 'resume' THEN 'checking' ELSE 'cancelled' END,
      query_reason = CASE WHEN p_action = 'query' THEN v_note WHEN p_action = 'resume' THEN NULL ELSE query_reason END,
      -- Tuntutan yang dikuiri perlu diperakukan semula selepas dibetulkan.
      amount_certified = CASE WHEN p_action = 'query' THEN NULL ELSE amount_certified END,
      certified_by = CASE WHEN p_action = 'query' THEN NULL ELSE certified_by END,
      certified_at = CASE WHEN p_action = 'query' THEN NULL ELSE certified_at END,
      version = version + 1 WHERE id = c.id RETURNING * INTO c;
  END IF;
  v_label := CASE p_action WHEN 'certify' THEN 'diperakukan: ' || private.finance_money_label(v_amount) WHEN 'check' THEN 'dalam semakan dokumen'
    WHEN 'request' THEN 'menunggu perakuan PIC' WHEN 'complete' THEN 'dokumen lengkap' WHEN 'submit' THEN 'dikemukakan untuk bayaran'
    WHEN 'query' THEN 'dikuiri' WHEN 'resume' THEN 'diterima semula' ELSE 'dibatalkan' END;
  v_event := private.finance_record_event(p.id, c.id, p_action, 'Tuntutan ' || c.claim_no || ' ' || v_label, v_note);
  IF p_action IN ('request','query') THEN
    PERFORM private.project_notify(p.pic_user_id, p.id, v_event, 'finance_claim_' || p_action,
      CASE p_action WHEN 'request' THEN 'Satu tuntutan kontraktor menunggu perakuan anda.' ELSE 'Satu tuntutan projek anda telah dikuiri.' END);
  ELSIF p_action = 'certify' THEN
    PERFORM private.project_notify_permission('finance.create', p.id, v_event, 'finance_claim_certified', 'Satu tuntutan kontraktor telah diperakukan oleh PIC.');
  END IF;
  RETURN private.project_result('updated', c.id, c.version);
END;
$fn$;

CREATE FUNCTION public.record_finance_payment(p_request_id uuid, p_claim_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE c private.finance_claims; p private.projects; y private.finance_payments; v_payload jsonb; v_event uuid; v_paid numeric;
BEGIN
  PERFORM private.finance_lock_clerk();
  c := private.finance_lock_claim(p_claim_id);
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Invalid request' USING ERRCODE = '22023'; END IF;
  v_payload := jsonb_build_object('claim_id', c.id, 'data', p_data);
  SELECT x.* INTO y FROM private.finance_payments x WHERE x.created_by = auth.uid() AND x.request_id = p_request_id;
  IF FOUND THEN
    IF y.request_payload IS DISTINCT FROM v_payload THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN private.project_result('unchanged', y.id, 1);
  END IF;
  p := private.finance_require_claim_action(c, 'pay');
  PERFORM private.project_check_keys(p_data, ARRAY['voucher_no','payment_date','source','vote_code','gross','retention','lad','deduction','note']);
  PERFORM private.finance_bucket(private.project_text(p_data, 'source', 10, true), private.project_text(p_data, 'vote_code', 5));
  -- Satu baucar boleh dibahagi kepada beberapa vot, tetapi bukan dua tuntutan.
  IF EXISTS (SELECT 1 FROM private.finance_payments x WHERE NOT x.is_void AND x.claim_id <> c.id
      AND lower(x.voucher_no) = lower(private.project_text(p_data, 'voucher_no', 100, true))) THEN
    RAISE EXCEPTION 'Voucher already used' USING ERRCODE = '23505';
  END IF;
  INSERT INTO private.finance_payments(claim_id, project_id, voucher_no, payment_date, source, vote_code, gross, retention, lad, deduction, note, created_by, request_id, request_payload)
  VALUES (c.id, p.id, private.project_text(p_data, 'voucher_no', 100, true), private.finance_day(p_data, 'payment_date'),
    private.project_text(p_data, 'source', 10, true), private.project_text(p_data, 'vote_code', 5), private.project_money(p_data->'gross', true),
    COALESCE(private.project_money(p_data->'retention', false), 0), COALESCE(private.project_money(p_data->'lad', false), 0),
    COALESCE(private.project_money(p_data->'deduction', false), 0), private.task_note(p_data->>'note', false), auth.uid(), p_request_id, v_payload)
  RETURNING * INTO y;
  SELECT sum(x.gross) INTO v_paid FROM private.finance_payments x WHERE x.claim_id = c.id AND NOT x.is_void;
  IF y.payment_date < c.received_date OR v_paid > c.amount_certified
     OR private.finance_settled(p.id) > private.finance_contract_value(p) THEN
    RAISE EXCEPTION 'Payment exceeds certified amount or contract' USING ERRCODE = '22023';
  END IF;
  UPDATE private.finance_claims SET status = CASE WHEN v_paid = amount_certified THEN 'paid' ELSE status END, version = version + 1 WHERE id = c.id;
  v_event := private.finance_record_event(p.id, c.id, 'payment', 'Bayaran baucar ' || y.voucher_no || ': ' || private.finance_money_label(y.gross), y.note, p_data);
  PERFORM private.project_notify(p.pic_user_id, p.id, v_event, 'finance_payment', 'Satu bayaran telah direkodkan bagi projek anda.');
  RETURN private.project_result('created', y.id, 1);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Voucher already used' USING ERRCODE = '23505';
WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid payment' USING ERRCODE = '22023';
END;
$fn$;

CREATE FUNCTION public.void_finance_payment(p_payment_id uuid, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE y private.finance_payments; c private.finance_claims; p private.projects; v_note text;
BEGIN
  PERFORM private.finance_lock_clerk();
  c := private.finance_lock_claim((SELECT x.claim_id FROM private.finance_payments x WHERE x.id = p_payment_id));
  v_note := private.task_note(p_note, true);
  UPDATE private.finance_payments SET is_void = true WHERE id = p_payment_id AND NOT is_void RETURNING * INTO y;
  IF NOT FOUND THEN RETURN private.project_result('unchanged', p_payment_id, 1); END IF;
  SELECT x.* INTO p FROM private.projects x WHERE x.id = c.project_id;
  -- Membatalkan bayaran yang menahan wang boleh menjadikan perakuan berlebihan.
  IF private.finance_certified(p.id) > private.finance_contract_value(p) THEN
    RAISE EXCEPTION 'Later claims rely on this payment' USING ERRCODE = '22023';
  END IF;
  UPDATE private.finance_claims SET status = 'submitted', version = version + 1 WHERE id = c.id;
  PERFORM private.finance_record_event(p.id, c.id, 'payment', 'Bayaran baucar ' || y.voucher_no || ' dibatalkan', v_note);
  RETURN private.project_result('updated', y.id, 1);
END;
$fn$;

-- 7. GRANTS DAN PENGESAHAN -------------------------------------------------------------------
DO $harden$
DECLARE t text; f record; r text; p text; np integer := 0;
BEGIN
  FOREACH t IN ARRAY ARRAY['finance_votes','finance_allocations','finance_entries','finance_plans','finance_projections','finance_project_votes',
      'finance_variations','finance_claims','finance_payments','finance_events'] LOOP
    EXECUTE format('ALTER TABLE private.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON TABLE private.%I FROM PUBLIC,anon,authenticated,service_role', t);
    EXECUTE format('CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.%I FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation()', t);
    IF t IN ('finance_entries','finance_events') THEN
      EXECUTE format('CREATE TRIGGER deny_change BEFORE UPDATE OR DELETE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation()', t);
    ELSIF t NOT IN ('finance_projections','finance_project_votes') THEN
      EXECUTE format('CREATE TRIGGER deny_delete BEFORE DELETE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation()', t);
    END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
        IF has_table_privilege(r, format('private.%I', t), p) THEN RAISE EXCEPTION 'Unexpected table grant: % % %', r, t, p; END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  FOR f IN SELECT p1.oid, p1.oid::regprocedure AS sig, p1.prosecdef, p1.proconfig, p1.proowner, n.nspname
    FROM pg_catalog.pg_proc p1 JOIN pg_catalog.pg_namespace n ON n.oid = p1.pronamespace
    WHERE (n.nspname = 'private' AND p1.proname LIKE 'finance\_%') OR (n.nspname = 'public' AND p1.proname IN ('get_finance_overview','get_finance_allocation',
      'list_finance_commitments','list_finance_claims','get_project_finance','record_finance_allocation','set_project_projection','set_project_votes',
      'add_contract_variation','void_contract_variation','add_finance_claim','update_finance_claim','set_finance_claim_document','advance_finance_claim',
      'record_finance_payment','void_finance_payment')) LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role', f.sig);
    IF f.nspname = 'public' THEN np := np + 1; EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig); END IF;
    IF f.prosecdef IS DISTINCT FROM (f.nspname = 'public') OR NOT COALESCE('search_path=""' = ANY (f.proconfig), false)
       OR pg_get_userbyid(f.proowner) <> 'postgres' THEN RAISE EXCEPTION 'Unsafe function configuration: %', f.sig; END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      IF has_function_privilege(r, f.oid, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND f.nspname = 'public') THEN
        RAISE EXCEPTION 'Unexpected RPC privilege: % %', r, f.sig; END IF;
    END LOOP;
  END LOOP;
  IF np <> 16 THEN RAISE EXCEPTION 'Unexpected RPC count: %', np; END IF;
  IF (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;
$harden$;
COMMIT;
SELECT 'MODUL KEWANGAN DIPASANG' AS result;
