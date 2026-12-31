-- UPP ONE | Fasa 4 | Modul Tugasan V1: penyimpanan, RPC selamat, audit, notifikasi.
-- Migration tambahan sahaja: tiada perubahan pada peranan, kebenaran, table atau
-- function sedia ada. Jalankan di STAGING dahulu, kemudian ujian SQL yang sepadan.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN
    RAISE EXCEPTION 'Run as postgres';
  END IF;
  IF to_regclass('private.tasks') IS NOT NULL OR to_regclass('private.task_events') IS NOT NULL THEN
    RAISE EXCEPTION 'Tasks module already exists; inspect before proceeding';
  END IF;
  IF (SELECT count(*) FROM public.access_roles) <> 8
     OR (SELECT count(*) FROM public.access_permissions) <> 56
     OR (SELECT count(*) FROM public.role_permission_assignments) <> 154
     OR (SELECT count(*) FROM public.access_permissions WHERE code IN
       ('tasks.view','tasks.create','tasks.update','tasks.assign','tasks.review','tasks.approve')) <> 6 THEN
    RAISE EXCEPTION 'Foundation baseline mismatch';
  END IF;
  IF to_regclass('private.notifications') IS NULL
     OR to_regclass('public.staff_profiles') IS NULL
     OR to_regprocedure('private.has_permission(text)') IS NULL
     OR to_regprocedure('private.is_authorized_session()') IS NULL
     OR to_regprocedure('private.is_access_eligible()') IS NULL THEN
    RAISE EXCEPTION 'Required foundation objects missing';
  END IF;
END;
$preflight$;

-- 1. STORAGE --------------------------------------------------------------
CREATE TABLE private.tasks (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 300 AND title ~ '[^[:space:]]' AND title !~ '[[:cntrl:]]'),
  description text CHECK (description IS NULL OR (char_length(description) <= 4000 AND description ~ '[^[:space:]]')),
  priority text NOT NULL DEFAULT 'normal' CHECK (priority IN ('normal','urgent','critical')),
  status text NOT NULL DEFAULT 'assigned' CHECK (status IN ('assigned','in_progress','submitted','returned','completed','cancelled')),
  progress smallint NOT NULL DEFAULT 0 CHECK (progress BETWEEN 0 AND 100),
  due_date date NOT NULL CHECK (pg_catalog.isfinite(due_date)),
  assignee_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  request_payload jsonb NOT NULL CHECK (jsonb_typeof(request_payload) = 'object'),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  closed_at timestamptz,
  closed_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  CONSTRAINT tasks_request_unique UNIQUE (created_by, request_id),
  CONSTRAINT tasks_closed_state CHECK (
    (status IN ('completed','cancelled')) = (closed_at IS NOT NULL)
    AND (closed_at IS NULL) = (closed_by IS NULL)),
  CONSTRAINT tasks_completed_progress CHECK (status <> 'completed' OR progress = 100)
);
CREATE INDEX tasks_page_idx ON private.tasks (created_at DESC, id DESC);
CREATE INDEX tasks_assignee_idx ON private.tasks (assignee_user_id, created_at DESC, id DESC);
CREATE INDEX tasks_open_due_idx ON private.tasks (due_date) WHERE closed_at IS NULL;
CREATE INDEX tasks_closed_by_idx ON private.tasks (closed_by) WHERE closed_by IS NOT NULL;

-- Append-only: rekod audit dan juga garis masa yang dipaparkan kepada pengguna.
CREATE TABLE private.task_events (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  task_id uuid NOT NULL REFERENCES private.tasks(id) ON DELETE RESTRICT,
  event text NOT NULL CHECK (event IN ('created','updated','reassigned','progress','note','submitted','returned','completed','cancelled')),
  actor_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  old_status text,
  new_status text NOT NULL,
  progress smallint NOT NULL CHECK (progress BETWEEN 0 AND 100),
  note text CHECK (note IS NULL OR (char_length(note) <= 4000 AND note ~ '[^[:space:]]')),
  changes jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(changes) = 'object'),
  record_version bigint NOT NULL CHECK (record_version > 0),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX task_events_task_idx ON private.task_events (task_id, created_at DESC, id DESC);
CREATE INDEX task_events_actor_idx ON private.task_events (actor_user_id);

CREATE FUNCTION private.task_prevent_mutation() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  RAISE EXCEPTION 'Protected task record: % forbidden', TG_OP USING ERRCODE = '42501';
END;
$fn$;

CREATE FUNCTION private.task_before_update() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF NEW.id IS DISTINCT FROM OLD.id OR NEW.created_by IS DISTINCT FROM OLD.created_by
     OR NEW.created_at IS DISTINCT FROM OLD.created_at
     OR NEW.request_id IS DISTINCT FROM OLD.request_id
     OR NEW.request_payload IS DISTINCT FROM OLD.request_payload THEN
    RAISE EXCEPTION 'Immutable task identity' USING ERRCODE = '22023';
  END IF;
  IF OLD.closed_at IS NOT NULL THEN
    RAISE EXCEPTION 'Task is closed' USING ERRCODE = '22023';
  END IF;
  NEW.version := OLD.version + 1;
  NEW.updated_at := greatest(pg_catalog.clock_timestamp(), OLD.updated_at + interval '1 microsecond');
  RETURN NEW;
END;
$fn$;

CREATE TRIGGER before_update BEFORE UPDATE ON private.tasks FOR EACH ROW EXECUTE FUNCTION private.task_before_update();
CREATE TRIGGER deny_delete BEFORE DELETE ON private.tasks FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.tasks FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_change BEFORE UPDATE OR DELETE ON private.task_events FOR EACH ROW EXECUTE FUNCTION private.task_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.task_events FOR EACH STATEMENT EXECUTE FUNCTION private.task_prevent_mutation();
ALTER TABLE private.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.task_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.tasks, private.task_events FROM PUBLIC, anon, authenticated, service_role;

-- 2. HELPERS (dipanggil hanya dari RPC milik postgres) -----------------------
CREATE FUNCTION private.task_require_access(p_permission text) RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
BEGIN
  IF auth.uid() IS NULL OR private.is_authorized_session() IS NOT TRUE
     OR private.is_access_eligible() IS NOT TRUE
     OR private.has_permission('tasks.view') IS NOT TRUE
     OR private.has_permission(p_permission) IS NOT TRUE THEN
    RAISE EXCEPTION 'Task access denied' USING ERRCODE = '42501';
  END IF;
  RETURN auth.uid();
END;
$fn$;

CREATE FUNCTION private.task_today() RETURNS date
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT (pg_catalog.now() AT TIME ZONE 'Asia/Kuala_Lumpur')::date;
$fn$;

-- Pengagih/penyemak melihat semua; kakitangan lain hanya tugasan sendiri.
CREATE FUNCTION private.task_can_read(p_row private.tasks) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(private.has_permission('tasks.view') IS TRUE AND (
    p_row.assignee_user_id = auth.uid()
    OR private.has_permission('tasks.assign') IS TRUE
    OR private.has_permission('tasks.review') IS TRUE), false);
$fn$;

CREATE FUNCTION private.task_user_has_permission(p_user uuid, p_permission text) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT EXISTS (
    SELECT 1 FROM public.user_role_assignments a
    JOIN public.role_permission_assignments r ON r.role_code = a.role_code
    WHERE a.user_id = p_user AND r.permission_code = p_permission);
$fn$;

-- PIC mesti aktif dan berprofil. Pelulus tidak boleh menjadi PIC supaya tiada
-- sesiapa mengesahkan kerjanya sendiri.
CREATE FUNCTION private.task_pic_eligible(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(EXISTS (
      SELECT 1 FROM public.staff_profiles s
      JOIN public.user_access_profiles u ON u.user_id = s.user_id
      WHERE s.user_id = p_user AND u.status = 'active')
    AND private.task_user_has_permission(p_user, 'dashboard.view')
    AND private.task_user_has_permission(p_user, 'tasks.view')
    AND private.task_user_has_permission(p_user, 'tasks.update')
    AND NOT private.task_user_has_permission(p_user, 'tasks.approve'), false);
$fn$;

CREATE FUNCTION private.task_person(p_user uuid) RETURNS text
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE((SELECT s.full_name FROM public.staff_profiles s WHERE s.user_id = p_user), 'Profil belum lengkap');
$fn$;

CREATE FUNCTION private.task_is_overdue(p_row private.tasks) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT p_row.status IN ('assigned','in_progress','returned') AND p_row.due_date < private.task_today();
$fn$;

CREATE FUNCTION private.task_metadata(p_row private.tasks) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object(
    'id', p_row.id, 'title', p_row.title, 'priority', p_row.priority,
    'status', p_row.status, 'progress', p_row.progress, 'due_date', p_row.due_date,
    'is_overdue', private.task_is_overdue(p_row),
    'assignee_user_id', p_row.assignee_user_id,
    'assignee_name', private.task_person(p_row.assignee_user_id),
    'is_mine', p_row.assignee_user_id = auth.uid(),
    'created_at', p_row.created_at, 'updated_at', p_row.updated_at,
    'closed_at', p_row.closed_at, 'version', p_row.version);
$fn$;

-- Satu sumber peraturan peralihan: digunakan oleh UI dan setiap RPC tulis.
CREATE FUNCTION private.task_allowed_actions(p_row private.tasks) RETURNS text[]
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  WITH ctx AS (
    SELECT p_row.closed_at IS NULL AS is_open,
      p_row.assignee_user_id = auth.uid() AS mine,
      private.has_permission('tasks.create') IS TRUE AS can_create,
      private.has_permission('tasks.update') IS TRUE AS can_update,
      private.has_permission('tasks.assign') IS TRUE AS can_assign,
      private.has_permission('tasks.review') IS TRUE AS can_review,
      private.has_permission('tasks.approve') IS TRUE AS can_approve)
  SELECT COALESCE(array_agg(a.action ORDER BY a.ord) FILTER (WHERE a.allowed), '{}'::text[])
  FROM ctx CROSS JOIN LATERAL (VALUES
    (1, 'progress', is_open AND mine AND can_update AND p_row.status IN ('assigned','in_progress','returned')),
    (2, 'submit',   is_open AND mine AND can_update AND p_row.status IN ('assigned','in_progress','returned')),
    (3, 'approve',  is_open AND NOT mine AND can_review AND can_approve AND p_row.status = 'submitted'),
    (4, 'return',   is_open AND NOT mine AND can_review AND p_row.status = 'submitted'),
    (5, 'edit',     is_open AND can_create AND can_update AND p_row.status <> 'submitted'),
    (6, 'reassign', is_open AND can_assign AND p_row.status <> 'submitted'),
    (7, 'note',     is_open AND (mine AND can_update OR can_assign OR can_review)),
    (8, 'cancel',   is_open AND can_create AND can_approve)
  ) AS a(ord, action, allowed);
$fn$;

CREATE FUNCTION private.task_note(p_note text, p_required boolean) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
DECLARE v text := NULLIF(btrim(p_note, E' \t\r\n'), '');
BEGIN
  IF (p_required AND v IS NULL) OR char_length(v) > 4000 OR (v IS NOT NULL AND v !~ '[^[:space:]]') THEN
    RAISE EXCEPTION 'Invalid task note' USING ERRCODE = '22023';
  END IF;
  RETURN v;
END;
$fn$;

CREATE FUNCTION private.task_validate_payload(p_data jsonb, p_allowed text[]) RETURNS void
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
BEGIN
  IF p_data IS NULL OR jsonb_typeof(p_data) <> 'object' OR octet_length(p_data::text) > 32768 THEN
    RAISE EXCEPTION 'Invalid task payload' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM jsonb_each(p_data) e
             WHERE NOT (e.key = ANY (p_allowed)) OR jsonb_typeof(e.value) NOT IN ('string','null')) THEN
    RAISE EXCEPTION 'Unsupported task field or type' USING ERRCODE = '22023';
  END IF;
END;
$fn$;

CREATE FUNCTION private.task_input_title(p_data jsonb) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
DECLARE v text := NULLIF(btrim(p_data->>'title'), '');
BEGIN
  IF v IS NULL OR char_length(v) > 300 OR v !~ '[^[:space:]]' OR v ~ '[[:cntrl:]]' THEN
    RAISE EXCEPTION 'Invalid task title' USING ERRCODE = '22023';
  END IF;
  RETURN v;
END;
$fn$;

CREATE FUNCTION private.task_input_priority(p_data jsonb) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $fn$
DECLARE v text := COALESCE(p_data->>'priority', 'normal');
BEGIN
  IF v NOT IN ('normal','urgent','critical') THEN
    RAISE EXCEPTION 'Invalid task priority' USING ERRCODE = '22023';
  END IF;
  RETURN v;
END;
$fn$;

CREATE FUNCTION private.task_input_due(p_data jsonb) RETURNS date
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
DECLARE v text := p_data->>'due_date'; d date;
BEGIN
  IF v IS NULL OR v !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
    RAISE EXCEPTION 'Invalid task due date' USING ERRCODE = '22023';
  END IF;
  BEGIN
    d := v::date;
  EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN
    RAISE EXCEPTION 'Invalid task due date' USING ERRCODE = '22023';
  END;
  RETURN d;
END;
$fn$;

CREATE FUNCTION private.task_record_event(p_row private.tasks, p_event text, p_old_status text,
  p_note text DEFAULT NULL, p_changes jsonb DEFAULT '{}'::jsonb) RETURNS uuid
LANGUAGE sql VOLATILE SET search_path = '' AS $fn$
  INSERT INTO private.task_events(task_id,event,actor_user_id,old_status,new_status,progress,note,changes,record_version)
  VALUES (p_row.id, p_event, auth.uid(), p_old_status, p_row.status, p_row.progress, p_note, p_changes, p_row.version)
  RETURNING id;
$fn$;

-- Teks notifikasi umum sahaja; tajuk dan catatan tugasan tidak didedahkan.
CREATE FUNCTION private.task_notify(p_recipient uuid, p_task uuid, p_event uuid, p_code text,
  p_message text, p_priority text DEFAULT 'normal') RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
BEGIN
  IF p_recipient IS DISTINCT FROM auth.uid()
     AND EXISTS (SELECT 1 FROM public.user_access_profiles u WHERE u.user_id = p_recipient AND u.status = 'active')
     AND private.task_user_has_permission(p_recipient, 'dashboard.view') THEN
    INSERT INTO private.notifications(recipient_user_id,actor_user_id,category,event_code,title,message,priority,source_module,source_record_id,deduplication_key)
    VALUES (p_recipient, auth.uid(), 'task', p_code, 'Makluman tugasan', p_message, p_priority,
      CASE WHEN p_task IS NULL THEN NULL ELSE 'tasks' END, p_task, 'task:' || p_event::text)
    ON CONFLICT (recipient_user_id, deduplication_key) DO NOTHING;
  END IF;
END;
$fn$;

CREATE FUNCTION private.task_notify_approvers(p_task uuid, p_event uuid, p_code text, p_message text) RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE u uuid;
BEGIN
  FOR u IN SELECT DISTINCT a.user_id FROM public.user_role_assignments a
    JOIN public.role_permission_assignments r ON r.role_code = a.role_code
    WHERE r.permission_code = 'tasks.approve' LOOP
    PERFORM private.task_notify(u, p_task, p_event, p_code, p_message);
  END LOOP;
END;
$fn$;

CREATE FUNCTION private.task_result(p_status text, p_id uuid, p_version bigint) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fn$
  SELECT jsonb_build_object('status', p_status, 'id', p_id, 'version', p_version);
$fn$;

-- Kunci Foundation diambil SEBELUM semakan akses, sama seperti modul surat.
CREATE FUNCTION private.task_lock(p_id uuid, p_expected_version bigint, p_permission text) RETURNS private.tasks
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $fn$
DECLARE t private.tasks;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  PERFORM private.task_require_access(p_permission);
  IF p_expected_version IS NULL OR p_expected_version < 1 THEN
    RAISE EXCEPTION 'Invalid task version' USING ERRCODE = '22023';
  END IF;
  SELECT x.* INTO t FROM private.tasks x WHERE x.id = p_id AND private.task_can_read(x) FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Task not found' USING ERRCODE = 'P0002';
  END IF;
  RETURN t;
END;
$fn$;

CREATE FUNCTION private.task_require_action(p_row private.tasks, p_action text) RETURNS void
LANGUAGE plpgsql STABLE SET search_path = '' AS $fn$
BEGIN
  IF NOT (p_action = ANY (private.task_allowed_actions(p_row))) THEN
    RAISE EXCEPTION 'Task action not allowed' USING ERRCODE = '42501';
  END IF;
END;
$fn$;

-- 3. READ RPC ----------------------------------------------------------------
CREATE FUNCTION public.list_tasks(p_search text DEFAULT NULL, p_scope text DEFAULT 'all',
  p_status text DEFAULT NULL, p_priority text DEFAULT NULL, p_overdue_only boolean DEFAULT false,
  p_limit integer DEFAULT 20, p_before_created_at timestamptz DEFAULT NULL, p_before_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid; v_search text; v_result jsonb;
BEGIN
  v_actor := private.task_require_access('tasks.view');
  v_search := NULLIF(btrim(p_search), '');
  IF char_length(v_search) > 200 OR v_search ~ '[[:cntrl:]]'
     OR p_scope IS NULL OR p_scope NOT IN ('all','mine','open')
     OR (p_status IS NOT NULL AND p_status NOT IN ('assigned','in_progress','submitted','returned','completed','cancelled'))
     OR (p_priority IS NOT NULL AND p_priority NOT IN ('normal','urgent','critical'))
     OR p_overdue_only IS NULL OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
     OR ((p_before_created_at IS NULL) <> (p_before_id IS NULL))
     OR (p_before_created_at IS NOT NULL AND NOT pg_catalog.isfinite(p_before_created_at)) THEN
    RAISE EXCEPTION 'Invalid task filter' USING ERRCODE = '22023';
  END IF;
  WITH page AS (
    SELECT t AS row_data, t.created_at, t.id FROM private.tasks t
    WHERE private.task_can_read(t)
      AND (p_scope <> 'mine' OR t.assignee_user_id = v_actor)
      AND (p_scope <> 'open' OR t.closed_at IS NULL)
      AND (p_status IS NULL OR t.status = p_status)
      AND (p_priority IS NULL OR t.priority = p_priority)
      AND (NOT p_overdue_only OR private.task_is_overdue(t))
      AND (v_search IS NULL OR strpos(lower(t.title), lower(v_search)) > 0
           OR strpos(lower(private.task_person(t.assignee_user_id)), lower(v_search)) > 0)
      AND (p_before_created_at IS NULL OR (t.created_at, t.id) < (p_before_created_at, p_before_id))
    ORDER BY t.created_at DESC, t.id DESC LIMIT p_limit + 1
  ), shown AS (SELECT * FROM page ORDER BY created_at DESC, id DESC LIMIT p_limit)
  SELECT jsonb_build_object(
    'items', COALESCE((SELECT jsonb_agg(private.task_metadata(s.row_data) ORDER BY s.created_at DESC, s.id DESC) FROM shown s), '[]'::jsonb),
    'has_more', (SELECT count(*) > p_limit FROM page),
    'next_cursor', CASE WHEN (SELECT count(*) > p_limit FROM page) THEN
      (SELECT jsonb_build_object('created_at', created_at, 'id', id) FROM shown ORDER BY created_at, id LIMIT 1) END)
  INTO v_result;
  RETURN v_result;
END;
$fn$;

CREATE FUNCTION public.get_task_summary() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid;
BEGIN
  v_actor := private.task_require_access('tasks.view');
  RETURN (SELECT jsonb_build_object(
    'open', count(*) FILTER (WHERE t.closed_at IS NULL),
    'mine_open', count(*) FILTER (WHERE t.closed_at IS NULL AND t.assignee_user_id = v_actor),
    'overdue', count(*) FILTER (WHERE private.task_is_overdue(t)),
    'submitted', count(*) FILTER (WHERE t.status = 'submitted'),
    'completed', count(*) FILTER (WHERE t.status = 'completed'))
    FROM private.tasks t WHERE private.task_can_read(t));
END;
$fn$;

CREATE FUNCTION public.get_task(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE t private.tasks;
BEGIN
  PERFORM private.task_require_access('tasks.view');
  SELECT x.* INTO t FROM private.tasks x WHERE x.id = p_id AND private.task_can_read(x);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Task not found' USING ERRCODE = 'P0002';
  END IF;
  RETURN private.task_metadata(t) || jsonb_build_object(
    'description', t.description,
    'created_by_name', private.task_person(t.created_by),
    'actions', to_jsonb(private.task_allowed_actions(t)),
    'events_total', (SELECT count(*) FROM private.task_events e WHERE e.task_id = t.id),
    'events', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('id', e.id, 'event', e.event,
        'actor_name', private.task_person(e.actor_user_id), 'new_status', e.new_status,
        'progress', e.progress, 'note', e.note, 'created_at', e.created_at)
        ORDER BY e.created_at DESC, e.id DESC)
      FROM (SELECT * FROM private.task_events x WHERE x.task_id = t.id
            ORDER BY x.created_at DESC, x.id DESC LIMIT 100) e), '[]'::jsonb));
END;
$fn$;

CREATE FUNCTION public.list_task_assignees() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
  PERFORM private.task_require_access('tasks.assign');
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object('user_id', s.user_id, 'full_name', s.full_name, 'position_label', p.label)
      ORDER BY s.full_name, s.user_id)
    FROM public.staff_profiles s
    JOIN public.organization_positions p ON p.code = s.position_code
    WHERE s.user_id <> auth.uid() AND private.task_pic_eligible(s.user_id)), '[]'::jsonb);
END;
$fn$;

-- 4. WRITE RPC ---------------------------------------------------------------
CREATE FUNCTION public.create_task(p_request_id uuid, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE v_actor uuid; t private.tasks; v_text text; v_assignee uuid; v_due date; v_event uuid;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  v_actor := private.task_require_access('tasks.create');
  PERFORM private.task_require_access('tasks.assign');
  IF p_request_id IS NULL THEN
    RAISE EXCEPTION 'Invalid task request' USING ERRCODE = '22023';
  END IF;
  PERFORM private.task_validate_payload(p_data, ARRAY['title','description','assignee_user_id','priority','due_date']);
  -- Cubaan semula selepas sambungan terputus tidak mencipta tugasan kedua.
  SELECT x.* INTO t FROM private.tasks x WHERE x.created_by = v_actor AND x.request_id = p_request_id;
  IF FOUND THEN
    IF t.request_payload IS DISTINCT FROM p_data THEN
      RAISE EXCEPTION 'Request key already used' USING ERRCODE = '22023';
    END IF;
    RETURN private.task_result('unchanged', t.id, t.version);
  END IF;
  v_text := p_data->>'assignee_user_id';
  IF v_text IS NULL OR v_text !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN
    RAISE EXCEPTION 'Invalid task assignee' USING ERRCODE = '22023';
  END IF;
  v_assignee := v_text::uuid;
  IF v_assignee = v_actor OR private.task_pic_eligible(v_assignee) IS NOT TRUE THEN
    RAISE EXCEPTION 'Task assignee unavailable' USING ERRCODE = '22023';
  END IF;
  v_due := private.task_input_due(p_data);
  IF v_due < private.task_today() THEN
    RAISE EXCEPTION 'Task due date is in the past' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.tasks(title,description,priority,due_date,assignee_user_id,created_by,request_id,request_payload)
  VALUES (private.task_input_title(p_data), private.task_note(p_data->>'description', false),
    private.task_input_priority(p_data), v_due, v_assignee, v_actor, p_request_id, p_data)
  RETURNING * INTO t;
  v_event := private.task_record_event(t, 'created', NULL, NULL, jsonb_build_object(
    'title', t.title, 'description', t.description, 'priority', t.priority,
    'due_date', t.due_date, 'assignee_user_id', t.assignee_user_id));
  PERFORM private.task_notify(t.assignee_user_id, t.id, v_event, 'task_assigned',
    'Anda telah ditetapkan sebagai PIC bagi satu tugasan baharu.',
    CASE t.priority WHEN 'critical' THEN 'critical' WHEN 'urgent' THEN 'high' ELSE 'normal' END);
  RETURN private.task_result('created', t.id, t.version);
END;
$fn$;

CREATE FUNCTION public.update_task(p_id uuid, p_expected_version bigint, p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_changes jsonb := '{}'::jsonb; v_event uuid;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.create');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  PERFORM private.task_require_action(o, 'edit');
  PERFORM private.task_validate_payload(p_data, ARRAY['title','description','priority','due_date']);
  n := o;
  IF p_data ? 'title' THEN n.title := private.task_input_title(p_data); END IF;
  IF p_data ? 'description' THEN n.description := private.task_note(p_data->>'description', false); END IF;
  IF p_data ? 'priority' THEN n.priority := private.task_input_priority(p_data); END IF;
  IF p_data ? 'due_date' THEN n.due_date := private.task_input_due(p_data); END IF;
  IF n.due_date IS DISTINCT FROM o.due_date AND n.due_date < private.task_today() THEN
    RAISE EXCEPTION 'Task due date is in the past' USING ERRCODE = '22023';
  END IF;
  IF n.title IS DISTINCT FROM o.title THEN v_changes := v_changes || jsonb_build_object('title', jsonb_build_array(o.title, n.title)); END IF;
  IF n.description IS DISTINCT FROM o.description THEN v_changes := v_changes || jsonb_build_object('description', jsonb_build_array(o.description, n.description)); END IF;
  IF n.priority IS DISTINCT FROM o.priority THEN v_changes := v_changes || jsonb_build_object('priority', jsonb_build_array(o.priority, n.priority)); END IF;
  IF n.due_date IS DISTINCT FROM o.due_date THEN v_changes := v_changes || jsonb_build_object('due_date', jsonb_build_array(o.due_date, n.due_date)); END IF;
  IF v_changes = '{}'::jsonb THEN RETURN private.task_result('unchanged', o.id, o.version); END IF;
  UPDATE private.tasks SET title = n.title, description = n.description, priority = n.priority, due_date = n.due_date
    WHERE id = o.id RETURNING * INTO n;
  v_event := private.task_record_event(n, 'updated', o.status, NULL, v_changes);
  PERFORM private.task_notify(n.assignee_user_id, n.id, v_event, 'task_updated', 'Butiran satu tugasan anda telah dikemas kini.');
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.reassign_task(p_id uuid, p_expected_version bigint, p_assignee_user_id uuid, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_note text; v_event uuid;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.assign');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  PERFORM private.task_require_action(o, 'reassign');
  v_note := private.task_note(p_note, false);
  IF p_assignee_user_id IS NULL OR p_assignee_user_id = auth.uid() OR p_assignee_user_id = o.assignee_user_id
     OR private.task_pic_eligible(p_assignee_user_id) IS NOT TRUE THEN
    RAISE EXCEPTION 'Task assignee unavailable' USING ERRCODE = '22023';
  END IF;
  UPDATE private.tasks SET assignee_user_id = p_assignee_user_id, status = 'assigned'
    WHERE id = o.id RETURNING * INTO n;
  v_event := private.task_record_event(n, 'reassigned', o.status, v_note,
    jsonb_build_object('assignee_user_id', jsonb_build_array(o.assignee_user_id, n.assignee_user_id)));
  PERFORM private.task_notify(n.assignee_user_id, n.id, v_event, 'task_assigned', 'Anda telah ditetapkan sebagai PIC bagi satu tugasan.',
    CASE n.priority WHEN 'critical' THEN 'critical' WHEN 'urgent' THEN 'high' ELSE 'normal' END);
  -- PIC lama hilang akses, maka notifikasinya tidak membawa ID rekod.
  PERFORM private.task_notify(o.assignee_user_id, NULL, v_event, 'task_unassigned', 'Satu tugasan anda telah diserahkan kepada PIC lain.');
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.update_task_progress(p_id uuid, p_expected_version bigint, p_progress integer, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_note text;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.update');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  PERFORM private.task_require_action(o, 'progress');
  v_note := private.task_note(p_note, false);
  IF p_progress IS NULL OR p_progress NOT BETWEEN 0 AND 100 THEN
    RAISE EXCEPTION 'Invalid task progress' USING ERRCODE = '22023';
  END IF;
  IF o.status = 'in_progress' AND o.progress = p_progress AND v_note IS NULL THEN
    RETURN private.task_result('unchanged', o.id, o.version);
  END IF;
  UPDATE private.tasks SET status = 'in_progress', progress = p_progress WHERE id = o.id RETURNING * INTO n;
  PERFORM private.task_record_event(n, 'progress', o.status, v_note, jsonb_build_object('progress', jsonb_build_array(o.progress, n.progress)));
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.submit_task(p_id uuid, p_expected_version bigint, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_note text; v_event uuid;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.update');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  PERFORM private.task_require_action(o, 'submit');
  v_note := private.task_note(p_note, true);
  UPDATE private.tasks SET status = 'submitted' WHERE id = o.id RETURNING * INTO n;
  v_event := private.task_record_event(n, 'submitted', o.status, v_note);
  PERFORM private.task_notify_approvers(n.id, v_event, 'task_submitted', 'Satu tugasan menunggu pengesahan anda.');
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.review_task(p_id uuid, p_expected_version bigint, p_decision text, p_note text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_note text; v_event uuid;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.review');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('approve','return') THEN
    RAISE EXCEPTION 'Invalid task decision' USING ERRCODE = '22023';
  END IF;
  PERFORM private.task_require_action(o, p_decision);
  v_note := private.task_note(p_note, p_decision = 'return');
  IF p_decision = 'approve' THEN
    UPDATE private.tasks SET status = 'completed', progress = 100, closed_at = pg_catalog.clock_timestamp(), closed_by = auth.uid()
      WHERE id = o.id RETURNING * INTO n;
    v_event := private.task_record_event(n, 'completed', o.status, v_note);
    PERFORM private.task_notify(n.assignee_user_id, n.id, v_event, 'task_completed', 'Satu tugasan anda telah disahkan selesai.');
  ELSE
    UPDATE private.tasks SET status = 'returned' WHERE id = o.id RETURNING * INTO n;
    v_event := private.task_record_event(n, 'returned', o.status, v_note);
    PERFORM private.task_notify(n.assignee_user_id, n.id, v_event, 'task_returned', 'Satu tugasan dikembalikan kepada anda untuk tindakan lanjut.', 'high');
  END IF;
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.cancel_task(p_id uuid, p_expected_version bigint, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_note text; v_event uuid;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.approve');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  PERFORM private.task_require_action(o, 'cancel');
  v_note := private.task_note(p_note, true);
  UPDATE private.tasks SET status = 'cancelled', closed_at = pg_catalog.clock_timestamp(), closed_by = auth.uid()
    WHERE id = o.id RETURNING * INTO n;
  v_event := private.task_record_event(n, 'cancelled', o.status, v_note);
  PERFORM private.task_notify(n.assignee_user_id, n.id, v_event, 'task_cancelled', 'Satu tugasan anda telah dibatalkan.');
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

CREATE FUNCTION public.add_task_note(p_id uuid, p_expected_version bigint, p_note text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE o private.tasks; n private.tasks; v_note text; v_event uuid;
BEGIN
  o := private.task_lock(p_id, p_expected_version, 'tasks.view');
  IF o.version <> p_expected_version THEN RETURN private.task_result('conflict', o.id, o.version); END IF;
  PERFORM private.task_require_action(o, 'note');
  v_note := private.task_note(p_note, true);
  -- Versi dinaikkan supaya hantaran berganda ditolak sebagai konflik.
  UPDATE private.tasks SET updated_at = updated_at WHERE id = o.id RETURNING * INTO n;
  v_event := private.task_record_event(n, 'note', o.status, v_note);
  IF n.assignee_user_id = auth.uid() THEN
    PERFORM private.task_notify_approvers(n.id, v_event, 'task_note', 'Terdapat catatan baharu pada satu tugasan.');
  ELSE
    PERFORM private.task_notify(n.assignee_user_id, n.id, v_event, 'task_note', 'Terdapat catatan baharu pada satu tugasan anda.');
  END IF;
  RETURN private.task_result('updated', n.id, n.version);
END;
$fn$;

-- 5. GRANTS DAN PENGESAHAN ----------------------------------------------------
DO $grants$
DECLARE f record; r text; np integer := 0; ni integer := 0;
BEGIN
  FOR f IN SELECT p.oid, p.oid::regprocedure AS sig, p.prosecdef, p.proconfig, p.proowner, n.nspname
    FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE (n.nspname = 'private' AND p.proname LIKE 'task\_%')
       OR (n.nspname = 'public' AND p.proname IN ('list_tasks','get_task_summary','get_task','list_task_assignees',
         'create_task','update_task','reassign_task','update_task_progress','submit_task','review_task','cancel_task','add_task_note')) LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role', f.sig);
    IF f.nspname = 'public' THEN
      np := np + 1;
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.sig);
    ELSE
      ni := ni + 1;
    END IF;
    IF f.prosecdef IS DISTINCT FROM (f.nspname = 'public')
       OR NOT COALESCE('search_path=""' = ANY (f.proconfig), false)
       OR pg_get_userbyid(f.proowner) <> 'postgres' THEN
      RAISE EXCEPTION 'Unsafe function configuration: %', f.sig;
    END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      IF has_function_privilege(r, f.oid, 'EXECUTE') IS DISTINCT FROM (r = 'authenticated' AND f.nspname = 'public') THEN
        RAISE EXCEPTION 'Unexpected RPC privilege: % %', r, f.sig;
      END IF;
    END LOOP;
  END LOOP;
  IF np <> 12 OR ni <> 22 THEN
    RAISE EXCEPTION 'Unexpected function count: % public, % private', np, ni;
  END IF;
END;
$grants$;

DO $verify$
DECLARE t text; r text; p text; o oid;
BEGIN
  FOREACH t IN ARRAY ARRAY['tasks','task_events'] LOOP
    o := to_regclass('private.' || t);
    IF o IS NULL OR NOT EXISTS (SELECT 1 FROM pg_class WHERE oid = o AND relrowsecurity)
       OR EXISTS (SELECT 1 FROM pg_policy WHERE polrelid = o) THEN
      RAISE EXCEPTION 'Unsafe table: %', t;
    END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
        IF has_table_privilege(r, o, p) THEN RAISE EXCEPTION 'Unexpected table grant: % % %', r, t, p; END IF;
      END LOOP;
      FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','REFERENCES'] LOOP
        IF has_any_column_privilege(r, o, p) THEN RAISE EXCEPTION 'Unexpected column grant: % % %', r, t, p; END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  IF (SELECT count(*) FROM public.access_roles) <> 8
     OR (SELECT count(*) FROM public.access_permissions) <> 56
     OR (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN
    RAISE EXCEPTION 'RBAC baseline changed';
  END IF;
END;
$verify$;
COMMIT;
