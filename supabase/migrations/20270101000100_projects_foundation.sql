-- UPP ONE | Fasa 5 | Modul Projek & Kontrak V1.
-- Daftar projek, sumber peruntukan tahunan, kelulusan, PIC, kontrak, kemajuan.
-- Migration tambahan sahaja. Jadual peranan dan 154 kebenaran TIDAK diubah:
-- aplikasi membandingkannya dengan pelayan semasa log masuk. Hak Pentadbiran
-- untuk mendaftar dan mengemas kini projek diberi dalam private.project_can_create
-- dan private.project_is_editor sahaja.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN RAISE EXCEPTION 'Run as postgres'; END IF;
  IF to_regclass('private.projects') IS NOT NULL THEN
    RAISE EXCEPTION 'Projects module already exists; inspect before proceeding';
  END IF;
  IF to_regclass('private.tasks') IS NULL
     OR to_regprocedure('private.task_user_has_permission(uuid,text)') IS NULL
     OR to_regprocedure('private.task_prevent_mutation()') IS NULL
     OR to_regprocedure('private.task_note(text,boolean)') IS NULL
     OR to_regprocedure('private.task_person(uuid)') IS NULL
     OR to_regprocedure('private.task_today()') IS NULL THEN
    RAISE EXCEPTION 'Tasks module (20261231000100) must be installed first';
  END IF;
  IF (SELECT count(*) FROM public.access_roles) <> 8
     OR (SELECT count(*) FROM public.access_permissions) <> 56
     OR (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN
    RAISE EXCEPTION 'Foundation baseline mismatch';
  END IF;
END;
$preflight$;

-- 1. STORAGE -----------------------------------------------------------------
CREATE TABLE private.project_counters (
  year integer PRIMARY KEY CHECK (year BETWEEN 2000 AND 2100),
  last_number integer NOT NULL CHECK (last_number > 0)
);

CREATE TABLE private.projects (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  reference_no text NOT NULL UNIQUE,
  year integer NOT NULL CHECK (year BETWEEN 2000 AND 2100),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 500 AND title ~ '[^[:space:]]' AND title !~ '[[:cntrl:]]'),
  budget_code text CHECK (char_length(budget_code) <= 50),
  kind text NOT NULL CHECK (kind IN ('new','continuing')),
  category text NOT NULL CHECK (category IN ('project','supply','various')),
  owner_agency text NOT NULL CHECK (char_length(owner_agency) BETWEEN 1 AND 100),
  implementer text NOT NULL CHECK (char_length(implementer) BETWEEN 1 AND 100),
  district text NOT NULL CHECK (district IN ('Batu Pahat','Johor Bahru','Kluang','Kota Tinggi','Kulai','Mersing','Muar','Pontian','Segamat','Tangkak','Pelbagai','Luar Johor')),
  parliament text CHECK (char_length(parliament) <= 100),
  location text CHECK (char_length(location) <= 300),
  scope text CHECK (char_length(scope) <= 4000),
  ceiling_cost numeric(14,2) NOT NULL CHECK (ceiling_cost >= 0),
  approval text NOT NULL DEFAULT 'pending' CHECK (approval IN ('pending','returned','approved')),
  approved_at timestamptz,
  approved_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  phase text NOT NULL DEFAULT 'planning' CHECK (phase IN ('planning','procurement','in_progress','completed','defects','on_hold','closed','cancelled')),
  progress smallint NOT NULL DEFAULT 0 CHECK (progress BETWEEN 0 AND 100),
  pic_user_id uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  procurement_method text CHECK (procurement_method IN ('direct','ballot','quotation','tender','other')),
  contractor_name text CHECK (char_length(contractor_name) <= 300),
  contract_price numeric(14,2) CHECK (contract_price >= 0),
  award_date date,
  start_date date,
  end_date date,
  extended_end_date date,
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  details_edited_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL CHECK (jsonb_typeof(request_payload) = 'object'),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  CONSTRAINT projects_request_unique UNIQUE (created_by, request_id),
  CONSTRAINT projects_dates CHECK (end_date >= start_date AND (extended_end_date IS NULL OR (end_date IS NOT NULL AND extended_end_date >= end_date))),
  CONSTRAINT projects_approved CHECK (approval <> 'approved' OR approved_at IS NOT NULL),
  CONSTRAINT projects_approver CHECK ((approved_at IS NULL) = (approved_by IS NULL)),
  CONSTRAINT projects_completed CHECK (phase NOT IN ('completed','defects','closed') OR progress = 100)
);
CREATE INDEX projects_page_idx ON private.projects (created_at DESC, id DESC);
CREATE INDEX projects_pic_idx ON private.projects (pic_user_id) WHERE pic_user_id IS NOT NULL;

-- Satu projek boleh menerima beberapa sumber dan beberapa tahun peruntukan.
CREATE TABLE private.project_fundings (
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  year integer NOT NULL CHECK (year BETWEEN 2000 AND 2100),
  source text NOT NULL CHECK (source IN ('P73','MAINJ','PMB','L171','L172','LKWA')),
  amount numeric(14,2) NOT NULL CHECK (amount >= 0),
  PRIMARY KEY (project_id, year, source)
);
CREATE INDEX project_fundings_year_idx ON private.project_fundings (year, source);

CREATE TABLE private.project_events (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  event text NOT NULL CHECK (event IN ('created','updated','contract','approved','returned','pic','progress','phase','note')),
  actor_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  phase text NOT NULL,
  progress smallint NOT NULL,
  note text CHECK (char_length(note) <= 4000),
  changes jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(changes) = 'object'),
  record_version bigint NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX project_events_project_idx ON private.project_events (project_id, created_at DESC, id DESC);

CREATE FUNCTION private.project_before_update() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF (NEW.id, NEW.reference_no, NEW.year, NEW.created_by, NEW.created_at, NEW.request_id, NEW.request_payload)
     IS DISTINCT FROM (OLD.id, OLD.reference_no, OLD.year, OLD.created_by, OLD.created_at, OLD.request_id, OLD.request_payload) THEN
    RAISE EXCEPTION 'Immutable project identity' USING ERRCODE = '22023';
  END IF;
  IF OLD.phase IN ('closed','cancelled') THEN
    RAISE EXCEPTION 'Project is closed' USING ERRCODE = '22023';
  END IF;
  NEW.version := OLD.version + 1;
  NEW.updated_at := greatest(pg_catalog.clock_timestamp(), OLD.updated_at + interval '1 microsecond');
  RETURN NEW;
END;
$fn$;
CREATE TRIGGER before_update BEFORE UPDATE ON private.projects FOR EACH ROW EXECUTE FUNCTION private.project_before_update();
CREATE TRIGGER deny_delete BEFORE DELETE ON private.projects FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.projects FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_change BEFORE UPDATE OR DELETE ON private.project_events FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.project_events FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.project_fundings FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();

-- 2. RULES ---------------------------------------------------------------------
CREATE FUNCTION private.project_require_access() RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
BEGIN
  IF auth.uid() IS NULL OR private.is_authorized_session() IS NOT TRUE
     OR private.is_access_eligible() IS NOT TRUE
     OR private.has_permission('projects.view') IS NOT TRUE THEN
    RAISE EXCEPTION 'Project access denied' USING ERRCODE = '42501';
  END IF;
  RETURN auth.uid();
END;
$fn$;

CREATE FUNCTION private.project_can_create() RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(private.has_permission('projects.view') IS TRUE
    AND (private.has_permission('projects.create') IS TRUE OR private.has_role('administration') IS TRUE), false);
$fn$;

-- Pentadbiran: semua projek. Pegawai Teknikal: projek yang didaftar atau diselia.
CREATE FUNCTION private.project_is_editor(p_row private.projects) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(private.has_permission('projects.view') IS TRUE AND (
    private.has_role('administration') IS TRUE
    OR (private.has_permission('projects.update') IS TRUE
        AND (p_row.pic_user_id = auth.uid() OR p_row.created_by = auth.uid()))), false);
$fn$;

CREATE FUNCTION private.project_pic_eligible(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(EXISTS (
      SELECT 1 FROM public.staff_profiles s JOIN public.user_access_profiles u ON u.user_id = s.user_id
      WHERE s.user_id = p_user AND u.status = 'active')
    AND private.task_user_has_permission(p_user, 'projects.view')
    AND private.task_user_has_permission(p_user, 'projects.update'), false);
$fn$;

CREATE FUNCTION private.project_is_late(p_row private.projects) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(p_row.phase = 'in_progress'
    AND COALESCE(p_row.extended_end_date, p_row.end_date) < private.task_today(), false);
$fn$;

-- Pilihan status mengikut peranan. Tutup dan batal hanya oleh pelulus.
CREATE FUNCTION private.project_phase_options(p_row private.projects) RETURNS text[]
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  WITH ctx AS (SELECT p_row.phase NOT IN ('closed','cancelled') AND p_row.approved_at IS NOT NULL AS usable,
    private.project_is_editor(p_row) AS editor, private.has_permission('projects.approve') IS TRUE AS approver)
  SELECT COALESCE(array_agg(o.code ORDER BY o.ord) FILTER (WHERE o.allowed AND o.code <> p_row.phase), '{}'::text[])
  FROM ctx CROSS JOIN LATERAL (VALUES
    (1,'planning', usable AND editor), (2,'procurement', usable AND editor),
    (3,'in_progress', usable AND editor),
    (4,'completed', usable AND editor AND p_row.progress = 100),
    (5,'defects', usable AND editor AND p_row.progress = 100),
    (6,'on_hold', usable AND (editor OR approver)),
    (7,'closed', usable AND approver AND p_row.phase IN ('completed','defects')),
    (8,'cancelled', usable AND approver)) AS o(ord, code, allowed);
$fn$;

CREATE FUNCTION private.project_allowed_actions(p_row private.projects) RETURNS text[]
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  WITH ctx AS (SELECT p_row.phase NOT IN ('closed','cancelled') AS is_open, p_row.approved_at IS NOT NULL AS usable,
    private.project_is_editor(p_row) AS editor,
    private.has_permission('projects.assign') IS TRUE AS assigner,
    private.has_permission('projects.review') IS TRUE AS reviewer,
    private.has_permission('projects.approve') IS TRUE AS approver,
    p_row.details_edited_by = auth.uid() AS own_edit)
  SELECT COALESCE(array_agg(a.code ORDER BY a.ord) FILTER (WHERE a.allowed), '{}'::text[])
  FROM ctx CROSS JOIN LATERAL (VALUES
    (1,'approve', is_open AND reviewer AND approver AND NOT own_edit AND p_row.approval = 'pending'),
    (2,'return',  is_open AND reviewer AND NOT own_edit AND p_row.approval = 'pending'),
    (3,'progress', is_open AND editor AND usable AND p_row.phase = 'in_progress'),
    (4,'phase',   cardinality(private.project_phase_options(p_row)) > 0),
    (5,'pic',     is_open AND assigner),
    (6,'edit',    is_open AND editor),
    (7,'contract', is_open AND editor AND usable),
    (8,'note',    is_open AND (editor OR assigner OR reviewer))) AS a(ord, code, allowed);
$fn$;

-- 3. INPUT ------------------------------------------------------------------------
CREATE FUNCTION private.project_text(p_data jsonb, p_key text, p_max integer, p_required boolean DEFAULT false) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
DECLARE v text;
BEGIN
  IF jsonb_typeof(p_data->p_key) NOT IN ('string','null') THEN
    RAISE EXCEPTION 'Invalid field: %', p_key USING ERRCODE = '22023';
  END IF;
  v := NULLIF(btrim(p_data->>p_key, E' \t\r\n'), '');
  IF (p_required AND v IS NULL) OR char_length(v) > p_max OR (v IS NOT NULL AND v !~ '[^[:space:]]')
     OR (p_key <> 'scope' AND v ~ '[[:cntrl:]]') THEN
    RAISE EXCEPTION 'Invalid field: %', p_key USING ERRCODE = '22023';
  END IF;
  RETURN v;
END;
$fn$;

-- Amaun dihantar sebagai teks supaya sen tidak berubah dalam pelayar.
CREATE FUNCTION private.project_money(p_value jsonb, p_required boolean) RETURNS numeric
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
DECLARE v text := p_value#>>'{}';
BEGIN
  IF v IS NULL AND NOT p_required THEN RETURN NULL; END IF;
  IF v IS NULL OR jsonb_typeof(p_value) <> 'string' OR v !~ '^[0-9]{1,12}(\.[0-9]{1,2})?$' THEN
    RAISE EXCEPTION 'Invalid amount' USING ERRCODE = '22023';
  END IF;
  RETURN v::numeric;
END;
$fn$;

CREATE FUNCTION private.project_date(p_data jsonb, p_key text) RETURNS date
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE v text := private.project_text(p_data, p_key, 10); d date;
BEGIN
  IF v IS NULL THEN RETURN NULL; END IF;
  IF v !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RAISE EXCEPTION 'Invalid date' USING ERRCODE = '22023'; END IF;
  BEGIN d := v::date; EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN
    RAISE EXCEPTION 'Invalid date' USING ERRCODE = '22023'; END;
  RETURN d;
END;
$fn$;

CREATE FUNCTION private.project_check_keys(p_data jsonb, p_allowed text[]) RETURNS void
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
BEGIN
  IF p_data IS NULL OR jsonb_typeof(p_data) <> 'object' OR octet_length(p_data::text) > 32768 THEN
    RAISE EXCEPTION 'Invalid project payload' USING ERRCODE = '22023';
  END IF;
  -- Set lengkap diwajibkan: medan yang tertinggal tidak boleh memadam data.
  IF (SELECT array_agg(k ORDER BY k) FROM jsonb_object_keys(p_data) k)
     IS DISTINCT FROM (SELECT array_agg(k ORDER BY k) FROM unnest(p_allowed) k) THEN
    RAISE EXCEPTION 'Project fields do not match' USING ERRCODE = '22023';
  END IF;
END;
$fn$;

CREATE FUNCTION private.project_apply_details(p_row private.projects, p_data jsonb) RETURNS private.projects
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE r private.projects := p_row;
BEGIN
  PERFORM private.project_check_keys(p_data, ARRAY['title','budget_code','kind','category','owner_agency','implementer','district','parliament','location','scope','ceiling_cost','fundings']);
  r.title := private.project_text(p_data,'title',500,true);
  r.budget_code := private.project_text(p_data,'budget_code',50);
  r.kind := private.project_text(p_data,'kind',20,true);
  r.category := private.project_text(p_data,'category',20,true);
  r.owner_agency := private.project_text(p_data,'owner_agency',100,true);
  r.implementer := private.project_text(p_data,'implementer',100,true);
  r.district := private.project_text(p_data,'district',50,true);
  r.parliament := private.project_text(p_data,'parliament',100);
  r.location := private.project_text(p_data,'location',300);
  r.scope := private.project_text(p_data,'scope',4000);
  r.ceiling_cost := private.project_money(p_data->'ceiling_cost', true);
  RETURN r;
END;
$fn$;

CREATE FUNCTION private.project_fundings_json(p_id uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(jsonb_agg(jsonb_build_object('year', f.year, 'source', f.source, 'amount', f.amount::text)
    ORDER BY f.year DESC, f.source), '[]'::jsonb) FROM private.project_fundings f WHERE f.project_id = p_id;
$fn$;

CREATE FUNCTION private.project_replace_fundings(p_id uuid, p_items jsonb) RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE i jsonb;
BEGIN
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) NOT BETWEEN 1 AND 60 THEN
    RAISE EXCEPTION 'Invalid project funding' USING ERRCODE = '22023';
  END IF;
  DELETE FROM private.project_fundings WHERE project_id = p_id;
  FOR i IN SELECT value FROM jsonb_array_elements(p_items) LOOP
    PERFORM private.project_check_keys(i, ARRAY['year','source','amount']);
    IF jsonb_typeof(i->'year') <> 'number' OR (i->>'year') !~ '^20[0-9]{2}$' THEN
      RAISE EXCEPTION 'Invalid funding year' USING ERRCODE = '22023';
    END IF;
    INSERT INTO private.project_fundings(project_id,year,source,amount)
    VALUES (p_id, (i->>'year')::integer, private.project_text(i,'source',10,true), private.project_money(i->'amount', true));
  END LOOP;
EXCEPTION WHEN unique_violation OR check_violation THEN
  RAISE EXCEPTION 'Invalid or duplicate project funding' USING ERRCODE = '22023';
END;
$fn$;

-- 4. OUTPUT, AUDIT, NOTIFIKASI --------------------------------------------------------
CREATE FUNCTION private.project_metadata(p_row private.projects) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object('id', p_row.id, 'reference_no', p_row.reference_no, 'title', p_row.title,
    'budget_code', p_row.budget_code, 'implementer', p_row.implementer, 'district', p_row.district,
    'approval', p_row.approval, 'phase', p_row.phase, 'progress', p_row.progress,
    'pic_user_id', p_row.pic_user_id,
    'pic_name', CASE WHEN p_row.pic_user_id IS NOT NULL THEN private.task_person(p_row.pic_user_id) END,
    'is_mine', COALESCE(p_row.pic_user_id = auth.uid(), false),
    'is_late', private.project_is_late(p_row), 'ceiling_cost', p_row.ceiling_cost::text,
    'end_date', COALESCE(p_row.extended_end_date, p_row.end_date),
    'created_at', p_row.created_at, 'version', p_row.version);
$fn$;

CREATE FUNCTION private.project_record_event(p_row private.projects, p_event text, p_note text DEFAULT NULL, p_changes jsonb DEFAULT '{}'::jsonb) RETURNS uuid
LANGUAGE sql VOLATILE SET search_path = '' AS $fn$
  INSERT INTO private.project_events(project_id,event,actor_user_id,phase,progress,note,changes,record_version)
  VALUES (p_row.id, p_event, auth.uid(), p_row.phase, p_row.progress, p_note, p_changes, p_row.version) RETURNING id;
$fn$;

-- Pasangan [lama, baharu] bagi medan yang benar-benar berubah.
CREATE FUNCTION private.project_diff(p_old jsonb, p_new jsonb) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT COALESCE(jsonb_object_agg(n.key, jsonb_build_array(p_old->n.key, n.value)), '{}'::jsonb)
  FROM jsonb_each(p_new) n WHERE p_old->n.key IS DISTINCT FROM n.value
    AND n.key NOT IN ('version','updated_at','request_payload','details_edited_by','approval','approved_at','approved_by');
$fn$;

CREATE FUNCTION private.project_notify(p_recipient uuid, p_project uuid, p_event uuid, p_code text, p_message text) RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
BEGIN
  IF p_recipient IS NOT NULL AND p_recipient IS DISTINCT FROM auth.uid()
     AND EXISTS (SELECT 1 FROM public.user_access_profiles u WHERE u.user_id = p_recipient AND u.status = 'active')
     AND private.task_user_has_permission(p_recipient, 'dashboard.view') THEN
    INSERT INTO private.notifications(recipient_user_id,actor_user_id,category,event_code,title,message,priority,source_module,source_record_id,deduplication_key)
    VALUES (p_recipient, auth.uid(), 'project', p_code, 'Makluman projek', p_message, 'normal', 'projects', p_project, 'project:' || p_event::text)
    ON CONFLICT (recipient_user_id, deduplication_key) DO NOTHING;
  END IF;
END;
$fn$;

CREATE FUNCTION private.project_notify_permission(p_permission text, p_project uuid, p_event uuid, p_code text, p_message text) RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE u uuid;
BEGIN
  FOR u IN SELECT DISTINCT a.user_id FROM public.user_role_assignments a
    JOIN public.role_permission_assignments r ON r.role_code = a.role_code WHERE r.permission_code = p_permission LOOP
    PERFORM private.project_notify(u, p_project, p_event, p_code, p_message);
  END LOOP;
END;
$fn$;

CREATE FUNCTION private.project_result(p_status text, p_id uuid, p_version bigint) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object('status', p_status, 'id', p_id, 'version', p_version);
$fn$;

CREATE FUNCTION private.project_lock(p_id uuid, p_expected_version bigint) RETURNS private.projects
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  PERFORM private.project_require_access();
  IF p_expected_version IS NULL OR p_expected_version < 1 THEN
    RAISE EXCEPTION 'Invalid project version' USING ERRCODE = '22023';
  END IF;
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  RETURN p;
END;
$fn$;

CREATE FUNCTION private.project_require_action(p_row private.projects, p_action text) RETURNS void
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
BEGIN
  IF NOT (p_action = ANY (private.project_allowed_actions(p_row))) THEN
    RAISE EXCEPTION 'Project action not allowed' USING ERRCODE = '42501';
  END IF;
END;
$fn$;

-- 5. READ RPC -----------------------------------------------------------------------------
CREATE FUNCTION public.list_projects(p_search text DEFAULT NULL, p_year integer DEFAULT NULL, p_source text DEFAULT NULL,
  p_phase text DEFAULT NULL, p_implementer text DEFAULT NULL, p_district text DEFAULT NULL, p_view text DEFAULT 'all',
  p_limit integer DEFAULT 20, p_before_created_at timestamptz DEFAULT NULL, p_before_id uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid; v_search text; v_result jsonb;
BEGIN
  v_actor := private.project_require_access();
  v_search := lower(NULLIF(btrim(p_search), ''));
  IF char_length(v_search) > 200 OR v_search ~ '[[:cntrl:]]'
     OR p_year NOT BETWEEN 2000 AND 2100
     OR p_source NOT IN ('P73','MAINJ','PMB','L171','L172','LKWA')
     OR p_phase NOT IN ('planning','procurement','in_progress','completed','defects','on_hold','closed','cancelled')
     OR p_implementer NOT IN ('JAINJ','JKR','other') OR char_length(p_district) > 50
     OR p_view IS NULL OR p_view NOT IN ('all','active','mine','pending','late')
     OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
     OR ((p_before_created_at IS NULL) <> (p_before_id IS NULL))
     OR NOT pg_catalog.isfinite(p_before_created_at) THEN
    RAISE EXCEPTION 'Invalid project filter' USING ERRCODE = '22023';
  END IF;
  WITH page AS (
    SELECT p AS row_data, p.created_at, p.id FROM private.projects p
    WHERE (p_phase IS NULL OR p.phase = p_phase) AND (p_district IS NULL OR p.district = p_district)
      AND (p_implementer IS NULL OR p.implementer = p_implementer OR (p_implementer = 'other' AND p.implementer NOT IN ('JAINJ','JKR')))
      -- Tahun: didaftarkan pada tahun itu ATAU menerima peruntukan pada tahun itu.
      AND ((p_year IS NULL AND p_source IS NULL)
        OR (p_source IS NULL AND p.year = p_year)
        OR EXISTS (SELECT 1 FROM private.project_fundings f WHERE f.project_id = p.id
             AND (p_year IS NULL OR f.year = p_year) AND (p_source IS NULL OR f.source = p_source)))
      AND CASE p_view WHEN 'active' THEN p.phase NOT IN ('closed','cancelled')
        WHEN 'mine' THEN p.pic_user_id = v_actor
        WHEN 'pending' THEN p.approval = 'pending' AND p.phase NOT IN ('closed','cancelled')
        WHEN 'late' THEN private.project_is_late(p) ELSE true END
      AND (v_search IS NULL OR strpos(lower(p.title), v_search) > 0 OR strpos(lower(p.reference_no), v_search) > 0
        OR strpos(lower(p.budget_code), v_search) > 0 OR strpos(lower(p.location), v_search) > 0
        OR strpos(lower(p.contractor_name), v_search) > 0)
      AND (p_before_created_at IS NULL OR (p.created_at, p.id) < (p_before_created_at, p_before_id))
    ORDER BY p.created_at DESC, p.id DESC LIMIT p_limit + 1
  ), shown AS (SELECT * FROM page ORDER BY created_at DESC, id DESC LIMIT p_limit)
  SELECT jsonb_build_object(
    'items', COALESCE((SELECT jsonb_agg(private.project_metadata(s.row_data) ORDER BY s.created_at DESC, s.id DESC) FROM shown s), '[]'::jsonb),
    'has_more', (SELECT count(*) > p_limit FROM page),
    'next_cursor', CASE WHEN (SELECT count(*) > p_limit FROM page) THEN
      (SELECT jsonb_build_object('created_at', created_at, 'id', id) FROM shown ORDER BY created_at, id LIMIT 1) END) INTO v_result;
  RETURN v_result;
END;
$fn$;

CREATE FUNCTION public.get_project_summary() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid;
BEGIN
  v_actor := private.project_require_access();
  RETURN (SELECT jsonb_build_object('can_create', private.project_can_create(),
    'active', count(*) FILTER (WHERE p.phase NOT IN ('closed','cancelled')),
    'mine', count(*) FILTER (WHERE p.pic_user_id = v_actor AND p.phase NOT IN ('closed','cancelled')),
    'pending', count(*) FILTER (WHERE p.approval = 'pending' AND p.phase NOT IN ('closed','cancelled')),
    'in_progress', count(*) FILTER (WHERE p.phase = 'in_progress'),
    'late', count(*) FILTER (WHERE private.project_is_late(p))) FROM private.projects p);
END;
$fn$;

CREATE FUNCTION public.get_project(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  PERFORM private.project_require_access();
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  RETURN private.project_metadata(p) || jsonb_build_object(
    'kind', p.kind, 'category', p.category, 'owner_agency', p.owner_agency, 'parliament', p.parliament,
    'location', p.location, 'scope', p.scope, 'procurement_method', p.procurement_method,
    'contractor_name', p.contractor_name, 'contract_price', p.contract_price::text,
    'award_date', p.award_date, 'start_date', p.start_date, 'planned_end_date', p.end_date,
    'extended_end_date', p.extended_end_date, 'created_by_name', private.task_person(p.created_by),
    'fundings', private.project_fundings_json(p.id),
    'actions', to_jsonb(private.project_allowed_actions(p)),
    'phase_options', to_jsonb(private.project_phase_options(p)),
    'events_total', (SELECT count(*) FROM private.project_events e WHERE e.project_id = p.id),
    'events', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', e.id, 'event', e.event,
        'actor_name', private.task_person(e.actor_user_id), 'phase', e.phase, 'progress', e.progress,
        'note', e.note, 'created_at', e.created_at) ORDER BY e.created_at DESC, e.id DESC)
      FROM (SELECT * FROM private.project_events x WHERE x.project_id = p.id ORDER BY x.created_at DESC, x.id DESC LIMIT 100) e), '[]'::jsonb));
END;
$fn$;

CREATE FUNCTION public.list_project_pics() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
  PERFORM private.project_require_access();
  IF private.has_permission('projects.assign') IS NOT TRUE THEN
    RAISE EXCEPTION 'Project access denied' USING ERRCODE = '42501';
  END IF;
  RETURN COALESCE((SELECT jsonb_agg(jsonb_build_object('user_id', s.user_id, 'full_name', s.full_name, 'position_label', o.label) ORDER BY s.full_name, s.user_id)
    FROM public.staff_profiles s JOIN public.organization_positions o ON o.code = s.position_code
    WHERE private.project_pic_eligible(s.user_id)), '[]'::jsonb);
END;
$fn$;

-- 6. WRITE RPC ------------------------------------------------------------------------------
CREATE FUNCTION public.create_project(p_request_id uuid, p_year integer, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid; p private.projects; v_payload jsonb; v_number integer; v_event uuid;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  v_actor := private.project_require_access();
  IF NOT private.project_can_create() THEN RAISE EXCEPTION 'Project registration denied' USING ERRCODE = '42501'; END IF;
  IF p_request_id IS NULL OR p_year IS NULL OR p_year NOT BETWEEN 2000 AND 2100 THEN
    RAISE EXCEPTION 'Invalid project request' USING ERRCODE = '22023';
  END IF;
  v_payload := jsonb_build_object('year', p_year, 'data', p_data);
  SELECT x.* INTO p FROM private.projects x WHERE x.created_by = v_actor AND x.request_id = p_request_id;
  IF FOUND THEN
    IF p.request_payload IS DISTINCT FROM v_payload THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN private.project_result('unchanged', p.id, p.version);
  END IF;
  p := private.project_apply_details(p, p_data);
  INSERT INTO private.project_counters(year,last_number) VALUES (p_year,1)
    ON CONFLICT (year) DO UPDATE SET last_number = private.project_counters.last_number + 1 RETURNING last_number INTO v_number;
  INSERT INTO private.projects(reference_no,year,title,budget_code,kind,category,owner_agency,implementer,district,parliament,location,scope,ceiling_cost,created_by,details_edited_by,request_id,request_payload)
  VALUES ('UPP/' || p_year || '/' || CASE WHEN v_number < 1000 THEN lpad(v_number::text,3,'0') ELSE v_number::text END,
    p_year,p.title,p.budget_code,p.kind,p.category,p.owner_agency,p.implementer,p.district,p.parliament,p.location,p.scope,p.ceiling_cost,v_actor,v_actor,p_request_id,v_payload)
  RETURNING * INTO p;
  PERFORM private.project_replace_fundings(p.id, p_data->'fundings');
  v_event := private.project_record_event(p, 'created', NULL, p_data);
  PERFORM private.project_notify_permission('projects.approve', p.id, v_event, 'project_pending', 'Satu pendaftaran projek menunggu semakan anda.');
  RETURN private.project_result('created', p.id, p.version);
EXCEPTION WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid project details' USING ERRCODE = '22023';
END;
$fn$;

CREATE FUNCTION public.update_project(p_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_old jsonb; v_changes jsonb; v_event uuid;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.project_require_action(o, 'edit');
  n := private.project_apply_details(o, p_data);
  v_old := private.project_fundings_json(o.id);
  PERFORM private.project_replace_fundings(o.id, p_data->'fundings');
  v_changes := private.project_diff(to_jsonb(o) || jsonb_build_object('fundings', v_old),
    to_jsonb(n) || jsonb_build_object('fundings', private.project_fundings_json(o.id)));
  IF v_changes = '{}'::jsonb AND o.approval <> 'returned' THEN RETURN private.project_result('unchanged', o.id, o.version); END IF;
  -- Sebarang perubahan butiran atau peruntukan perlu disemak semula.
  UPDATE private.projects SET title=n.title,budget_code=n.budget_code,kind=n.kind,category=n.category,owner_agency=n.owner_agency,
    implementer=n.implementer,district=n.district,parliament=n.parliament,location=n.location,scope=n.scope,ceiling_cost=n.ceiling_cost,
    approval='pending',details_edited_by=auth.uid() WHERE id=o.id RETURNING * INTO n;
  v_event := private.project_record_event(n, 'updated', NULL, v_changes);
  PERFORM private.project_notify_permission('projects.approve', n.id, v_event, 'project_pending', 'Kemas kini satu projek menunggu semakan anda.');
  RETURN private.project_result('updated', n.id, n.version);
EXCEPTION WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid project details' USING ERRCODE = '22023';
END;
$fn$;

CREATE FUNCTION public.review_project(p_id uuid, p_expected_version bigint, p_decision text, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_note text; v_event uuid; v_message text;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('approve','return') THEN RAISE EXCEPTION 'Invalid decision' USING ERRCODE = '22023'; END IF;
  PERFORM private.project_require_action(o, p_decision);
  v_note := private.task_note(p_note, p_decision = 'return');
  IF p_decision = 'approve' THEN
    UPDATE private.projects SET approval='approved',approved_at=pg_catalog.clock_timestamp(),approved_by=auth.uid() WHERE id=o.id RETURNING * INTO n;
    v_event := private.project_record_event(n, 'approved', v_note); v_message := 'Maklumat satu projek telah diluluskan.';
    IF n.pic_user_id IS NULL THEN
      PERFORM private.project_notify_permission('projects.assign', n.id, v_event, 'project_needs_pic', 'Satu projek yang diluluskan belum mempunyai PIC.');
    END IF;
  ELSE
    UPDATE private.projects SET approval='returned' WHERE id=o.id RETURNING * INTO n;
    v_event := private.project_record_event(n, 'returned', v_note); v_message := 'Maklumat satu projek dikembalikan untuk pembetulan.';
  END IF;
  PERFORM private.project_notify(n.details_edited_by, n.id, v_event, 'project_' || n.approval, v_message);
  RETURN private.project_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.assign_project_pic(p_id uuid, p_expected_version bigint, p_user_id uuid, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_note text; v_event uuid;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.project_require_action(o, 'pic');
  v_note := private.task_note(p_note, false);
  IF p_user_id IS NULL OR p_user_id IS NOT DISTINCT FROM o.pic_user_id OR private.project_pic_eligible(p_user_id) IS NOT TRUE THEN
    RAISE EXCEPTION 'Project PIC unavailable' USING ERRCODE = '22023';
  END IF;
  UPDATE private.projects SET pic_user_id=p_user_id WHERE id=o.id RETURNING * INTO n;
  v_event := private.project_record_event(n, 'pic', v_note, jsonb_build_object('pic_user_id', jsonb_build_array(o.pic_user_id, n.pic_user_id)));
  PERFORM private.project_notify(n.pic_user_id, n.id, v_event, 'project_pic_assigned', 'Anda telah ditetapkan sebagai PIC satu projek.');
  PERFORM private.project_notify(o.pic_user_id, n.id, v_event, 'project_pic_changed', 'PIC satu projek anda telah ditukar.');
  RETURN private.project_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.update_project_contract(p_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_changes jsonb;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.project_require_action(o, 'contract');
  PERFORM private.project_check_keys(p_data, ARRAY['procurement_method','contractor_name','contract_price','award_date','start_date','end_date','extended_end_date']);
  n := o;
  n.procurement_method := private.project_text(p_data,'procurement_method',20);
  n.contractor_name := private.project_text(p_data,'contractor_name',300);
  n.contract_price := private.project_money(p_data->'contract_price', false);
  n.award_date := private.project_date(p_data,'award_date');
  n.start_date := private.project_date(p_data,'start_date');
  n.end_date := private.project_date(p_data,'end_date');
  n.extended_end_date := private.project_date(p_data,'extended_end_date');
  v_changes := private.project_diff(to_jsonb(o), to_jsonb(n));
  IF v_changes = '{}'::jsonb THEN RETURN private.project_result('unchanged', o.id, o.version); END IF;
  UPDATE private.projects SET procurement_method=n.procurement_method,contractor_name=n.contractor_name,contract_price=n.contract_price,
    award_date=n.award_date,start_date=n.start_date,end_date=n.end_date,extended_end_date=n.extended_end_date WHERE id=o.id RETURNING * INTO n;
  PERFORM private.project_record_event(n, 'contract', NULL, v_changes);
  RETURN private.project_result('updated', n.id, n.version);
EXCEPTION WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid contract details' USING ERRCODE = '22023';
END;
$fn$;

CREATE FUNCTION public.update_project_progress(p_id uuid, p_expected_version bigint, p_progress integer, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_note text;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.project_require_action(o, 'progress');
  v_note := private.task_note(p_note, false);
  IF p_progress IS NULL OR p_progress NOT BETWEEN 0 AND 100 THEN RAISE EXCEPTION 'Invalid progress' USING ERRCODE = '22023'; END IF;
  IF p_progress = o.progress AND v_note IS NULL THEN RETURN private.project_result('unchanged', o.id, o.version); END IF;
  UPDATE private.projects SET progress=p_progress WHERE id=o.id RETURNING * INTO n;
  PERFORM private.project_record_event(n, 'progress', v_note, jsonb_build_object('progress', jsonb_build_array(o.progress, n.progress)));
  RETURN private.project_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.change_project_phase(p_id uuid, p_expected_version bigint, p_phase text, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_note text; v_event uuid;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  IF p_phase IS NULL OR NOT (p_phase = ANY (private.project_phase_options(o))) THEN
    RAISE EXCEPTION 'Project phase not allowed' USING ERRCODE = '42501';
  END IF;
  v_note := private.task_note(p_note, p_phase IN ('on_hold','cancelled'));
  UPDATE private.projects SET phase=p_phase WHERE id=o.id RETURNING * INTO n;
  v_event := private.project_record_event(n, 'phase', v_note, jsonb_build_object('phase', jsonb_build_array(o.phase, n.phase)));
  PERFORM private.project_notify(n.pic_user_id, n.id, v_event, 'project_phase', 'Status satu projek anda telah berubah.');
  RETURN private.project_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.add_project_note(p_id uuid, p_expected_version bigint, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_note text; v_event uuid;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.project_require_action(o, 'note');
  v_note := private.task_note(p_note, true);
  UPDATE private.projects SET updated_at=updated_at WHERE id=o.id RETURNING * INTO n;
  v_event := private.project_record_event(n, 'note', v_note);
  PERFORM private.project_notify(n.pic_user_id, n.id, v_event, 'project_note', 'Terdapat catatan baharu pada satu projek anda.');
  RETURN private.project_result('updated', n.id, n.version);
END;
$fn$;

-- 7. GRANTS DAN PENGESAHAN -------------------------------------------------------------------
DO $harden$
DECLARE t text; f record; r text; p text; np integer := 0;
BEGIN
  FOREACH t IN ARRAY ARRAY['projects','project_fundings','project_events','project_counters'] LOOP
    EXECUTE format('ALTER TABLE private.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON TABLE private.%I FROM PUBLIC,anon,authenticated,service_role', t);
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
        IF has_table_privilege(r, format('private.%I', t), p) THEN RAISE EXCEPTION 'Unexpected table grant: % % %', r, t, p; END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  FOR f IN SELECT p1.oid, p1.oid::regprocedure AS sig, p1.prosecdef, p1.proconfig, p1.proowner, n.nspname
    FROM pg_catalog.pg_proc p1 JOIN pg_catalog.pg_namespace n ON n.oid = p1.pronamespace
    WHERE (n.nspname='private' AND p1.proname LIKE 'project\_%') OR (n.nspname='public' AND p1.proname IN ('list_projects','get_project_summary','get_project','list_project_pics',
      'create_project','update_project','review_project','assign_project_pic','update_project_contract','update_project_progress','change_project_phase','add_project_note')) LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role', f.sig);
    IF f.nspname='public' THEN np := np + 1; EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig); END IF;
    IF f.prosecdef IS DISTINCT FROM (f.nspname='public') OR NOT COALESCE('search_path=""' = ANY (f.proconfig), false)
       OR pg_get_userbyid(f.proowner) <> 'postgres' THEN RAISE EXCEPTION 'Unsafe function configuration: %', f.sig; END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      IF has_function_privilege(r, f.oid, 'EXECUTE') IS DISTINCT FROM (r='authenticated' AND f.nspname='public') THEN
        RAISE EXCEPTION 'Unexpected RPC privilege: % %', r, f.sig; END IF;
    END LOOP;
  END LOOP;
  IF np <> 12 THEN RAISE EXCEPTION 'Unexpected RPC count: %', np; END IF;
  IF (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;
$harden$;
COMMIT;
SELECT 'MODUL PROJEK DIPASANG' AS result;
