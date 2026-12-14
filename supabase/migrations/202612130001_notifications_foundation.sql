BEGIN;

-- Module 1.14B-1: private storage only; no client RPC or event producer yet.
DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN
    RAISE EXCEPTION 'Run as postgres';
  END IF;
  IF to_regclass('private.notifications') IS NOT NULL THEN
    RAISE EXCEPTION 'Notifications already exists; inspect before proceeding';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.access_permissions WHERE code = 'dashboard.view') THEN
    RAISE EXCEPTION 'Required dashboard permission missing';
  END IF;
END;
$preflight$;

CREATE TABLE private.notifications (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  recipient_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE CASCADE,
  actor_user_id uuid REFERENCES public.user_access_profiles(user_id) ON DELETE SET NULL,
  category text NOT NULL CHECK (category IN ('correspondence','delivery','work_order','eft','task','project','finance','approval','emergency','system')),
  event_code text NOT NULL CHECK (event_code ~ '^[a-z][a-z0-9_]{0,79}$'),
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 160 AND title ~ '[^[:space:]]' AND title !~ '[[:cntrl:]]'),
  message text NOT NULL CHECK (char_length(message) BETWEEN 1 AND 1000 AND message ~ '[^[:space:]]'),
  priority text NOT NULL DEFAULT 'normal' CHECK (priority IN ('low','normal','high','critical')),
  source_module text CHECK (source_module IN ('correspondence','documents','tasks','projects','finance','activities','reports','accounts','settings','audit')),
  source_record_id uuid,
  deduplication_key text NOT NULL CHECK (char_length(deduplication_key) BETWEEN 1 AND 200 AND deduplication_key ~ '[^[:space:]]' AND deduplication_key !~ '[[:cntrl:]]'),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp() CHECK (pg_catalog.isfinite(created_at)),
  read_at timestamptz,
  CONSTRAINT notifications_source_pair CHECK ((source_module IS NULL) = (source_record_id IS NULL)),
  CONSTRAINT notifications_read_time CHECK (read_at IS NULL OR (pg_catalog.isfinite(read_at) AND read_at >= created_at)),
  CONSTRAINT notifications_recipient_event_unique UNIQUE (recipient_user_id, deduplication_key)
);

CREATE INDEX notifications_recipient_created_idx ON private.notifications (recipient_user_id, created_at DESC, id DESC);
CREATE INDEX notifications_recipient_unread_idx ON private.notifications (recipient_user_id, created_at DESC, id DESC) WHERE read_at IS NULL;
CREATE INDEX notifications_actor_idx ON private.notifications (actor_user_id) WHERE actor_user_id IS NOT NULL;

ALTER TABLE private.notifications ENABLE ROW LEVEL SECURITY;
-- No policies: default deny. Owner-only access for future explicitly guarded RPCs.
REVOKE ALL ON TABLE private.notifications FROM PUBLIC, anon, authenticated, service_role;

DO $validate$
DECLARE
  v_role text;
  v_privilege text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE oid = 'private.notifications'::regclass AND relrowsecurity AND pg_catalog.pg_get_userbyid(relowner) = 'postgres') THEN
    RAISE EXCEPTION 'Invalid table owner or RLS';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_policies WHERE schemaname = 'private' AND tablename = 'notifications') THEN
    RAISE EXCEPTION 'Unexpected RLS policy';
  END IF;
  FOREACH v_role IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    FOREACH v_privilege IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
      IF pg_catalog.has_table_privilege(v_role, 'private.notifications', v_privilege) THEN
        RAISE EXCEPTION 'Unexpected privilege: % %', v_role, v_privilege;
      END IF;
    END LOOP;
    IF pg_catalog.has_any_column_privilege(v_role, 'private.notifications', 'SELECT, INSERT, UPDATE, REFERENCES') THEN
      RAISE EXCEPTION 'Unexpected column privilege: %', v_role;
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_class c CROSS JOIN LATERAL pg_catalog.aclexplode(coalesce(c.relacl, pg_catalog.acldefault('r',c.relowner))) a WHERE c.oid = 'private.notifications'::regclass AND a.grantee = 0) THEN
    RAISE EXCEPTION 'Unexpected PUBLIC grant';
  END IF;
  IF EXISTS (SELECT 1 FROM private.notifications) THEN
    RAISE EXCEPTION 'Expected empty table';
  END IF;
END;
$validate$;
COMMIT;
