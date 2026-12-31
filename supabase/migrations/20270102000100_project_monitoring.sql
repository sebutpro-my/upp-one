-- UPP ONE | Fasa 5 | Projek V1.1: nombor sebut harga, senarai semak, lawatan, gambar.
-- Serasi ke belakang: aplikasi lama terus berfungsi selepas migration ini.
-- Gambar disimpan dalam bucket persendirian dan disemak semula oleh RLS pada
-- setiap muat naik, paparan dan padam. Bucket dokumen surat tidak disentuh.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN RAISE EXCEPTION 'Run as postgres'; END IF;
  IF to_regclass('private.projects') IS NULL THEN
    RAISE EXCEPTION 'Projects module (20270101000100) must be installed first';
  END IF;
  IF to_regclass('private.project_visits') IS NOT NULL
     OR EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'upp-project-photos') THEN
    RAISE EXCEPTION 'Project monitoring already exists; inspect before proceeding';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE oid = 'storage.objects'::regclass AND relrowsecurity) THEN
    RAISE EXCEPTION 'Storage RLS is not enabled';
  END IF;
END;
$preflight$;

-- 1. NOMBOR SEBUT HARGA ----------------------------------------------------------
ALTER TABLE private.projects ADD COLUMN quotation_no text
  CONSTRAINT projects_quotation_check CHECK (char_length(quotation_no) BETWEEN 1 AND 100);
-- Projek yang dibatalkan tidak menghalang nombor itu digunakan semula.
CREATE UNIQUE INDEX projects_quotation_unique ON private.projects (lower(quotation_no))
  WHERE quotation_no IS NOT NULL AND phase <> 'cancelled';

CREATE FUNCTION private.project_quotation(p_data jsonb) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT regexp_replace(private.project_text(p_data, 'quotation_no', 100), '[[:space:]]+', ' ', 'g');
$fn$;

CREATE OR REPLACE FUNCTION private.project_apply_details(p_row private.projects, p_data jsonb) RETURNS private.projects
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE r private.projects := p_row;
BEGIN
  PERFORM private.project_check_keys(p_data - 'quotation_no', ARRAY['title','budget_code','kind','category','owner_agency','implementer','district','parliament','location','scope','ceiling_cost','fundings']);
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
  IF p_data ? 'quotation_no' THEN r.quotation_no := private.project_quotation(p_data); END IF;
  RETURN r;
END;
$fn$;

CREATE OR REPLACE FUNCTION private.project_metadata(p_row private.projects) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object('id', p_row.id, 'reference_no', p_row.reference_no, 'quotation_no', p_row.quotation_no, 'title', p_row.title,
    'budget_code', p_row.budget_code, 'implementer', p_row.implementer, 'district', p_row.district,
    'approval', p_row.approval, 'phase', p_row.phase, 'progress', p_row.progress,
    'pic_user_id', p_row.pic_user_id,
    'pic_name', CASE WHEN p_row.pic_user_id IS NOT NULL THEN private.task_person(p_row.pic_user_id) END,
    'is_mine', COALESCE(p_row.pic_user_id = auth.uid(), false),
    'is_late', private.project_is_late(p_row), 'ceiling_cost', p_row.ceiling_cost::text,
    'end_date', COALESCE(p_row.extended_end_date, p_row.end_date),
    'created_at', p_row.created_at, 'version', p_row.version);
$fn$;

CREATE OR REPLACE FUNCTION public.list_projects(p_search text DEFAULT NULL, p_year integer DEFAULT NULL, p_source text DEFAULT NULL,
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
        OR strpos(lower(p.quotation_no), v_search) > 0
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

CREATE OR REPLACE FUNCTION public.create_project(p_request_id uuid, p_year integer, p_data jsonb) RETURNS jsonb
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
  INSERT INTO private.projects(reference_no,year,title,budget_code,kind,category,owner_agency,implementer,district,parliament,location,scope,ceiling_cost,quotation_no,created_by,details_edited_by,request_id,request_payload)
  VALUES ('UPP/' || p_year || '/' || CASE WHEN v_number < 1000 THEN lpad(v_number::text,3,'0') ELSE v_number::text END,
    p_year,p.title,p.budget_code,p.kind,p.category,p.owner_agency,p.implementer,p.district,p.parliament,p.location,p.scope,p.ceiling_cost,p.quotation_no,v_actor,v_actor,p_request_id,v_payload)
  RETURNING * INTO p;
  PERFORM private.project_replace_fundings(p.id, p_data->'fundings');
  v_event := private.project_record_event(p, 'created', NULL, p_data);
  PERFORM private.project_notify_permission('projects.approve', p.id, v_event, 'project_pending', 'Satu pendaftaran projek menunggu semakan anda.');
  RETURN private.project_result('created', p.id, p.version);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Quotation number already used' USING ERRCODE = '23505';
WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid project details' USING ERRCODE = '22023';
END;
$fn$;

CREATE OR REPLACE FUNCTION public.update_project(p_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_old jsonb; v_changes jsonb; v_event uuid; v_review boolean;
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
  -- Butiran atau peruntukan perlu disemak semula; nombor sebut harga sahaja tidak.
  v_review := o.approval = 'returned' OR (v_changes - 'quotation_no') <> '{}'::jsonb;
  UPDATE private.projects SET title=n.title,budget_code=n.budget_code,kind=n.kind,category=n.category,owner_agency=n.owner_agency,
    implementer=n.implementer,district=n.district,parliament=n.parliament,location=n.location,scope=n.scope,ceiling_cost=n.ceiling_cost,quotation_no=n.quotation_no,
    approval=CASE WHEN v_review THEN 'pending' ELSE o.approval END,
    details_edited_by=CASE WHEN v_review THEN auth.uid() ELSE o.details_edited_by END WHERE id=o.id RETURNING * INTO n;
  v_event := private.project_record_event(n, 'updated', NULL, v_changes);
  IF v_review THEN
    PERFORM private.project_notify_permission('projects.approve', n.id, v_event, 'project_pending', 'Kemas kini satu projek menunggu semakan anda.');
  END IF;
  RETURN private.project_result('updated', n.id, n.version);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Quotation number already used' USING ERRCODE = '23505';
WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid project details' USING ERRCODE = '22023';
END;
$fn$;

CREATE OR REPLACE FUNCTION public.update_project_contract(p_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.projects; n private.projects; v_changes jsonb;
BEGIN
  o := private.project_lock(p_id, p_expected_version);
  IF o.version <> p_expected_version THEN RETURN private.project_result('conflict', o.id, o.version); END IF;
  PERFORM private.project_require_action(o, 'contract');
  PERFORM private.project_check_keys(p_data - 'quotation_no', ARRAY['procurement_method','contractor_name','contract_price','award_date','start_date','end_date','extended_end_date']);
  n := o;
  n.procurement_method := private.project_text(p_data,'procurement_method',20);
  n.contractor_name := private.project_text(p_data,'contractor_name',300);
  n.contract_price := private.project_money(p_data->'contract_price', false);
  n.award_date := private.project_date(p_data,'award_date');
  n.start_date := private.project_date(p_data,'start_date');
  n.end_date := private.project_date(p_data,'end_date');
  n.extended_end_date := private.project_date(p_data,'extended_end_date');
  IF p_data ? 'quotation_no' THEN n.quotation_no := private.project_quotation(p_data); END IF;
  v_changes := private.project_diff(to_jsonb(o), to_jsonb(n));
  IF v_changes = '{}'::jsonb THEN RETURN private.project_result('unchanged', o.id, o.version); END IF;
  UPDATE private.projects SET procurement_method=n.procurement_method,contractor_name=n.contractor_name,contract_price=n.contract_price,
    award_date=n.award_date,start_date=n.start_date,end_date=n.end_date,extended_end_date=n.extended_end_date,quotation_no=n.quotation_no WHERE id=o.id RETURNING * INTO n;
  PERFORM private.project_record_event(n, 'contract', NULL, v_changes);
  RETURN private.project_result('updated', n.id, n.version);
EXCEPTION WHEN unique_violation THEN
  RAISE EXCEPTION 'Quotation number already used' USING ERRCODE = '23505';
WHEN check_violation THEN
  RAISE EXCEPTION 'Invalid contract details' USING ERRCODE = '22023';
END;
$fn$;

-- 2. STORAGE ---------------------------------------------------------------------
ALTER TABLE private.project_events DROP CONSTRAINT project_events_event_check;
ALTER TABLE private.project_events ADD CONSTRAINT project_events_event_check CHECK (event IN
  ('created','updated','contract','approved','returned','pic','progress','phase','note','document','visit','photo'));

CREATE TABLE private.project_documents (
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  code text NOT NULL CHECK (code IN ('award','work_order','claim')),
  is_complete boolean NOT NULL,
  note text CHECK (char_length(note) <= 1000),
  completed_at timestamptz,
  updated_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  PRIMARY KEY (project_id, code),
  CONSTRAINT project_documents_completed CHECK (is_complete = (completed_at IS NOT NULL))
);

CREATE TABLE private.project_visits (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES private.projects(id) ON DELETE RESTRICT,
  kind text NOT NULL CHECK (kind IN ('site_visit','start_meeting','monitoring','completion','handover')),
  visit_date date NOT NULL CHECK (visit_date BETWEEN DATE '2000-01-01' AND DATE '2100-12-31'),
  attendees text CHECK (char_length(attendees) <= 1000),
  note text CHECK (char_length(note) <= 4000),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  CONSTRAINT project_visits_request_unique UNIQUE (created_by, request_id)
);
CREATE INDEX project_visits_project_idx ON private.project_visits (project_id, visit_date DESC, created_at DESC);

CREATE TABLE private.project_photos (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  visit_id uuid NOT NULL REFERENCES private.project_visits(id) ON DELETE RESTRICT,
  path text NOT NULL UNIQUE,
  caption text CHECK (char_length(caption) <= 300),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','ready','removed')),
  uploaded_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  removed_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CONSTRAINT project_photos_removed CHECK ((status = 'removed') = (removed_by IS NOT NULL))
);
CREATE INDEX project_photos_visit_idx ON private.project_photos (visit_id, created_at);

DO $tables$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['project_documents','project_visits','project_photos'] LOOP
    EXECUTE format('ALTER TABLE private.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON TABLE private.%I FROM PUBLIC,anon,authenticated,service_role', t);
    EXECUTE format('CREATE TRIGGER deny_delete BEFORE DELETE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation()', t);
    EXECUTE format('CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.%I FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation()', t);
  END LOOP;
END;
$tables$;

INSERT INTO storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
VALUES ('upp-project-photos', 'upp-project-photos', false, 3145728, ARRAY['image/jpeg']);

-- 3. PERATURAN --------------------------------------------------------------------
-- PIC projek, atau mana-mana kakitangan Pentadbiran: seorang kerani membantu
-- beberapa PIC. Setiap perubahan direkod atas nama pelakunya.
CREATE FUNCTION private.project_can_monitor(p_row private.projects) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(p_row.phase NOT IN ('closed','cancelled')
    AND private.has_permission('projects.view') IS TRUE AND (
      private.has_role('administration') IS TRUE
      OR (p_row.pic_user_id = auth.uid() AND private.has_permission('projects.update') IS TRUE)), false);
$fn$;

CREATE FUNCTION private.project_monitor_lock(p_id uuid) RETURNS private.projects
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  PERFORM private.project_require_access();
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  IF NOT private.project_can_monitor(p) THEN
    RAISE EXCEPTION 'Project monitoring denied' USING ERRCODE = '42501';
  END IF;
  RETURN p;
END;
$fn$;

CREATE FUNCTION private.project_visit_input(p_data jsonb) RETURNS private.project_visits
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE v private.project_visits;
BEGIN
  PERFORM private.project_check_keys(p_data, ARRAY['kind','visit_date','attendees','note']);
  v.kind := private.project_text(p_data, 'kind', 20, true);
  v.visit_date := private.project_date(p_data, 'visit_date');
  v.attendees := private.project_text(p_data, 'attendees', 1000);
  IF jsonb_typeof(p_data->'note') NOT IN ('string','null') THEN
    RAISE EXCEPTION 'Invalid visit note' USING ERRCODE = '22023';
  END IF;
  v.note := private.task_note(p_data->>'note', false);
  IF v.kind NOT IN ('site_visit','start_meeting','monitoring','completion','handover')
     OR v.visit_date IS NULL OR v.visit_date > private.task_today() OR v.visit_date < DATE '2000-01-01' THEN
    RAISE EXCEPTION 'Invalid visit' USING ERRCODE = '22023';
  END IF;
  RETURN v;
END;
$fn$;

-- Dipanggil oleh polisi storan sebagai pengguna; hanya memulangkan ya/tidak.
CREATE FUNCTION private.project_photo_allowed(p_path text, p_action text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
  SELECT COALESCE(auth.uid() IS NOT NULL AND private.is_authorized_session() IS TRUE
    AND private.is_access_eligible() IS TRUE AND private.has_permission('projects.view') IS TRUE
    AND EXISTS (
      SELECT 1 FROM private.project_photos f
      JOIN private.project_visits v ON v.id = f.visit_id
      JOIN private.projects p ON p.id = v.project_id
      WHERE f.path = p_path AND CASE p_action
        WHEN 'read' THEN f.status = 'ready' OR (f.status = 'pending' AND f.uploaded_by = auth.uid())
          OR (f.status = 'removed' AND f.removed_by = auth.uid())
        WHEN 'upload' THEN f.status = 'pending' AND f.uploaded_by = auth.uid() AND private.project_can_monitor(p)
        WHEN 'delete' THEN f.status = 'removed' AND f.removed_by = auth.uid()
        ELSE false END), false);
$fn$;

CREATE POLICY upp_project_photos_read ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'upp-project-photos' AND private.project_photo_allowed(name, 'read'));
CREATE POLICY upp_project_photos_upload ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'upp-project-photos' AND private.project_photo_allowed(name, 'upload'));
CREATE POLICY upp_project_photos_delete ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'upp-project-photos' AND private.project_photo_allowed(name, 'delete'));

-- 4. RPC ---------------------------------------------------------------------------
CREATE FUNCTION public.get_project_monitoring(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects;
BEGIN
  PERFORM private.project_require_access();
  SELECT x.* INTO p FROM private.projects x WHERE x.id = p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Project not found' USING ERRCODE = 'P0002'; END IF;
  RETURN jsonb_build_object('id', p.id, 'can_edit', private.project_can_monitor(p),
    'documents', (SELECT jsonb_agg(jsonb_build_object('code', c.code, 'is_complete', COALESCE(d.is_complete, false),
        'note', d.note, 'completed_at', d.completed_at, 'version', COALESCE(d.version, 0),
        'updated_by_name', CASE WHEN d.updated_by IS NOT NULL THEN private.task_person(d.updated_by) END) ORDER BY c.ord)
      FROM (VALUES (1,'award'),(2,'work_order'),(3,'claim')) AS c(ord, code)
      LEFT JOIN private.project_documents d ON d.project_id = p.id AND d.code = c.code),
    'visits', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', v.id, 'kind', v.kind, 'visit_date', v.visit_date,
        'attendees', v.attendees, 'note', v.note, 'created_by_name', private.task_person(v.created_by), 'version', v.version,
        'photos', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', f.id, 'path', f.path, 'caption', f.caption) ORDER BY f.created_at, f.id)
          FROM private.project_photos f WHERE f.visit_id = v.id AND f.status = 'ready'), '[]'::jsonb))
        ORDER BY v.visit_date DESC, v.created_at DESC, v.id)
      FROM private.project_visits v WHERE v.project_id = p.id), '[]'::jsonb));
END;
$fn$;

CREATE FUNCTION public.set_project_document(p_id uuid, p_code text, p_expected_version bigint, p_complete boolean, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; d private.project_documents; v_note text; v_label text;
BEGIN
  p := private.project_monitor_lock(p_id);
  v_note := private.task_note(p_note, false);
  v_label := CASE p_code WHEN 'award' THEN 'SST dan Surat Tawaran' WHEN 'work_order' THEN 'Inden Kerja' WHEN 'claim' THEN 'Dokumen Tuntutan Bayaran' END;
  IF v_label IS NULL OR p_complete IS NULL OR p_expected_version IS NULL OR p_expected_version < 0 OR char_length(v_note) > 1000 THEN
    RAISE EXCEPTION 'Invalid project document' USING ERRCODE = '22023';
  END IF;
  SELECT x.* INTO d FROM private.project_documents x WHERE x.project_id = p.id AND x.code = p_code;
  IF COALESCE(d.version, 0) <> p_expected_version THEN RETURN jsonb_build_object('status', 'conflict', 'id', p.id, 'version', GREATEST(COALESCE(d.version, 1), 1)); END IF;
  IF d.version IS NOT NULL AND d.is_complete = p_complete AND d.note IS NOT DISTINCT FROM v_note THEN
    RETURN jsonb_build_object('status', 'unchanged', 'id', p.id, 'version', d.version);
  END IF;
  INSERT INTO private.project_documents(project_id, code, is_complete, note, completed_at, updated_by)
  VALUES (p.id, p_code, p_complete, v_note, CASE WHEN p_complete THEN pg_catalog.clock_timestamp() END, auth.uid())
  ON CONFLICT (project_id, code) DO UPDATE SET is_complete = EXCLUDED.is_complete, note = EXCLUDED.note,
    completed_at = CASE WHEN NOT EXCLUDED.is_complete THEN NULL ELSE COALESCE(private.project_documents.completed_at, EXCLUDED.completed_at) END,
    updated_by = EXCLUDED.updated_by, updated_at = pg_catalog.clock_timestamp(), version = private.project_documents.version + 1
  RETURNING * INTO d;
  PERFORM private.project_record_event(p, 'document', v_label || CASE WHEN d.is_complete THEN ': lengkap' ELSE ': belum ada' END,
    jsonb_build_object('code', d.code, 'is_complete', d.is_complete, 'note', d.note));
  RETURN jsonb_build_object('status', 'updated', 'id', p.id, 'version', d.version);
END;
$fn$;

CREATE FUNCTION private.project_visit_label(p_kind text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT CASE p_kind WHEN 'site_visit' THEN 'Lawatan tapak' WHEN 'start_meeting' THEN 'Lawatan mula kerja bersama kontraktor'
    WHEN 'monitoring' THEN 'Pemantauan tapak' WHEN 'completion' THEN 'Pemantauan siap kerja' ELSE 'Penyerahan projek' END;
$fn$;

CREATE FUNCTION public.add_project_visit(p_request_id uuid, p_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; n private.project_visits; v private.project_visits; v_payload jsonb;
BEGIN
  p := private.project_monitor_lock(p_id);
  IF p_request_id IS NULL THEN RAISE EXCEPTION 'Invalid visit request' USING ERRCODE = '22023'; END IF;
  v_payload := jsonb_build_object('project_id', p_id, 'data', p_data);
  SELECT x.* INTO v FROM private.project_visits x WHERE x.created_by = auth.uid() AND x.request_id = p_request_id;
  IF FOUND THEN
    IF v.request_payload IS DISTINCT FROM v_payload THEN RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023'; END IF;
    RETURN jsonb_build_object('status', 'unchanged', 'id', v.id, 'version', v.version);
  END IF;
  n := private.project_visit_input(p_data);
  INSERT INTO private.project_visits(project_id, kind, visit_date, attendees, note, created_by, request_id, request_payload)
  VALUES (p.id, n.kind, n.visit_date, n.attendees, n.note, auth.uid(), p_request_id, v_payload) RETURNING * INTO v;
  PERFORM private.project_record_event(p, 'visit', private.project_visit_label(v.kind) || ' direkodkan', p_data);
  RETURN jsonb_build_object('status', 'created', 'id', v.id, 'version', v.version);
END;
$fn$;

CREATE FUNCTION public.update_project_visit(p_visit_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; n private.project_visits; v private.project_visits; o private.project_visits;
BEGIN
  p := private.project_monitor_lock((SELECT x.project_id FROM private.project_visits x WHERE x.id = p_visit_id));
  SELECT x.* INTO o FROM private.project_visits x WHERE x.id = p_visit_id FOR UPDATE;
  IF p_expected_version IS NULL THEN RAISE EXCEPTION 'Invalid visit version' USING ERRCODE = '22023'; END IF;
  IF o.version <> p_expected_version THEN RETURN jsonb_build_object('status', 'conflict', 'id', o.id, 'version', o.version); END IF;
  n := private.project_visit_input(p_data);
  UPDATE private.project_visits SET kind = n.kind, visit_date = n.visit_date, attendees = n.attendees, note = n.note, version = version + 1
    WHERE id = o.id RETURNING * INTO v;
  PERFORM private.project_record_event(p, 'visit', private.project_visit_label(v.kind) || ' dikemas kini', jsonb_build_object('visit_id', v.id,
    'before', jsonb_build_object('kind', o.kind, 'visit_date', o.visit_date, 'attendees', o.attendees, 'note', o.note), 'after', p_data));
  RETURN jsonb_build_object('status', 'updated', 'id', v.id, 'version', v.version);
END;
$fn$;

CREATE FUNCTION public.reserve_project_photo(p_visit_id uuid, p_caption text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE p private.projects; f private.project_photos; v_id uuid := pg_catalog.gen_random_uuid(); v_caption text;
BEGIN
  p := private.project_monitor_lock((SELECT x.project_id FROM private.project_visits x WHERE x.id = p_visit_id));
  v_caption := NULLIF(btrim(p_caption), '');
  IF char_length(v_caption) > 300 OR v_caption ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'Invalid photo caption' USING ERRCODE = '22023'; END IF;
  -- Muat naik yang terputus tidak mengunci slot selama-lamanya.
  IF (SELECT count(*) FROM private.project_photos x WHERE x.visit_id = p_visit_id AND (x.status = 'ready'
      OR (x.status = 'pending' AND x.created_at > pg_catalog.now() - interval '15 minutes'))) >= 12 THEN
    RAISE EXCEPTION 'Photo limit reached' USING ERRCODE = '54000';
  END IF;
  INSERT INTO private.project_photos(id, visit_id, path, caption, uploaded_by)
  VALUES (v_id, p_visit_id, p.id || '/' || p_visit_id || '/' || v_id || '.jpg', v_caption, auth.uid()) RETURNING * INTO f;
  RETURN jsonb_build_object('id', f.id, 'path', f.path);
END;
$fn$;

CREATE FUNCTION private.project_photo_lock(p_photo_id uuid) RETURNS private.project_photos
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE f private.project_photos;
BEGIN
  PERFORM private.project_monitor_lock((SELECT v.project_id FROM private.project_photos x JOIN private.project_visits v ON v.id = x.visit_id WHERE x.id = p_photo_id));
  SELECT x.* INTO f FROM private.project_photos x WHERE x.id = p_photo_id FOR UPDATE;
  RETURN f;
END;
$fn$;

CREATE FUNCTION public.confirm_project_photo(p_photo_id uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE f private.project_photos; p private.projects;
BEGIN
  f := private.project_photo_lock(p_photo_id);
  IF f.status = 'ready' THEN RETURN jsonb_build_object('status', 'unchanged', 'id', f.id, 'version', 1); END IF;
  IF f.status <> 'pending' OR f.uploaded_by <> auth.uid()
     OR NOT EXISTS (SELECT 1 FROM storage.objects o WHERE o.bucket_id = 'upp-project-photos' AND o.name = f.path) THEN
    RAISE EXCEPTION 'Photo upload is not complete' USING ERRCODE = '22023';
  END IF;
  UPDATE private.project_photos SET status = 'ready' WHERE id = f.id;
  SELECT x.* INTO p FROM private.projects x JOIN private.project_visits v ON v.project_id = x.id WHERE v.id = f.visit_id;
  PERFORM private.project_record_event(p, 'photo', 'Gambar ditambah', jsonb_build_object('photo_id', f.id, 'visit_id', f.visit_id));
  RETURN jsonb_build_object('status', 'updated', 'id', f.id, 'version', 1);
END;
$fn$;

CREATE FUNCTION public.remove_project_photo(p_photo_id uuid) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE f private.project_photos; p private.projects;
BEGIN
  f := private.project_photo_lock(p_photo_id);
  IF f.status = 'removed' THEN RETURN jsonb_build_object('status', 'unchanged', 'id', f.id, 'version', 1); END IF;
  UPDATE private.project_photos SET status = 'removed', removed_by = auth.uid() WHERE id = f.id;
  IF f.status = 'ready' THEN
    SELECT x.* INTO p FROM private.projects x JOIN private.project_visits v ON v.project_id = x.id WHERE v.id = f.visit_id;
    PERFORM private.project_record_event(p, 'photo', 'Gambar dibuang', jsonb_build_object('photo_id', f.id, 'visit_id', f.visit_id));
  END IF;
  RETURN jsonb_build_object('status', 'updated', 'id', f.id, 'version', 1);
END;
$fn$;

-- 5. GRANTS DAN PENGESAHAN -------------------------------------------------------------
DO $harden$
DECLARE f record; r text; np integer := 0; v_open boolean;
BEGIN
  FOR f IN SELECT p.oid, p.oid::regprocedure AS sig, p.proname, p.prosecdef, p.proconfig, p.proowner, n.nspname
    FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE (n.nspname = 'private' AND p.proname LIKE 'project\_%') OR (n.nspname = 'public' AND p.proname IN ('list_projects','get_project_summary','get_project','list_project_pics',
      'create_project','update_project','review_project','assign_project_pic','update_project_contract','update_project_progress','change_project_phase','add_project_note',
      'get_project_monitoring','set_project_document','add_project_visit','update_project_visit','reserve_project_photo','confirm_project_photo','remove_project_photo')) LOOP
    v_open := f.nspname = 'public' OR f.proname = 'project_photo_allowed';
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role', f.sig);
    IF v_open THEN EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig); END IF;
    IF f.nspname = 'public' THEN np := np + 1; END IF;
    IF f.prosecdef IS DISTINCT FROM v_open OR NOT COALESCE('search_path=""' = ANY (f.proconfig), false)
       OR pg_get_userbyid(f.proowner) <> 'postgres' THEN RAISE EXCEPTION 'Unsafe function configuration: %', f.sig; END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      IF has_function_privilege(r, f.oid, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND v_open) THEN
        RAISE EXCEPTION 'Unexpected function privilege: % %', r, f.sig; END IF;
    END LOOP;
  END LOOP;
  IF np <> 19 THEN RAISE EXCEPTION 'Unexpected RPC count: %', np; END IF;
  IF (SELECT count(*) FROM pg_catalog.pg_policies WHERE schemaname = 'storage' AND tablename = 'objects' AND policyname LIKE 'upp\_project\_photos\_%') <> 3 THEN
    RAISE EXCEPTION 'Photo policies missing';
  END IF;
  IF EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'upp-project-photos' AND public) THEN RAISE EXCEPTION 'Photo bucket must be private'; END IF;
END;
$harden$;
COMMIT;
SELECT 'PEMANTAUAN PROJEK DIPASANG' AS result;
