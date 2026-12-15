-- UPP ONE | Module 2.2B | 2026-12-15
-- Master Roadmap V2.0 / Smart Development Protocol V1.1
-- STAGING ONLY. Additive migration; no operational data or pilot activation.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
DO $preflight$
BEGIN
  IF current_user <> 'postgres' OR
    (SELECT count(*) FROM public.access_roles) <> 8 OR
    (SELECT count(*) FROM public.access_permissions) <> 56 OR
    (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN
    RAISE EXCEPTION 'Foundation baseline mismatch';
  END IF;
  IF (SELECT count(*) FROM public.access_permissions WHERE code IN
    ('correspondence.view','correspondence.create','correspondence.update',
     'correspondence.assign','correspondence.review','correspondence.approve',
     'correspondence.archive','correspondence.export')) <> 8 THEN
    RAISE EXCEPTION 'Correspondence permissions missing';
  END IF;
END;
$preflight$;

-- Permanent request ledger: retry keys are scoped to authenticated actor.
-- Store original request for exact replay checks; never expose ledger to clients.
CREATE TABLE private.correspondence_creation_requests (
  actor_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  request_id uuid NOT NULL,
  operation text NOT NULL CHECK (operation IN ('file','incoming','outgoing')),
  payload jsonb NOT NULL CHECK (jsonb_typeof(payload)='object' AND octet_length(payload::text)<=16384),
  record_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  PRIMARY KEY(actor_user_id,request_id)
);
ALTER TABLE private.correspondence_creation_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.correspondence_creation_requests FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER deny_update BEFORE UPDATE ON private.correspondence_creation_requests FOR EACH ROW EXECUTE FUNCTION private.correspondence_prevent_mutation();
CREATE TRIGGER deny_delete BEFORE DELETE ON private.correspondence_creation_requests FOR EACH ROW EXECUTE FUNCTION private.correspondence_prevent_mutation();
CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.correspondence_creation_requests FOR EACH STATEMENT EXECUTE FUNCTION private.correspondence_prevent_mutation();
CREATE INDEX correspondence_page_idx ON private.correspondence(created_at DESC,id DESC);
CREATE INDEX file_references_page_idx ON private.file_references(created_at DESC,id DESC);

-- Helpers run as invoker inside reviewed postgres-owned definer RPCs.
CREATE FUNCTION private.correspondence_require_access(p_permission text) RETURNS uuid
LANGUAGE plpgsql STABLE SET search_path='' AS $fn$
BEGIN
  IF auth.uid() IS NULL OR private.is_authorized_session() IS NOT TRUE
    OR private.is_access_eligible() IS NOT TRUE
    OR private.has_permission('correspondence.view') IS NOT TRUE
    OR private.has_permission(p_permission) IS NOT TRUE THEN
    RAISE EXCEPTION 'Correspondence access denied' USING ERRCODE='42501';
  END IF;
  RETURN auth.uid();
END;
$fn$;

-- No organization subdivision exists in this pilot: management/head scope is UPP only.
-- Draft/returned outgoing records are never general catalogue entries.
CREATE FUNCTION private.correspondence_can_read(p_row private.correspondence) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $fn$
 SELECT COALESCE(
   private.has_permission('correspondence.view') IS TRUE AND (
     private.has_role('management') IS TRUE OR private.has_role('unit_head') IS TRUE
     OR p_row.created_by=auth.uid()
     OR (NOT (p_row.direction='outgoing' AND p_row.status IN ('draft','returned'))
         AND (p_row.visibility='normal' OR EXISTS (
           SELECT 1 FROM private.correspondence_assignments a
           WHERE a.correspondence_id=p_row.id AND a.assignee_user_id=auth.uid()
             AND a.status IN ('pending','in_progress')
         )))
   ),false);
$fn$;

-- File titles may contain sensitive information. Administration manages the
-- catalogue; other users see own entries or references linked to visible letters.
CREATE FUNCTION private.correspondence_can_read_file(p_row private.file_references) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $fn$
 SELECT COALESCE(private.has_permission('correspondence.view') IS TRUE AND (
   private.has_role('administration') IS TRUE OR p_row.created_by=auth.uid()
   OR EXISTS (SELECT 1 FROM private.correspondence c WHERE c.file_reference_id=p_row.id
     AND private.correspondence_can_read(c))
 ),false);
$fn$;

-- Explicit metadata allowlist; no document URLs, notes, minutes, PIC identities or audit.
CREATE FUNCTION private.correspondence_metadata(p_row private.correspondence) RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $fn$
 SELECT jsonb_build_object('id',p_row.id,'direction',p_row.direction,
  'registration_number',p_row.registration_number,'reference_number',p_row.reference_number,
  'file_reference_id',p_row.file_reference_id,'subject',p_row.subject,
  'letter_date',p_row.letter_date,'received_date',p_row.received_date,
  'outgoing_date',p_row.outgoing_date,'category',p_row.category,'priority',p_row.priority,
  'visibility',p_row.visibility,'status',p_row.status,'created_at',p_row.created_at,
  'updated_at',p_row.updated_at,'version',p_row.version,'archived_at',p_row.archived_at);
$fn$;
CREATE FUNCTION private.correspondence_file_metadata(p_row private.file_references) RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $fn$
 SELECT jsonb_build_object('id',p_row.id,'file_number',p_row.file_number,'title',p_row.title,
 'is_active',p_row.is_active,'created_at',p_row.created_at,'updated_at',p_row.updated_at,'version',p_row.version);
$fn$;

CREATE FUNCTION public.list_correspondence(
 p_search text DEFAULT NULL, p_direction text DEFAULT NULL, p_status text DEFAULT NULL,
 p_priority text DEFAULT NULL, p_file_reference_id uuid DEFAULT NULL,
 p_date_from date DEFAULT NULL, p_date_to date DEFAULT NULL,
 p_assigned_to_me boolean DEFAULT false, p_archive_filter text DEFAULT 'active',
 p_limit integer DEFAULT 20, p_before_created_at timestamptz DEFAULT NULL,
 p_before_id uuid DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE v_actor uuid; v_result jsonb; v_search text;
BEGIN
 v_actor:=private.correspondence_require_access('correspondence.view');
 v_search:=NULLIF(btrim(p_search),'');
 IF char_length(v_search)>200 OR v_search ~ '[[:cntrl:]]'
   OR (p_direction IS NOT NULL AND p_direction NOT IN ('incoming','outgoing'))
   OR (p_status IS NOT NULL AND p_status NOT IN ('registered','awaiting_minutes','awaiting_action','in_progress','completed','cancelled','draft','under_review','returned','awaiting_signature','signed','sent'))
   OR (p_priority IS NOT NULL AND p_priority NOT IN ('normal','urgent','critical'))
   OR p_assigned_to_me IS NULL OR p_archive_filter IS NULL OR p_archive_filter NOT IN ('active','archived','all')
   OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
   OR (p_date_from IS NOT NULL AND NOT isfinite(p_date_from))
   OR (p_date_to IS NOT NULL AND NOT isfinite(p_date_to)) OR p_date_from>p_date_to
   OR ((p_before_created_at IS NULL)<>(p_before_id IS NULL))
   OR (p_before_created_at IS NOT NULL AND NOT isfinite(p_before_created_at)) THEN
   RAISE EXCEPTION 'Invalid correspondence filter' USING ERRCODE='22023';
 END IF;
 WITH page AS (
   SELECT c AS row_data,c.created_at,c.id FROM private.correspondence c
   WHERE private.correspondence_can_read(c)
     AND (p_direction IS NULL OR c.direction=p_direction)
     AND (p_status IS NULL OR c.status=p_status)
     AND (p_priority IS NULL OR c.priority=p_priority)
     AND (p_file_reference_id IS NULL OR c.file_reference_id=p_file_reference_id)
     AND (p_date_from IS NULL OR (c.created_at AT TIME ZONE 'Asia/Kuala_Lumpur')::date>=p_date_from)
     AND (p_date_to IS NULL OR (c.created_at AT TIME ZONE 'Asia/Kuala_Lumpur')::date<=p_date_to)
     AND (p_archive_filter='all' OR (p_archive_filter='active' AND c.archived_at IS NULL) OR (p_archive_filter='archived' AND c.archived_at IS NOT NULL))
     AND (NOT p_assigned_to_me OR EXISTS (SELECT 1 FROM private.correspondence_assignments a WHERE a.correspondence_id=c.id AND a.assignee_user_id=v_actor AND a.status IN ('pending','in_progress')))
     AND (v_search IS NULL OR strpos(lower(c.subject),lower(v_search))>0 OR strpos(lower(c.registration_number),lower(v_search))>0 OR strpos(lower(c.reference_number),lower(v_search))>0)
     AND (p_before_created_at IS NULL OR (c.created_at,c.id)<(p_before_created_at,p_before_id))
   ORDER BY c.created_at DESC,c.id DESC LIMIT p_limit+1
 ), shown AS (SELECT * FROM page ORDER BY created_at DESC,id DESC LIMIT p_limit)
 SELECT jsonb_build_object('items',COALESCE((SELECT jsonb_agg(private.correspondence_metadata(s.row_data) ORDER BY s.created_at DESC,s.id DESC) FROM shown s),'[]'::jsonb),
 'has_more',(SELECT count(*)>p_limit FROM page),
 'next_cursor',CASE WHEN (SELECT count(*)>p_limit FROM page) THEN (SELECT jsonb_build_object('created_at',created_at,'id',id) FROM shown ORDER BY created_at,id LIMIT 1) END) INTO v_result;
 RETURN v_result;
END;
$fn$;

CREATE FUNCTION public.get_correspondence(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE v_actor uuid; v_row private.correspondence; v_result jsonb;
BEGIN
 v_actor:=private.correspondence_require_access('correspondence.view');
 SELECT c.* INTO v_row FROM private.correspondence c WHERE c.id=p_id AND private.correspondence_can_read(c);
 IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE='P0002'; END IF;
 v_result:=private.correspondence_metadata(v_row);
 IF v_row.created_by=v_actor OR private.has_role('management') IS TRUE OR private.has_role('unit_head') IS TRUE
 OR EXISTS (SELECT 1 FROM private.correspondence_assignments a WHERE a.correspondence_id=v_row.id AND a.assignee_user_id=v_actor AND a.status IN ('pending','in_progress')) THEN
   v_result:=v_result||jsonb_build_object('sender',v_row.sender,'recipient',v_row.recipient,'notes',v_row.notes,'created_by',v_row.created_by);
 END IF;
 RETURN v_result;
END;
$fn$;

CREATE FUNCTION public.list_file_references(p_search text DEFAULT NULL,p_active_only boolean DEFAULT true,
 p_limit integer DEFAULT 20,p_before_created_at timestamptz DEFAULT NULL,p_before_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE v_result jsonb; v_search text;
BEGIN
 PERFORM private.correspondence_require_access('correspondence.view');
 v_search:=NULLIF(btrim(p_search),'');
 IF char_length(v_search)>200 OR v_search ~ '[[:cntrl:]]' OR p_active_only IS NULL OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
 OR ((p_before_created_at IS NULL)<>(p_before_id IS NULL)) OR (p_before_created_at IS NOT NULL AND NOT isfinite(p_before_created_at)) THEN
 RAISE EXCEPTION 'Invalid file filter' USING ERRCODE='22023'; END IF;
 WITH page AS (SELECT f AS row_data,f.created_at,f.id FROM private.file_references f WHERE private.correspondence_can_read_file(f)
 AND (NOT p_active_only OR f.is_active) AND (v_search IS NULL OR strpos(lower(f.file_number),lower(v_search))>0 OR strpos(lower(f.title),lower(v_search))>0)
 AND (p_before_created_at IS NULL OR (f.created_at,f.id)<(p_before_created_at,p_before_id)) ORDER BY f.created_at DESC,f.id DESC LIMIT p_limit+1),
 shown AS (SELECT * FROM page ORDER BY created_at DESC,id DESC LIMIT p_limit)
 SELECT jsonb_build_object('items',COALESCE((SELECT jsonb_agg(private.correspondence_file_metadata(s.row_data) ORDER BY s.created_at DESC,s.id DESC) FROM shown s),'[]'::jsonb),
 'has_more',(SELECT count(*)>p_limit FROM page),'next_cursor',CASE WHEN (SELECT count(*)>p_limit FROM page) THEN (SELECT jsonb_build_object('created_at',created_at,'id',id) FROM shown ORDER BY created_at,id LIMIT 1) END) INTO v_result;
 RETURN v_result;
END;
$fn$;

-- Strict JSON allowlist and type check. No client-controlled actor, state or version.
CREATE FUNCTION private.correspondence_validate_payload(p_data jsonb,p_allowed text[]) RETURNS void
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $fn$
BEGIN
 IF p_data IS NULL OR jsonb_typeof(p_data)<>'object' OR octet_length(p_data::text)>16384 THEN
 RAISE EXCEPTION 'Invalid registration payload' USING ERRCODE='22023'; END IF;
 IF EXISTS (SELECT 1 FROM jsonb_each(p_data) e WHERE NOT(e.key=ANY(p_allowed)) OR jsonb_typeof(e.value) NOT IN ('string','null')) THEN
 RAISE EXCEPTION 'Unsupported registration field or type' USING ERRCODE='22023'; END IF;
END;
$fn$;
CREATE FUNCTION private.correspondence_input_text(p_data jsonb,p_key text,p_max integer,p_required boolean DEFAULT false) RETURNS text
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $fn$
DECLARE v text;
BEGIN
 v:=NULLIF(btrim(p_data->>p_key),'');
 IF (p_required AND v IS NULL) OR char_length(v)>p_max OR (v IS NOT NULL AND v !~ '[^[:space:]]')
 OR (p_key<>'notes' AND v ~ '[[:cntrl:]]') THEN
 RAISE EXCEPTION 'Invalid field: %',p_key USING ERRCODE='22023'; END IF;
 RETURN v;
END;
$fn$;
CREATE FUNCTION private.correspondence_input_date(p_data jsonb,p_key text,p_required boolean DEFAULT false) RETURNS date
LANGUAGE plpgsql STABLE SET search_path='' AS $fn$
DECLARE v text; d date;
BEGIN
 v:=private.correspondence_input_text(p_data,p_key,10,p_required);
 IF v IS NULL THEN RETURN NULL; END IF;
 IF v !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RAISE EXCEPTION 'Invalid date' USING ERRCODE='22023'; END IF;
 BEGIN d:=v::date; EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN RAISE EXCEPTION 'Invalid date' USING ERRCODE='22023'; END;
 RETURN d;
END;
$fn$;

-- Central creation transaction. Exclusive Foundation lock acquired BEFORE checks.
CREATE FUNCTION private.correspondence_create(p_operation text,p_request_id uuid,p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SET search_path='' AS $fn$
DECLARE v_actor uuid; v_id uuid; v_prior private.correspondence_creation_requests;
 v_letter private.correspondence; v_file private.file_references; v_file_id uuid;
 v_priority text; v_visibility text; v_version bigint; v_file_text text;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 v_actor:=private.correspondence_require_access('correspondence.create');
 IF p_operation IS NULL OR p_operation NOT IN ('file','incoming','outgoing') OR p_request_id IS NULL THEN
 RAISE EXCEPTION 'Invalid registration request' USING ERRCODE='22023'; END IF;
 IF private.has_role('administration') IS NOT TRUE AND (p_operation<>'outgoing' OR private.has_role('technical_officer') IS NOT TRUE) THEN
 RAISE EXCEPTION 'Registration access denied' USING ERRCODE='42501'; END IF;
 IF p_operation='file' THEN
 PERFORM private.correspondence_validate_payload(p_data,ARRAY['file_number','title']);
 ELSIF p_operation='incoming' THEN
 PERFORM private.correspondence_validate_payload(p_data,ARRAY['registration_number','reference_number','file_reference_id','subject','sender','recipient','letter_date','received_date','category','priority','visibility','notes']);
 ELSE
 PERFORM private.correspondence_validate_payload(p_data,ARRAY['reference_number','file_reference_id','subject','sender','recipient','letter_date','category','priority','visibility','notes']);
 END IF;
 SELECT * INTO v_prior FROM private.correspondence_creation_requests WHERE actor_user_id=v_actor AND request_id=p_request_id;
 IF FOUND THEN
   IF v_prior.operation<>p_operation OR v_prior.payload IS DISTINCT FROM p_data THEN
     RAISE EXCEPTION 'Request key already used' USING ERRCODE='22023'; END IF;
   IF p_operation='file' THEN
     SELECT f.version INTO v_version FROM private.file_references f WHERE f.id=v_prior.record_id AND private.correspondence_can_read_file(f);
   ELSE
     SELECT c.version INTO v_version FROM private.correspondence c WHERE c.id=v_prior.record_id AND private.correspondence_can_read(c);
   END IF;
   IF NOT FOUND THEN RAISE EXCEPTION 'Record not found' USING ERRCODE='P0002'; END IF;
   RETURN jsonb_build_object('status','unchanged','id',v_prior.record_id,'version',v_version,'replayed',true);
 END IF;
 IF p_operation='file' THEN
   INSERT INTO private.file_references(file_number,title,created_by)
   VALUES(private.correspondence_input_text(p_data,'file_number',200,true),private.correspondence_input_text(p_data,'title',500,true),v_actor)
   RETURNING id,version INTO v_id,v_version;
 ELSE
   v_file_text:=private.correspondence_input_text(p_data,'file_reference_id',36);
   IF v_file_text IS NOT NULL THEN
     IF v_file_text !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN RAISE EXCEPTION 'Invalid file reference' USING ERRCODE='22023'; END IF;
     v_file_id:=v_file_text::uuid;
     SELECT f.* INTO v_file FROM private.file_references f WHERE f.id=v_file_id AND f.is_active AND private.correspondence_can_read_file(f) FOR SHARE;
     IF NOT FOUND THEN RAISE EXCEPTION 'File reference not available' USING ERRCODE='P0002'; END IF;
   END IF;
   v_priority:=COALESCE(private.correspondence_input_text(p_data,'priority',20),'normal');
   v_visibility:=COALESCE(private.correspondence_input_text(p_data,'visibility',20),'restricted');
   IF v_priority NOT IN ('normal','urgent','critical') OR v_visibility NOT IN ('normal','restricted') THEN RAISE EXCEPTION 'Invalid priority or visibility' USING ERRCODE='22023'; END IF;
   INSERT INTO private.correspondence(direction,registration_number,reference_number,file_reference_id,subject,sender,recipient,letter_date,received_date,category,priority,visibility,status,notes,created_by)
   VALUES(p_operation,CASE WHEN p_operation='incoming' THEN private.correspondence_input_text(p_data,'registration_number',200,true) END,
    private.correspondence_input_text(p_data,'reference_number',200),v_file_id,
    private.correspondence_input_text(p_data,'subject',500,true),private.correspondence_input_text(p_data,'sender',500,true),private.correspondence_input_text(p_data,'recipient',500,true),
    private.correspondence_input_date(p_data,'letter_date'),CASE WHEN p_operation='incoming' THEN private.correspondence_input_date(p_data,'received_date',true) END,
    private.correspondence_input_text(p_data,'category',100),v_priority,v_visibility,CASE WHEN p_operation='incoming' THEN 'registered' ELSE 'draft' END,
    private.correspondence_input_text(p_data,'notes',4000),v_actor) RETURNING id,version INTO v_id,v_version;
 END IF;
 INSERT INTO private.correspondence_creation_requests(actor_user_id,request_id,operation,payload,record_id) VALUES(v_actor,p_request_id,p_operation,p_data,v_id);
 RETURN jsonb_build_object('status','created','id',v_id,'version',v_version,'replayed',false);
EXCEPTION WHEN unique_violation THEN
 -- Never return constraint names or conflicting record identifiers.
 RAISE EXCEPTION 'Registration could not be accepted: duplicate value' USING ERRCODE='23505';
END;
$fn$;
CREATE FUNCTION public.create_file_reference(p_request_id uuid,p_data jsonb) RETURNS jsonb
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
 SELECT private.correspondence_create('file',p_request_id,p_data);
$fn$;
CREATE FUNCTION public.register_incoming_correspondence(p_request_id uuid,p_data jsonb) RETURNS jsonb
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
 SELECT private.correspondence_create('incoming',p_request_id,p_data);
$fn$;
CREATE FUNCTION public.create_outgoing_correspondence(p_request_id uuid,p_data jsonb) RETURNS jsonb
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
 SELECT private.correspondence_create('outgoing',p_request_id,p_data);
$fn$;

-- Exact new function names only; no Foundation privilege changes.
DO $grants$
DECLARE f record; r text; v_public_count integer:=0; v_private_count integer:=0;
BEGIN
 FOR f IN SELECT p.oid,p.oid::regprocedure AS signature,p.prosecdef,p.proconfig,n.nspname,p.proowner
 FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
 WHERE (n.nspname='private' AND p.proname IN ('correspondence_require_access','correspondence_can_read','correspondence_can_read_file','correspondence_metadata','correspondence_file_metadata','correspondence_validate_payload','correspondence_input_text','correspondence_input_date','correspondence_create'))
 OR (n.nspname='public' AND p.proname IN ('list_correspondence','get_correspondence','list_file_references','create_file_reference','register_incoming_correspondence','create_outgoing_correspondence')) LOOP
   EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role',f.signature);
   IF f.nspname='public' THEN
     v_public_count:=v_public_count+1;
     EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated',f.signature);
   ELSE v_private_count:=v_private_count+1; END IF;
   IF f.prosecdef IS DISTINCT FROM (f.nspname='public') OR NOT COALESCE('search_path=""'=ANY(f.proconfig),false) OR pg_get_userbyid(f.proowner)<>'postgres' THEN RAISE EXCEPTION 'Unsafe function configuration: %',f.signature; END IF;
   FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
     IF has_function_privilege(r,f.oid,'EXECUTE') IS DISTINCT FROM (r='authenticated' AND f.nspname='public') THEN RAISE EXCEPTION 'Unexpected RPC privilege: % %',r,f.signature; END IF;
   END LOOP;
 END LOOP;
 IF v_public_count<>6 OR v_private_count<>9 THEN RAISE EXCEPTION 'Unexpected function count'; END IF;
END;
$grants$;
DO $verify$
DECLARE t text; r text; p text; o oid;
BEGIN
 FOREACH t IN ARRAY ARRAY['file_references','correspondence','correspondence_minutes','correspondence_assignments','correspondence_documents','correspondence_document_access','correspondence_dispatches','correspondence_relations','correspondence_status_history','correspondence_audit_log','correspondence_creation_requests'] LOOP
 o:=to_regclass('private.'||t);
 IF o IS NULL OR NOT EXISTS (SELECT 1 FROM pg_class WHERE oid=o AND relrowsecurity) OR EXISTS (SELECT 1 FROM pg_policy WHERE polrelid=o) THEN RAISE EXCEPTION 'Unsafe table: %',t; END IF;
 FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
 FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER','MAINTAIN'] LOOP
 IF has_table_privilege(r,o,p) THEN RAISE EXCEPTION 'Unexpected table grant: % % %',r,t,p; END IF;
 END LOOP;
 FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','REFERENCES'] LOOP
 IF has_any_column_privilege(r,o,p) THEN RAISE EXCEPTION 'Unexpected column grant: % % %',r,t,p; END IF;
 END LOOP;
 END LOOP;
 END LOOP;
 IF (SELECT count(*) FROM public.access_roles)<>8 OR (SELECT count(*) FROM public.access_permissions)<>56 OR (SELECT count(*) FROM public.role_permission_assignments)<>154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;
$verify$;
COMMIT;
-- No notification emission until workflow events are implemented.
-- Live session, access, retries and revocation tests remain mandatory.
