-- UPP ONE | Phase 2 | Module 2.1C
-- 2026-12-15 | Master Roadmap V2.0 | Smart Development Protocol V1.1
-- Additive migration. STAGING ONLY until release gates are satisfied.
-- No seed data, no public RPC, no changes to Foundation objects.
BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SET LOCAL search_path = '';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

-- 1. Fail closed if reviewed dependencies or baseline have changed.
DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN
    RAISE EXCEPTION 'Run as reviewed postgres migration owner';
  END IF;
  IF (SELECT count(*) FROM public.access_roles) <> 8
     OR (SELECT count(*) FROM public.access_permissions) <> 56
     OR (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN
    RAISE EXCEPTION 'Foundation RBAC baseline mismatch';
  END IF;
  IF (SELECT count(*) FROM public.access_permissions WHERE code IN (
    'correspondence.view','correspondence.create','correspondence.update',
    'correspondence.assign','correspondence.review','correspondence.approve',
    'correspondence.archive','correspondence.export')) <> 8 THEN
    RAISE EXCEPTION 'Required correspondence permissions missing';
  END IF;
  IF pg_catalog.to_regprocedure('private.is_authorized_session()') IS NULL
     OR pg_catalog.to_regprocedure('private.is_access_eligible()') IS NULL
     OR pg_catalog.to_regprocedure('private.has_permission(text)') IS NULL
     OR pg_catalog.to_regclass('public.staff_profiles') IS NULL
     OR pg_catalog.to_regclass('private.notifications') IS NULL THEN
    RAISE EXCEPTION 'Required Foundation dependencies missing';
  END IF;
END;
$preflight$;

-- 2. File reference catalogue. Reference numbers are unique ignoring case.
CREATE TABLE private.file_references (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  file_number text NOT NULL CHECK (char_length(file_number) BETWEEN 1 AND 200 AND file_number = btrim(file_number) AND file_number ~ '[^[:space:]]' AND file_number !~ '[[:cntrl:]]'),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 500 AND title ~ '[^[:space:]]'),
  is_active boolean NOT NULL DEFAULT true,
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0)
);
CREATE UNIQUE INDEX file_references_number_uidx ON private.file_references (lower(file_number));

-- 3. Master correspondence. Archive is independent of workflow status.
CREATE TABLE private.correspondence (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  direction text NOT NULL CHECK (direction IN ('incoming','outgoing')),
  registration_number text CHECK (char_length(registration_number) BETWEEN 1 AND 200 AND registration_number = btrim(registration_number) AND registration_number ~ '[^[:space:]]' AND registration_number !~ '[[:cntrl:]]'),
  reference_number text CHECK (char_length(reference_number) BETWEEN 1 AND 200 AND reference_number ~ '[^[:space:]]'),
  file_reference_id uuid REFERENCES private.file_references(id) ON DELETE RESTRICT,
  subject text NOT NULL CHECK (char_length(subject) BETWEEN 1 AND 500 AND subject ~ '[^[:space:]]'),
  sender text NOT NULL CHECK (char_length(sender) BETWEEN 1 AND 500 AND sender ~ '[^[:space:]]'),
  recipient text NOT NULL CHECK (char_length(recipient) BETWEEN 1 AND 500 AND recipient ~ '[^[:space:]]'),
  letter_date date CHECK (pg_catalog.isfinite(letter_date)),
  received_date date CHECK (pg_catalog.isfinite(received_date)),
  outgoing_date date CHECK (pg_catalog.isfinite(outgoing_date)),
  category text CHECK (char_length(category) BETWEEN 1 AND 100 AND category ~ '[^[:space:]]'),
  priority text NOT NULL DEFAULT 'normal' CHECK (priority IN ('normal','urgent','critical')),
  visibility text NOT NULL DEFAULT 'restricted' CHECK (visibility IN ('normal','restricted')),
  status text NOT NULL,
  notes text CHECK (char_length(notes) <= 4000),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  archived_at timestamptz,
  archived_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  archive_reason text CHECK (char_length(archive_reason) BETWEEN 1 AND 1000 AND archive_reason ~ '[^[:space:]]'),
  CHECK ((direction='incoming' AND status IN ('registered','awaiting_minutes','awaiting_action','in_progress','completed','cancelled')) OR
         (direction='outgoing' AND status IN ('draft','under_review','returned','awaiting_signature','signed','registered','sent','cancelled'))),
  CHECK ((direction='incoming' AND received_date IS NOT NULL AND outgoing_date IS NULL AND registration_number IS NOT NULL) OR
         (direction='outgoing' AND received_date IS NULL)),
  CHECK (direction <> 'outgoing' OR status NOT IN ('registered','sent') OR registration_number IS NOT NULL),
  CHECK (direction <> 'outgoing' OR status <> 'sent' OR outgoing_date IS NOT NULL),
  CHECK ((archived_at IS NULL AND archived_by IS NULL AND archive_reason IS NULL) OR
         (archived_at IS NOT NULL AND archived_by IS NOT NULL AND archive_reason IS NOT NULL AND status IN ('completed','sent','cancelled')))
);
CREATE UNIQUE INDEX correspondence_registration_uidx ON private.correspondence(lower(registration_number)) WHERE registration_number IS NOT NULL;
CREATE INDEX correspondence_direction_status_idx ON private.correspondence(direction,status,created_at DESC,id);
CREATE INDEX correspondence_file_idx ON private.correspondence(file_reference_id,created_at DESC);
CREATE INDEX correspondence_creator_idx ON private.correspondence(created_by);
CREATE INDEX correspondence_archive_idx ON private.correspondence(archived_at) WHERE archived_at IS NOT NULL;
CREATE INDEX correspondence_reference_idx ON private.correspondence(lower(reference_number));

-- 4. Minutes and PIC assignments. Composite FK prevents cross-letter minute linkage.
CREATE TABLE private.correspondence_minutes (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  instruction text NOT NULL CHECK (char_length(instruction) BETWEEN 1 AND 4000 AND instruction ~ '[^[:space:]]'),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  UNIQUE (correspondence_id,id)
);
CREATE INDEX correspondence_minutes_letter_idx ON private.correspondence_minutes(correspondence_id,created_at,id);
CREATE TABLE private.correspondence_assignments (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  minute_id uuid,
  assignee_user_id uuid NOT NULL REFERENCES public.staff_profiles(user_id) ON DELETE RESTRICT,
  assigned_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  instruction text NOT NULL CHECK (char_length(instruction) BETWEEN 1 AND 4000 AND instruction ~ '[^[:space:]]'),
  due_date date CHECK (pg_catalog.isfinite(due_date)),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','in_progress','completed','revoked')),
  resolution_notes text CHECK (char_length(resolution_notes) <= 4000),
  closed_at timestamptz,
  closed_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  FOREIGN KEY (correspondence_id,minute_id) REFERENCES private.correspondence_minutes(correspondence_id,id) ON DELETE RESTRICT,
  CHECK ((status IN ('pending','in_progress') AND closed_at IS NULL AND closed_by IS NULL) OR
         (status IN ('completed','revoked') AND closed_at IS NOT NULL AND closed_by IS NOT NULL)),
  CHECK (closed_at IS NULL OR closed_at >= created_at)
);
CREATE INDEX correspondence_assignments_letter_idx ON private.correspondence_assignments(correspondence_id,status);
CREATE INDEX correspondence_assignments_pic_idx ON private.correspondence_assignments(assignee_user_id,status,due_date);

-- 5. Document versions. Never expose URLs through general metadata RPCs.
-- URL validation here is only a basic storage constraint. Provider ACL,
-- tenant allowlist and link safety must be verified before document RPC release.
CREATE TABLE private.correspondence_documents (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  document_group_id uuid NOT NULL DEFAULT pg_catalog.gen_random_uuid(),
  document_version integer NOT NULL DEFAULT 1 CHECK (document_version > 0),
  document_kind text NOT NULL CHECK (document_kind IN ('original','attachment','signed_copy','reply','delivery_proof','other')),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 500 AND title ~ '[^[:space:]]'),
  provider text NOT NULL CHECK (provider IN ('google_drive','onedrive')),
  document_url text NOT NULL CHECK (char_length(document_url) <= 2048 AND document_url ~ '^https://[^[:space:][:cntrl:]]+$'),
  access_level text NOT NULL DEFAULT 'restricted' CHECK (access_level IN ('normal','restricted')),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  UNIQUE (correspondence_id,document_group_id,document_version),
  UNIQUE (correspondence_id,id)
);
CREATE INDEX correspondence_documents_letter_idx ON private.correspondence_documents(correspondence_id,created_at);
CREATE TABLE private.correspondence_document_access (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  document_id uuid NOT NULL REFERENCES private.correspondence_documents(id) ON DELETE RESTRICT,
  user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  granted_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  granted_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  revoked_by uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  revoked_at timestamptz,
  CHECK ((revoked_by IS NULL) = (revoked_at IS NULL)),
  CHECK (revoked_at IS NULL OR revoked_at >= granted_at)
);
CREATE UNIQUE INDEX correspondence_document_access_active_uidx ON private.correspondence_document_access(document_id,user_id) WHERE revoked_at IS NULL;
CREATE INDEX correspondence_document_access_user_idx ON private.correspondence_document_access(user_id,document_id);

-- 6. Dispatch and letter relationships.
CREATE TABLE private.correspondence_dispatches (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  method text NOT NULL CHECK (method IN ('hand_delivery','post','courier','email','other')),
  destination text NOT NULL CHECK (char_length(destination) BETWEEN 1 AND 500 AND destination ~ '[^[:space:]]'),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','sent','delivered','failed','cancelled')),
  tracking_reference text CHECK (char_length(tracking_reference) <= 200),
  dispatched_at timestamptz,
  delivered_at timestamptz,
  proof_document_id uuid,
  notes text CHECK (char_length(notes) <= 4000),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
  FOREIGN KEY (correspondence_id,proof_document_id) REFERENCES private.correspondence_documents(correspondence_id,id) ON DELETE RESTRICT,
  CHECK (status NOT IN ('sent','delivered') OR dispatched_at IS NOT NULL),
  CHECK ((status='delivered') = (delivered_at IS NOT NULL)),
  CHECK (delivered_at IS NULL OR delivered_at >= dispatched_at)
);
CREATE INDEX correspondence_dispatches_letter_idx ON private.correspondence_dispatches(correspondence_id,status);
CREATE TABLE private.correspondence_relations (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  related_correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  relation_kind text NOT NULL CHECK (relation_kind IN ('reply_to','related_to','follow_up_to')),
  created_by uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CHECK (correspondence_id <> related_correspondence_id),
  UNIQUE (correspondence_id,related_correspondence_id,relation_kind)
);
CREATE INDEX correspondence_relations_reverse_idx ON private.correspondence_relations(related_correspondence_id);

-- 7. Append-only status history and domain audit.
CREATE TABLE private.correspondence_status_history (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  correspondence_id uuid NOT NULL REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  old_status text,
  new_status text NOT NULL,
  record_version bigint NOT NULL CHECK (record_version > 0),
  actor_user_id uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CHECK (old_status IS DISTINCT FROM new_status),
  UNIQUE (correspondence_id,record_version)
);
CREATE INDEX correspondence_status_history_letter_idx ON private.correspondence_status_history(correspondence_id,created_at,id);
CREATE TABLE private.correspondence_audit_log (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  entity_table text NOT NULL CHECK (entity_table IN ('file_references','correspondence','correspondence_minutes','correspondence_assignments','correspondence_documents','correspondence_document_access','correspondence_dispatches','correspondence_relations')),
  entity_id uuid NOT NULL,
  correspondence_id uuid REFERENCES private.correspondence(id) ON DELETE RESTRICT,
  operation text NOT NULL CHECK (operation IN ('INSERT','UPDATE')),
  actor_user_id uuid REFERENCES public.user_access_profiles(user_id) ON DELETE RESTRICT,
  database_session_user text NOT NULL,
  old_data jsonb,
  new_data jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  CHECK ((operation='INSERT' AND old_data IS NULL) OR (operation='UPDATE' AND old_data IS NOT NULL))
);
CREATE INDEX correspondence_audit_entity_idx ON private.correspondence_audit_log(entity_table,entity_id,created_at);
CREATE INDEX correspondence_audit_letter_idx ON private.correspondence_audit_log(correspondence_id,created_at);

-- 8. Internal integrity triggers. No direct client EXECUTE.
CREATE FUNCTION private.correspondence_set_version() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF NEW.id IS DISTINCT FROM OLD.id OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'Immutable record identity' USING ERRCODE='22023';
  END IF;
  NEW.version := OLD.version + 1;
  NEW.updated_at := greatest(pg_catalog.clock_timestamp(), OLD.updated_at + interval '1 microsecond');
  RETURN NEW;
END;
$fn$;
CREATE FUNCTION private.correspondence_prevent_mutation() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  RAISE EXCEPTION 'Protected correspondence record: % forbidden', TG_OP USING ERRCODE='42501';
END;
$fn$;
CREATE FUNCTION private.correspondence_record_status() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF TG_OP='INSERT' THEN
    INSERT INTO private.correspondence_status_history(correspondence_id,new_status,record_version,actor_user_id)
    VALUES(NEW.id,NEW.status,NEW.version,auth.uid());
  ELSIF OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO private.correspondence_status_history(correspondence_id,old_status,new_status,record_version,actor_user_id)
    VALUES(NEW.id,OLD.status,NEW.status,NEW.version,auth.uid());
  END IF;
  RETURN NEW;
END;
$fn$;
CREATE FUNCTION private.correspondence_record_audit() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
DECLARE
  v_old jsonb;
  v_new jsonb := pg_catalog.to_jsonb(NEW);
  v_letter uuid;
BEGIN
  IF TG_OP='UPDATE' THEN v_old := pg_catalog.to_jsonb(OLD); END IF;
  IF TG_TABLE_NAME='correspondence' THEN
    v_letter := NEW.id;
  ELSIF TG_TABLE_NAME='correspondence_document_access' THEN
    SELECT d.correspondence_id INTO STRICT v_letter FROM private.correspondence_documents d WHERE d.id=NEW.document_id;
  ELSIF TG_TABLE_NAME <> 'file_references' THEN
    v_letter := (v_new->>'correspondence_id')::uuid;
  END IF;
  -- Store metadata snapshots but do not duplicate document URLs in audit.
  INSERT INTO private.correspondence_audit_log(entity_table,entity_id,correspondence_id,operation,actor_user_id,database_session_user,old_data,new_data)
  VALUES(TG_TABLE_NAME,NEW.id,v_letter,TG_OP,auth.uid(),session_user,v_old-'document_url',v_new-'document_url');
  RETURN NEW;
END;
$fn$;
CREATE FUNCTION private.correspondence_validate_dispatch() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.correspondence c WHERE c.id=NEW.correspondence_id AND c.direction='outgoing') THEN
    RAISE EXCEPTION 'Dispatch requires outgoing correspondence' USING ERRCODE='23514';
  END IF;
  RETURN NEW;
END;
$fn$;
CREATE FUNCTION private.correspondence_protect_identity() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $fn$
DECLARE v_old jsonb := pg_catalog.to_jsonb(OLD); v_new jsonb := pg_catalog.to_jsonb(NEW); v_key text;
BEGIN
  FOREACH v_key IN ARRAY TG_ARGV LOOP
    IF v_old->v_key IS DISTINCT FROM v_new->v_key THEN
      RAISE EXCEPTION 'Immutable field: %', v_key USING ERRCODE='22023';
    END IF;
  END LOOP;
  RETURN NEW;
END;
$fn$;

CREATE TRIGGER correspondence_status_event AFTER INSERT OR UPDATE ON private.correspondence FOR EACH ROW EXECUTE FUNCTION private.correspondence_record_status();
CREATE TRIGGER correspondence_dispatch_direction BEFORE INSERT OR UPDATE ON private.correspondence_dispatches FOR EACH ROW EXECUTE FUNCTION private.correspondence_validate_dispatch();
CREATE TRIGGER correspondence_identity BEFORE UPDATE ON private.correspondence FOR EACH ROW EXECUTE FUNCTION private.correspondence_protect_identity('direction','created_by');
CREATE TRIGGER correspondence_file_identity BEFORE UPDATE ON private.file_references FOR EACH ROW EXECUTE FUNCTION private.correspondence_protect_identity('created_by');
CREATE TRIGGER correspondence_assignment_identity BEFORE UPDATE ON private.correspondence_assignments FOR EACH ROW EXECUTE FUNCTION private.correspondence_protect_identity('correspondence_id','minute_id','assignee_user_id','assigned_by');
CREATE TRIGGER correspondence_dispatch_identity BEFORE UPDATE ON private.correspondence_dispatches FOR EACH ROW EXECUTE FUNCTION private.correspondence_protect_identity('correspondence_id','created_by');
CREATE TRIGGER correspondence_document_grant_identity BEFORE UPDATE ON private.correspondence_document_access FOR EACH ROW EXECUTE FUNCTION private.correspondence_protect_identity('id','document_id','user_id','granted_by','granted_at');

-- 9. Apply triggers and deny direct access, including service_role grants.
DO $hardening$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['file_references','correspondence','correspondence_minutes','correspondence_assignments','correspondence_documents','correspondence_document_access','correspondence_dispatches','correspondence_relations','correspondence_status_history','correspondence_audit_log'] LOOP
    EXECUTE format('ALTER TABLE private.%I ENABLE ROW LEVEL SECURITY',t);
    EXECUTE format('REVOKE ALL ON TABLE private.%I FROM PUBLIC, anon, authenticated, service_role',t);
    EXECUTE format('CREATE TRIGGER deny_delete BEFORE DELETE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.correspondence_prevent_mutation()',t);
    EXECUTE format('CREATE TRIGGER deny_truncate BEFORE TRUNCATE ON private.%I FOR EACH STATEMENT EXECUTE FUNCTION private.correspondence_prevent_mutation()',t);
    IF t IN ('correspondence_minutes','correspondence_documents','correspondence_relations','correspondence_status_history','correspondence_audit_log') THEN
      EXECUTE format('CREATE TRIGGER deny_update BEFORE UPDATE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.correspondence_prevent_mutation()',t);
    END IF;
    IF t IN ('file_references','correspondence','correspondence_assignments','correspondence_dispatches') THEN
      EXECUTE format('CREATE TRIGGER set_version BEFORE UPDATE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.correspondence_set_version()',t);
    END IF;
    IF t NOT IN ('correspondence_status_history','correspondence_audit_log') THEN
      EXECUTE format('CREATE TRIGGER record_audit AFTER INSERT OR UPDATE ON private.%I FOR EACH ROW EXECUTE FUNCTION private.correspondence_record_audit()',t);
    END IF;
  END LOOP;
END;
$hardening$;
REVOKE ALL ON FUNCTION private.correspondence_set_version(), private.correspondence_prevent_mutation(), private.correspondence_record_status(), private.correspondence_record_audit(), private.correspondence_validate_dispatch(), private.correspondence_protect_identity() FROM PUBLIC, anon, authenticated, service_role;

-- 10. Transactional postconditions. Fail before commit on any violation.
DO $verify$
DECLARE t text; r text; p text; v_oid oid; f record;
BEGIN
  FOREACH t IN ARRAY ARRAY['file_references','correspondence','correspondence_minutes','correspondence_assignments','correspondence_documents','correspondence_document_access','correspondence_dispatches','correspondence_relations','correspondence_status_history','correspondence_audit_log'] LOOP
    v_oid := pg_catalog.to_regclass('private.'||t);
    IF v_oid IS NULL OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE oid=v_oid AND relrowsecurity) THEN
      RAISE EXCEPTION 'Missing table or RLS: %',t;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_policy WHERE polrelid=v_oid) THEN
      RAISE EXCEPTION 'Unexpected client policy: %',t;
    END IF;
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
        IF pg_catalog.has_table_privilege(r,v_oid,p) THEN
          RAISE EXCEPTION 'Unexpected table privilege: % % %',r,t,p;
        END IF;
      END LOOP;
      FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','REFERENCES'] LOOP
        IF pg_catalog.has_any_column_privilege(r,v_oid,p) THEN
          RAISE EXCEPTION 'Unexpected column privilege: % % %',r,t,p;
        END IF;
      END LOOP;
    END LOOP;
  END LOOP;
  FOR f IN SELECT p.oid,p.proname FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='private' AND p.proname IN ('correspondence_set_version','correspondence_prevent_mutation','correspondence_record_status','correspondence_record_audit','correspondence_validate_dispatch','correspondence_protect_identity') LOOP
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      IF pg_catalog.has_function_privilege(r,f.oid,'EXECUTE') THEN RAISE EXCEPTION 'Unexpected function privilege: % %',r,f.proname; END IF;
    END LOOP;
  END LOOP;
  IF (SELECT count(*) FROM public.access_roles)<>8 OR (SELECT count(*) FROM public.access_permissions)<>56 OR (SELECT count(*) FROM public.role_permission_assignments)<>154 THEN
    RAISE EXCEPTION 'Foundation baseline changed';
  END IF;
END;
$verify$;
COMMIT;

-- End migration. Future secure RPCs must enforce live session, eligibility,
-- exact permission, record scope, workflow transitions, actor identity,
-- expected version and shared account advisory lock before writes.
-- No public endpoint or notification emission is enabled by this migration.
