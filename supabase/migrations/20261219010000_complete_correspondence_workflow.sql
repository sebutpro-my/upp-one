-- UPP ONE | 3.5D-1D-2 | Backend workflow completion
-- New write RPCs are disabled at the database layer.
-- Run as the trusted migration owner. No operational data is inserted.
BEGIN;

CREATE FUNCTION private.correspondence_outgoing_workflow_enabled()
RETURNS boolean
LANGUAGE sql IMMUTABLE SECURITY INVOKER SET search_path TO ''
AS $$ SELECT false $$;
REVOKE ALL ON FUNCTION private.correspondence_outgoing_workflow_enabled() FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.sign_correspondence(
    p_id uuid, p_expected_version bigint, p_instruction text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $$
DECLARE c private.correspondence; v bigint; actor uuid;
BEGIN
    actor := private.correspondence_require_access('correspondence.approve');
    IF NOT (private.has_role('unit_head') IS TRUE OR private.has_role('management') IS TRUE) THEN
        RAISE EXCEPTION 'Signature confirmation denied' USING ERRCODE = '42501';
    END IF;
    IF private.correspondence_outgoing_workflow_enabled() IS NOT TRUE THEN
        RAISE EXCEPTION 'Outgoing workflow disabled' USING ERRCODE = '42501';
    END IF;
    c := private.correspondence_workflow_lock(p_id, 'correspondence.approve');
    IF p_expected_version IS NULL OR p_expected_version < 1 THEN
        RAISE EXCEPTION 'Invalid version' USING ERRCODE = '22023';
    END IF;
    IF c.version <> p_expected_version THEN
        RETURN private.correspondence_workflow_result('conflict', c.id, c.version);
    END IF;
    IF c.direction <> 'outgoing' OR c.status <> 'awaiting_signature'
       OR p_instruction IS NULL OR char_length(p_instruction) > 4000
       OR p_instruction !~ '[^[:space:]]' THEN
        RAISE EXCEPTION 'Invalid signature confirmation' USING ERRCODE = '22023';
    END IF;
    INSERT INTO private.correspondence_minutes(correspondence_id, instruction, created_by)
    VALUES(c.id, p_instruction, actor);
    UPDATE private.correspondence SET status = 'signed' WHERE id = c.id RETURNING version INTO v;
    PERFORM private.correspondence_workflow_notify(c.created_by,c.id,'signed',c.id::text||':signed:'||v::text);
    RETURN private.correspondence_workflow_result('updated', c.id, v);
END;
$$;

CREATE FUNCTION public.register_signed_correspondence(
    p_id uuid, p_expected_version bigint, p_registration_number text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $$
DECLARE c private.correspondence; v bigint; number_text text;
BEGIN
    PERFORM private.correspondence_require_access('correspondence.update');
    IF private.has_role('administration') IS NOT TRUE THEN
        RAISE EXCEPTION 'Registration denied' USING ERRCODE = '42501';
    END IF;
    IF private.correspondence_outgoing_workflow_enabled() IS NOT TRUE THEN
        RAISE EXCEPTION 'Outgoing workflow disabled' USING ERRCODE = '42501';
    END IF;
    c := private.correspondence_workflow_lock(p_id, 'correspondence.update');
    IF p_expected_version IS NULL OR p_expected_version < 1 THEN
        RAISE EXCEPTION 'Invalid version' USING ERRCODE = '22023';
    END IF;
    IF c.version <> p_expected_version THEN
        RETURN private.correspondence_workflow_result('conflict', c.id, c.version);
    END IF;
    IF c.direction <> 'outgoing' OR c.status <> 'signed' OR c.registration_number IS NOT NULL THEN
        RAISE EXCEPTION 'Invalid registration transition' USING ERRCODE = '22023';
    END IF;
    number_text := private.correspondence_input_text(jsonb_build_object('registration_number',p_registration_number),'registration_number',200,true);
    UPDATE private.correspondence SET registration_number = number_text, status = 'registered'
    WHERE id = c.id RETURNING version INTO v;
    PERFORM private.correspondence_workflow_notify(c.created_by,c.id,'registered',c.id::text||':registered:'||v::text);
    RETURN private.correspondence_workflow_result('updated', c.id, v);
EXCEPTION WHEN unique_violation THEN
    RAISE EXCEPTION 'Registration could not be accepted: duplicate value' USING ERRCODE = '23505';
END;
$$;

CREATE FUNCTION public.dispatch_correspondence(
    p_id uuid, p_expected_version bigint, p_method text,
    p_destination text, p_dispatched_at timestamptz,
    p_tracking_reference text DEFAULT NULL,
    p_proof_document_id uuid DEFAULT NULL,
    p_notes text DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $$
DECLARE c private.correspondence; v bigint; actor uuid;
    destination_text text; tracking_text text; notes_text text;
    proof private.correspondence_documents;
BEGIN
    actor := private.correspondence_require_access('correspondence.update');
    IF NOT (private.has_role('administration') IS TRUE OR private.has_role('operational_support') IS TRUE) THEN
        RAISE EXCEPTION 'Dispatch denied' USING ERRCODE = '42501';
    END IF;
    IF private.correspondence_outgoing_workflow_enabled() IS NOT TRUE THEN
        RAISE EXCEPTION 'Outgoing workflow disabled' USING ERRCODE = '42501';
    END IF;
    c := private.correspondence_workflow_lock(p_id, 'correspondence.update');
    IF p_expected_version IS NULL OR p_expected_version < 1 THEN
        RAISE EXCEPTION 'Invalid version' USING ERRCODE = '22023';
    END IF;
    IF c.version <> p_expected_version THEN
        RETURN private.correspondence_workflow_result('conflict', c.id, c.version);
    END IF;
    IF c.direction <> 'outgoing' OR c.status <> 'registered' OR c.registration_number IS NULL
       OR p_method IS NULL OR p_method NOT IN ('hand_delivery','post','courier','email','other')
       OR p_dispatched_at IS NULL OR NOT isfinite(p_dispatched_at)
       OR p_dispatched_at > clock_timestamp() THEN
        RAISE EXCEPTION 'Invalid dispatch' USING ERRCODE = '22023';
    END IF;
    destination_text := private.correspondence_input_text(jsonb_build_object('destination',p_destination),'destination',500,true);
    tracking_text := private.correspondence_input_text(jsonb_build_object('tracking_reference',p_tracking_reference),'tracking_reference',200);
    notes_text := private.correspondence_input_text(jsonb_build_object('notes',p_notes),'notes',4000);
    IF p_proof_document_id IS NOT NULL THEN
        SELECT d.* INTO proof FROM private.correspondence_documents d
        WHERE d.id = p_proof_document_id AND d.correspondence_id = c.id;
        IF NOT FOUND THEN RAISE EXCEPTION 'Proof unavailable' USING ERRCODE = 'P0002'; END IF;
        IF private.correspondence_document_can_read(proof,c) IS NOT TRUE
           OR public.authorize_correspondence_document_access(c.id,proof.id,'preview') IS NOT TRUE THEN
            RAISE EXCEPTION 'Proof unavailable' USING ERRCODE = 'P0002';
        END IF;
    END IF;
    INSERT INTO private.correspondence_dispatches(correspondence_id,method,destination,status,tracking_reference,dispatched_at,proof_document_id,notes,created_by)
    VALUES(c.id,p_method,destination_text,'sent',tracking_text,p_dispatched_at,p_proof_document_id,notes_text,actor);
    UPDATE private.correspondence SET status = 'sent', outgoing_date = (p_dispatched_at AT TIME ZONE 'Asia/Kuala_Lumpur')::date
    WHERE id = c.id RETURNING version INTO v;
    PERFORM private.correspondence_workflow_notify(c.created_by,c.id,'sent',c.id::text||':sent:'||v::text);
    RETURN private.correspondence_workflow_result('updated',c.id,v);
END;
$$;

CREATE FUNCTION public.list_correspondence_status_history(
    p_id uuid, p_limit integer DEFAULT 20,
    p_before_created_at timestamptz DEFAULT NULL, p_before_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $$
DECLARE c private.correspondence; privileged boolean; output jsonb;
BEGIN
    PERFORM private.correspondence_require_access('correspondence.view');
    IF p_id IS NULL OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
       OR ((p_before_created_at IS NULL) <> (p_before_id IS NULL))
       OR (p_before_created_at IS NOT NULL AND NOT isfinite(p_before_created_at)) THEN
        RAISE EXCEPTION 'Invalid history filter' USING ERRCODE = '22023';
    END IF;
    SELECT x.* INTO c FROM private.correspondence x WHERE x.id = p_id AND private.correspondence_can_read(x);
    IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE = 'P0002'; END IF;
    privileged := (private.has_role('unit_head') IS TRUE OR private.has_role('management') IS TRUE)
        AND private.has_permission('correspondence.review') IS TRUE;
    WITH page AS (
        SELECT h.id,h.old_status,h.new_status,h.record_version,h.actor_user_id,h.created_at
        FROM private.correspondence_status_history h
        WHERE h.correspondence_id = c.id
          AND (p_before_created_at IS NULL OR (h.created_at,h.id) < (p_before_created_at,p_before_id))
        ORDER BY h.created_at DESC,h.id DESC LIMIT p_limit+1
    ), shown AS (SELECT * FROM page ORDER BY created_at DESC,id DESC LIMIT p_limit)
    SELECT jsonb_build_object(
        'items', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',s.id,'old_status',s.old_status,'new_status',s.new_status,'record_version',s.record_version,'created_at',s.created_at) || CASE WHEN privileged THEN jsonb_build_object('actor_user_id',s.actor_user_id) ELSE '{}'::jsonb END ORDER BY s.created_at DESC,s.id DESC) FROM shown s),'[]'::jsonb),
        'has_more',(SELECT count(*) > p_limit FROM page),
        'next_cursor',CASE WHEN (SELECT count(*) > p_limit FROM page) THEN (SELECT jsonb_build_object('created_at',created_at,'id',id) FROM shown ORDER BY created_at,id LIMIT 1) END
    ) INTO output;
    RETURN output;
END;
$$;

CREATE FUNCTION public.list_correspondence_audit_history(
    p_id uuid, p_limit integer DEFAULT 20,
    p_before_created_at timestamptz DEFAULT NULL, p_before_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $$
DECLARE c private.correspondence; output jsonb;
BEGIN
    PERFORM private.correspondence_require_access('correspondence.review');
    IF NOT (private.has_role('unit_head') IS TRUE OR private.has_role('management') IS TRUE) THEN
        RAISE EXCEPTION 'Audit access denied' USING ERRCODE = '42501';
    END IF;
    IF p_id IS NULL OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
       OR ((p_before_created_at IS NULL) <> (p_before_id IS NULL))
       OR (p_before_created_at IS NOT NULL AND NOT isfinite(p_before_created_at)) THEN
        RAISE EXCEPTION 'Invalid audit filter' USING ERRCODE = '22023';
    END IF;
    SELECT x.* INTO c FROM private.correspondence x WHERE x.id = p_id AND private.correspondence_can_read(x);
    IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE = 'P0002'; END IF;
    WITH page AS (
        SELECT h.id,h.entity_table,h.operation,h.actor_user_id,h.created_at
        FROM private.correspondence_audit_log h
        WHERE h.correspondence_id = c.id
          AND h.entity_table IN ('correspondence','correspondence_minutes','correspondence_assignments','correspondence_dispatches')
          AND (p_before_created_at IS NULL OR (h.created_at,h.id) < (p_before_created_at,p_before_id))
        ORDER BY h.created_at DESC,h.id DESC LIMIT p_limit+1
    ), shown AS (SELECT * FROM page ORDER BY created_at DESC,id DESC LIMIT p_limit)
    SELECT jsonb_build_object(
        'items', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',s.id,'entity_table',s.entity_table,'operation',s.operation,'actor_user_id',s.actor_user_id,'created_at',s.created_at) ORDER BY s.created_at DESC,s.id DESC) FROM shown s),'[]'::jsonb),
        'has_more',(SELECT count(*) > p_limit FROM page),
        'next_cursor',CASE WHEN (SELECT count(*) > p_limit FROM page) THEN (SELECT jsonb_build_object('created_at',created_at,'id',id) FROM shown ORDER BY created_at,id LIMIT 1) END
    ) INTO output;
    RETURN output;
END;
$$;

REVOKE ALL ON FUNCTION public.sign_correspondence(uuid,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.register_signed_correspondence(uuid,bigint,text) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.dispatch_correspondence(uuid,bigint,text,text,timestamptz,text,uuid,text) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.list_correspondence_status_history(uuid,integer,timestamptz,uuid) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.list_correspondence_audit_history(uuid,integer,timestamptz,uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.sign_correspondence(uuid,bigint,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.register_signed_correspondence(uuid,bigint,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dispatch_correspondence(uuid,bigint,text,text,timestamptz,text,uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_correspondence_status_history(uuid,integer,timestamptz,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_correspondence_audit_history(uuid,integer,timestamptz,uuid) TO authenticated;

-- Fail closed if the release gate or effective execute grants differ.
DO $$
DECLARE f regprocedure;
BEGIN
    IF private.correspondence_outgoing_workflow_enabled() IS DISTINCT FROM false THEN
        RAISE EXCEPTION 'Release gate must be disabled';
    END IF;
    f := 'private.correspondence_outgoing_workflow_enabled()'::regprocedure;
    IF has_function_privilege('anon',f,'EXECUTE') OR has_function_privilege('authenticated',f,'EXECUTE') OR has_function_privilege('service_role',f,'EXECUTE') THEN
        RAISE EXCEPTION 'Unexpected private gate privilege';
    END IF;
    FOREACH f IN ARRAY ARRAY[
        'public.sign_correspondence(uuid,bigint,text)'::regprocedure,
        'public.register_signed_correspondence(uuid,bigint,text)'::regprocedure,
        'public.dispatch_correspondence(uuid,bigint,text,text,timestamptz,text,uuid,text)'::regprocedure,
        'public.list_correspondence_status_history(uuid,integer,timestamptz,uuid)'::regprocedure,
        'public.list_correspondence_audit_history(uuid,integer,timestamptz,uuid)'::regprocedure
    ] LOOP
        IF has_function_privilege('anon',f,'EXECUTE') OR has_function_privilege('service_role',f,'EXECUTE') OR NOT has_function_privilege('authenticated',f,'EXECUTE') THEN
            RAISE EXCEPTION 'Unexpected RPC privilege: %',f;
        END IF;
    END LOOP;
END;
$$;
COMMIT;
SELECT '3.5D-1D-2' AS module, 'MIGRATION_APPLIED' AS result,
       private.correspondence_outgoing_workflow_enabled() AS outgoing_write_gate;
