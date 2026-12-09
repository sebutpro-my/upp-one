BEGIN;

-- Only the registration form is enabled. Other modules require explicit schemas.
CREATE TABLE private.form_drafts (
  owner_user_id uuid NOT NULL REFERENCES public.user_access_profiles(user_id) ON DELETE CASCADE,
  draft_kind text NOT NULL CHECK (draft_kind = 'staff_registration'),
  revision uuid NOT NULL,
  payload jsonb NOT NULL CHECK (jsonb_typeof(payload) = 'object' AND octet_length(payload::text) <= 4096),
  updated_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL CHECK (expires_at > updated_at),
  PRIMARY KEY (owner_user_id, draft_kind)
);
ALTER TABLE private.form_drafts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE private.form_drafts FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.manage_form_draft(
  p_action text, p_kind text, p_revision uuid, p_payload jsonb
) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_owner uuid;
  v_existing private.form_drafts%ROWTYPE;
  v_exists boolean;
  v_now timestamptz;
  v_revision uuid;
  v_key text;
  v_value jsonb;
  v_limit integer;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
  v_owner := auth.uid();
  IF v_owner IS NULL OR private.is_authorized_session() IS NOT TRUE
     OR private.is_access_eligible() IS NOT TRUE
     OR private.has_permission('accounts.view') IS NOT TRUE
     OR private.has_permission('accounts.manage') IS NOT TRUE
     OR private.has_permission('accounts.create') IS NOT TRUE THEN
    RAISE EXCEPTION 'Draft access denied' USING ERRCODE = '42501';
  END IF;
  IF p_kind IS DISTINCT FROM 'staff_registration' OR p_action IS NULL
     OR p_action NOT IN ('load', 'save', 'delete') THEN
    RAISE EXCEPTION 'Invalid draft operation' USING ERRCODE = '22023';
  END IF;
  IF (p_action = 'load' AND (p_revision IS NOT NULL OR p_payload IS NOT NULL))
     OR (p_action = 'delete' AND (p_revision IS NULL OR p_payload IS NOT NULL)) THEN
    RAISE EXCEPTION 'Invalid draft parameters' USING ERRCODE = '22023';
  END IF;
  v_now := pg_catalog.clock_timestamp();
  DELETE FROM private.form_drafts
    WHERE owner_user_id = v_owner AND draft_kind = p_kind AND expires_at <= v_now;
  SELECT * INTO v_existing FROM private.form_drafts
    WHERE owner_user_id = v_owner AND draft_kind = p_kind FOR UPDATE;
  v_exists := FOUND;
  IF p_action = 'load' THEN
    IF NOT v_exists THEN RETURN jsonb_build_object('status','empty'); END IF;
    RETURN jsonb_build_object('status','found','revision',v_existing.revision,
      'payload',v_existing.payload,'updated_at',v_existing.updated_at,'expires_at',v_existing.expires_at);
  END IF;
  -- Compare-and-swap prevents another tab from silently overwriting a draft.
  IF (v_exists AND p_revision IS DISTINCT FROM v_existing.revision)
     OR (NOT v_exists AND p_revision IS NOT NULL) THEN
    RETURN jsonb_build_object('status','conflict');
  END IF;
  IF p_action = 'delete' THEN
    DELETE FROM private.form_drafts WHERE owner_user_id = v_owner AND draft_kind = p_kind;
    RETURN jsonb_build_object('status','deleted');
  END IF;
  IF p_payload IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
     OR octet_length(p_payload::text) > 4096 THEN
    RAISE EXCEPTION 'Invalid draft payload' USING ERRCODE = '22023';
  END IF;
  FOR v_key, v_value IN SELECT key, value FROM jsonb_each(p_payload) LOOP
    v_limit := CASE v_key WHEN 'full_name' THEN 200 WHEN 'display_name' THEN 100
      WHEN 'login_email' THEN 254 WHEN 'official_email' THEN 254
      WHEN 'phone_number' THEN 30 WHEN 'position_grade' THEN 30
      WHEN 'position_code' THEN 30 WHEN 'role_code' THEN 30 ELSE NULL END;
    IF v_limit IS NULL OR jsonb_typeof(v_value) NOT IN ('string','null')
       OR char_length(v_value #>> '{}') > v_limit THEN
      RAISE EXCEPTION 'Invalid draft field' USING ERRCODE = '22023';
    END IF;
    IF v_key = 'role_code' AND jsonb_typeof(v_value) = 'string'
       AND (v_value #>> '{}') NOT IN ('management','technical_officer','administration','finance','operational_support','viewer') THEN
      RAISE EXCEPTION 'Invalid draft role' USING ERRCODE = '22023';
    END IF;
    IF v_key = 'position_code' AND jsonb_typeof(v_value) = 'string'
       AND NOT EXISTS (SELECT 1 FROM public.organization_positions WHERE code = (v_value #>> '{}') AND is_active) THEN
      RAISE EXCEPTION 'Invalid draft position' USING ERRCODE = '22023';
    END IF;
  END LOOP;
  v_revision := pg_catalog.gen_random_uuid();
  INSERT INTO private.form_drafts(owner_user_id,draft_kind,revision,payload,updated_at,expires_at)
    VALUES(v_owner,p_kind,v_revision,p_payload,v_now,v_now + interval '24 hours')
    ON CONFLICT(owner_user_id,draft_kind) DO UPDATE SET revision=EXCLUDED.revision,
      payload=EXCLUDED.payload,updated_at=EXCLUDED.updated_at,expires_at=EXCLUDED.expires_at;
  RETURN jsonb_build_object('status','saved','revision',v_revision,'expires_at',v_now + interval '24 hours');
END;
$function$;
REVOKE ALL ON FUNCTION public.manage_form_draft(text,text,uuid,jsonb) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.manage_form_draft(text,text,uuid,jsonb) TO authenticated;
COMMIT;
