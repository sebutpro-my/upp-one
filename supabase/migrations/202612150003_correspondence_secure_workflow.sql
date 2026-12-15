-- UPP ONE | Module 2.2C | 2026-12-15
-- Master Roadmap V2.0 / Smart Development Protocol V1.1
-- STAGING ONLY. No seed data or pilot activation.
BEGIN;
SET LOCAL search_path='';
SET LOCAL lock_timeout='10s';
SET LOCAL statement_timeout='120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
DO $preflight$
BEGIN
 IF current_user <> 'postgres' OR (SELECT count(*) FROM public.access_roles)<>8 OR (SELECT count(*) FROM public.access_permissions)<>56 OR (SELECT count(*) FROM public.role_permission_assignments)<>154 THEN RAISE EXCEPTION 'Foundation baseline mismatch'; END IF;
 IF (SELECT count(*) FROM pg_catalog.pg_tables WHERE schemaname IN ('public','private'))<>24 THEN RAISE EXCEPTION 'Unexpected table baseline'; END IF;
END;
$preflight$;

-- All write paths acquire the Foundation lock before authorization.
CREATE FUNCTION private.correspondence_workflow_lock(p_id uuid,p_permission text) RETURNS private.correspondence
LANGUAGE plpgsql VOLATILE SET search_path='' AS $fn$
DECLARE c private.correspondence;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 PERFORM private.correspondence_require_access(p_permission);
 SELECT x.* INTO c FROM private.correspondence x WHERE x.id=p_id AND private.correspondence_can_read(x) FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE='P0002'; END IF;
 IF c.archived_at IS NOT NULL OR c.status IN ('cancelled','completed','sent') THEN RAISE EXCEPTION 'Record is closed' USING ERRCODE='22023'; END IF;
 RETURN c;
END;$fn$;
CREATE FUNCTION private.correspondence_workflow_result(p_status text,p_id uuid,p_version bigint) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path='' AS $fn$
 SELECT jsonb_build_object('status',p_status,'id',p_id,'version',p_version);
$fn$;
CREATE FUNCTION private.correspondence_pic_eligible(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $fn$
 SELECT EXISTS (SELECT 1 FROM public.staff_profiles s JOIN public.user_access_profiles u ON u.user_id=s.user_id WHERE s.user_id=p_user AND u.status='active'
 AND EXISTS (SELECT 1 FROM public.user_role_assignments a WHERE a.user_id=p_user AND a.role_code='technical_officer')
 AND NOT EXISTS (SELECT 1 FROM unnest(ARRAY['correspondence.view','correspondence.update','dashboard.view']) AS req(code) WHERE NOT EXISTS (SELECT 1 FROM public.user_role_assignments a JOIN public.role_permission_assignments r ON r.role_code=a.role_code WHERE a.user_id=p_user AND r.permission_code=req.code)));
$fn$;
-- Generic notification text, no subject, link, or confidential contents.
CREATE FUNCTION private.correspondence_workflow_notify(p_recipient uuid,p_letter uuid,p_event text,p_key text) RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path='' AS $fn$
BEGIN
 IF p_recipient IS DISTINCT FROM auth.uid() AND EXISTS (SELECT 1 FROM public.user_access_profiles u WHERE u.user_id=p_recipient AND u.status='active') AND EXISTS (SELECT 1 FROM public.user_role_assignments a JOIN public.role_permission_assignments r ON r.role_code=a.role_code WHERE a.user_id=p_recipient AND r.permission_code='dashboard.view') THEN
 INSERT INTO private.notifications(recipient_user_id,actor_user_id,category,event_code,title,message,priority,source_module,source_record_id,deduplication_key)
 VALUES(p_recipient,auth.uid(),'correspondence',p_event,'Makluman surat','Terdapat kemas kini berkaitan urusan surat anda.','normal','correspondence',p_letter,p_key)
 ON CONFLICT(recipient_user_id,deduplication_key) DO NOTHING;
 END IF;
END;$fn$;
CREATE FUNCTION private.correspondence_notify_heads(p_letter uuid,p_event text,p_version bigint,p_review boolean DEFAULT false) RETURNS void
LANGUAGE plpgsql VOLATILE SET search_path='' AS $fn$
DECLARE u uuid;
BEGIN
 FOR u IN SELECT DISTINCT a.user_id FROM public.user_role_assignments a JOIN public.role_permission_assignments r ON r.role_code=a.role_code WHERE (a.role_code='unit_head' OR (p_review AND a.role_code='management')) AND r.permission_code='correspondence.view' AND EXISTS(SELECT 1 FROM public.user_role_assignments b JOIN public.role_permission_assignments q ON q.role_code=b.role_code WHERE b.user_id=a.user_id AND q.permission_code=CASE WHEN p_review THEN 'correspondence.review' ELSE 'correspondence.assign' END) LOOP
 PERFORM private.correspondence_workflow_notify(u,p_letter,p_event,p_letter::text||':'||p_event||':'||p_version::text);
 END LOOP;
END;$fn$;

CREATE FUNCTION public.update_correspondence(p_id uuid,p_expected_version bigint,p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; n private.correspondence; v text;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.update');
 IF NOT ((c.direction='incoming' AND c.status='registered' AND c.created_by=auth.uid() AND private.has_role('administration') IS TRUE) OR (c.direction='outgoing' AND c.status IN ('draft','returned') AND c.created_by=auth.uid() AND (private.has_role('administration') IS TRUE OR private.has_role('technical_officer') IS TRUE))) THEN RAISE EXCEPTION 'Update denied' USING ERRCODE='42501'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF c.version<>p_expected_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version); END IF;
 PERFORM private.correspondence_validate_payload(p_data,ARRAY['reference_number','file_reference_id','subject','sender','recipient','letter_date','category','priority','notes']);
 n:=c;
 IF p_data?'reference_number' THEN n.reference_number:=private.correspondence_input_text(p_data,'reference_number',200); END IF;
 IF p_data?'subject' THEN n.subject:=private.correspondence_input_text(p_data,'subject',500,true); END IF;
 IF p_data?'sender' THEN n.sender:=private.correspondence_input_text(p_data,'sender',500,true); END IF;
 IF p_data?'recipient' THEN n.recipient:=private.correspondence_input_text(p_data,'recipient',500,true); END IF;
 IF p_data?'letter_date' THEN n.letter_date:=private.correspondence_input_date(p_data,'letter_date'); END IF;
 IF p_data?'category' THEN n.category:=private.correspondence_input_text(p_data,'category',100); END IF;
 IF p_data?'priority' THEN n.priority:=private.correspondence_input_text(p_data,'priority',20,true); IF n.priority NOT IN ('normal','urgent','critical') THEN RAISE EXCEPTION 'Invalid priority' USING ERRCODE='22023'; END IF; END IF;
 IF p_data?'notes' THEN n.notes:=private.correspondence_input_text(p_data,'notes',4000); END IF;
 IF p_data?'file_reference_id' THEN
 v:=private.correspondence_input_text(p_data,'file_reference_id',36);
 IF v IS NULL THEN n.file_reference_id:=NULL; ELSE
 IF v !~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' THEN RAISE EXCEPTION 'Invalid file reference' USING ERRCODE='22023'; END IF;
 SELECT f.id INTO n.file_reference_id FROM private.file_references f WHERE f.id=v::uuid AND f.is_active AND private.correspondence_can_read_file(f) FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'File reference not available' USING ERRCODE='P0002'; END IF; END IF; END IF;
 IF n IS NOT DISTINCT FROM c THEN RETURN private.correspondence_workflow_result('unchanged',c.id,c.version); END IF;
 UPDATE private.correspondence SET reference_number=n.reference_number,file_reference_id=n.file_reference_id,subject=n.subject,sender=n.sender,recipient=n.recipient,letter_date=n.letter_date,category=n.category,priority=n.priority,notes=n.notes WHERE id=c.id RETURNING version INTO n.version;
 RETURN private.correspondence_workflow_result('updated',c.id,n.version);
END;$fn$;
CREATE FUNCTION public.update_file_reference(p_id uuid,p_expected_version bigint,p_data jsonb) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE f private.file_references; v_title text; v_active boolean; v bigint;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 PERFORM private.correspondence_require_access('correspondence.update');
 IF private.has_role('administration') IS NOT TRUE THEN RAISE EXCEPTION 'Access denied' USING ERRCODE='42501'; END IF;
 SELECT * INTO f FROM private.file_references WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'File reference not found' USING ERRCODE='P0002'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF f.version<>p_expected_version THEN RETURN private.correspondence_workflow_result('conflict',f.id,f.version); END IF;
 IF p_data IS NULL OR jsonb_typeof(p_data) IS DISTINCT FROM 'object' OR octet_length(p_data::text)>16384 THEN RAISE EXCEPTION 'Invalid file payload' USING ERRCODE='22023'; END IF;
 IF EXISTS (SELECT 1 FROM jsonb_each(p_data) e WHERE e.key NOT IN ('title','is_active')) THEN RAISE EXCEPTION 'Unsupported file field' USING ERRCODE='22023'; END IF;
 PERFORM private.correspondence_validate_payload(p_data-'is_active',ARRAY['title']);
 v_title:=f.title; v_active:=f.is_active;
 IF p_data?'title' THEN v_title:=private.correspondence_input_text(p_data,'title',500,true); END IF;
 IF p_data?'is_active' THEN IF jsonb_typeof(p_data->'is_active') IS DISTINCT FROM 'boolean' THEN RAISE EXCEPTION 'Invalid active flag' USING ERRCODE='22023'; END IF; v_active:=(p_data->>'is_active')::boolean; END IF;
 IF v_title IS NOT DISTINCT FROM f.title AND v_active IS NOT DISTINCT FROM f.is_active THEN RETURN private.correspondence_workflow_result('unchanged',f.id,f.version); END IF;
 UPDATE private.file_references SET title=v_title,is_active=v_active WHERE id=f.id RETURNING version INTO v;
 RETURN private.correspondence_workflow_result('updated',f.id,v);
END;$fn$;
CREATE FUNCTION public.submit_correspondence(p_id uuid,p_expected_version bigint) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; v bigint; s text;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.update');
 IF c.created_by<>auth.uid() OR NOT ((c.direction='incoming' AND private.has_role('administration') IS TRUE) OR (c.direction='outgoing' AND (private.has_role('administration') IS TRUE OR private.has_role('technical_officer') IS TRUE))) THEN RAISE EXCEPTION 'Submit denied' USING ERRCODE='42501'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF c.version<>p_expected_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version); END IF;
 IF c.direction='incoming' AND c.status='registered' THEN s:='awaiting_minutes'; ELSIF c.direction='outgoing' AND c.status IN ('draft','returned') THEN s:='under_review'; ELSE RAISE EXCEPTION 'Invalid transition' USING ERRCODE='22023'; END IF;
 UPDATE private.correspondence SET status=s WHERE id=c.id RETURNING version INTO v;
 PERFORM private.correspondence_notify_heads(c.id,'submitted',v,c.direction='outgoing');
 RETURN private.correspondence_workflow_result('updated',c.id,v);
END;$fn$;
CREATE FUNCTION public.review_correspondence(p_id uuid,p_expected_version bigint,p_decision text,p_instruction text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; v bigint;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.review');
 IF NOT (private.has_role('unit_head') IS TRUE OR private.has_role('management') IS TRUE) OR c.created_by=auth.uid() THEN RAISE EXCEPTION 'Review denied' USING ERRCODE='42501'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF c.version<>p_expected_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version); END IF;
 IF c.direction<>'outgoing' OR c.status<>'under_review' OR p_decision IS NULL OR p_decision NOT IN ('returned','awaiting_signature') OR p_instruction IS NULL OR char_length(p_instruction)>4000 OR p_instruction !~ '[^[:space:]]' THEN RAISE EXCEPTION 'Invalid review' USING ERRCODE='22023'; END IF;
 IF p_decision='awaiting_signature' AND private.has_permission('correspondence.approve') IS NOT TRUE THEN RAISE EXCEPTION 'Approval denied' USING ERRCODE='42501'; END IF;
 INSERT INTO private.correspondence_minutes(correspondence_id,instruction,created_by) VALUES(c.id,p_instruction,auth.uid());
 UPDATE private.correspondence SET status=p_decision WHERE id=c.id RETURNING version INTO v;
 PERFORM private.correspondence_workflow_notify(c.created_by,c.id,'reviewed',c.id::text||':reviewed:'||v::text);
 RETURN private.correspondence_workflow_result('updated',c.id,v);
END;$fn$;
CREATE FUNCTION public.list_correspondence_assignees() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $fn$
BEGIN
 PERFORM private.correspondence_require_access('correspondence.assign');
 IF private.has_role('unit_head') IS NOT TRUE THEN RAISE EXCEPTION 'Assignment denied' USING ERRCODE='42501'; END IF;
 RETURN COALESCE((SELECT jsonb_agg(jsonb_build_object('user_id',s.user_id,'full_name',s.full_name,'position_code',s.position_code,'position_label',p.label) ORDER BY s.full_name,s.user_id) FROM public.staff_profiles s JOIN public.organization_positions p ON p.code=s.position_code WHERE private.correspondence_pic_eligible(s.user_id)),'[]'::jsonb);
END;$fn$;
CREATE FUNCTION public.assign_correspondence(p_id uuid,p_expected_version bigint,p_instruction text,p_assignee_ids uuid[],p_due_date date DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; m uuid; u uuid; a uuid; v bigint;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.assign');
 IF private.has_role('unit_head') IS NOT TRUE THEN RAISE EXCEPTION 'Assignment denied' USING ERRCODE='42501'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF c.version<>p_expected_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version); END IF;
 IF c.direction<>'incoming' OR c.status NOT IN ('awaiting_minutes','awaiting_action','in_progress') OR p_instruction IS NULL OR char_length(p_instruction)>4000 OR p_instruction !~ '[^[:space:]]' OR p_assignee_ids IS NULL OR array_ndims(p_assignee_ids) IS DISTINCT FROM 1 OR cardinality(p_assignee_ids) NOT BETWEEN 1 AND 16 OR array_position(p_assignee_ids,NULL) IS NOT NULL OR (SELECT count(DISTINCT x) FROM unnest(p_assignee_ids) x)<>cardinality(p_assignee_ids) OR (p_due_date IS NOT NULL AND NOT isfinite(p_due_date)) THEN RAISE EXCEPTION 'Invalid assignment' USING ERRCODE='22023'; END IF;
 FOREACH u IN ARRAY p_assignee_ids LOOP
 IF NOT private.correspondence_pic_eligible(u) OR EXISTS(SELECT 1 FROM private.correspondence_assignments WHERE correspondence_id=c.id AND assignee_user_id=u AND status IN ('pending','in_progress')) THEN RAISE EXCEPTION 'Assignee unavailable or already assigned' USING ERRCODE='22023'; END IF;
 END LOOP;
 INSERT INTO private.correspondence_minutes(correspondence_id,instruction,created_by) VALUES(c.id,p_instruction,auth.uid()) RETURNING id INTO m;
 FOREACH u IN ARRAY p_assignee_ids LOOP
 INSERT INTO private.correspondence_assignments(correspondence_id,minute_id,assignee_user_id,assigned_by,instruction,due_date) VALUES(c.id,m,u,auth.uid(),p_instruction,p_due_date) RETURNING id INTO a;
 PERFORM private.correspondence_workflow_notify(u,c.id,'assigned',a::text||':assigned');
 END LOOP;
 UPDATE private.correspondence SET status=CASE WHEN c.status='awaiting_minutes' THEN 'awaiting_action' ELSE c.status END WHERE id=c.id RETURNING version INTO v;
 RETURN private.correspondence_workflow_result('updated',c.id,v);
END;$fn$;
CREATE FUNCTION public.revoke_correspondence_assignment(p_id uuid,p_expected_version bigint,p_assignment_id uuid,p_expected_assignment_version bigint,p_reason text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; a private.correspondence_assignments; v bigint; av bigint;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.assign');
 IF private.has_role('unit_head') IS NOT TRUE THEN RAISE EXCEPTION 'Assignment denied' USING ERRCODE='42501'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 OR p_expected_assignment_version IS NULL OR p_expected_assignment_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM private.correspondence_assignments WHERE id=p_assignment_id AND correspondence_id=c.id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assignment not found' USING ERRCODE='P0002'; END IF;
 IF c.version<>p_expected_version OR a.version<>p_expected_assignment_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version)||jsonb_build_object('assignment_version',a.version); END IF;
 IF c.direction<>'incoming' OR c.status NOT IN ('awaiting_action','in_progress') OR a.status NOT IN ('pending','in_progress') OR p_reason IS NULL OR char_length(p_reason)>4000 OR p_reason !~ '[^[:space:]]' THEN RAISE EXCEPTION 'Invalid revocation' USING ERRCODE='22023'; END IF;
 UPDATE private.correspondence_assignments SET status='revoked',resolution_notes=p_reason,closed_at=clock_timestamp(),closed_by=auth.uid() WHERE id=a.id RETURNING version INTO av;
 UPDATE private.correspondence SET status=CASE WHEN NOT EXISTS(SELECT 1 FROM private.correspondence_assignments WHERE correspondence_id=c.id AND status<>'revoked') THEN 'awaiting_minutes' ELSE c.status END WHERE id=c.id RETURNING version INTO v;
 -- Notify former PIC without a source record identifier: access may have ended.
 IF a.assignee_user_id<>auth.uid() AND EXISTS (SELECT 1 FROM public.user_access_profiles WHERE user_id=a.assignee_user_id AND status='active') AND EXISTS(SELECT 1 FROM public.user_role_assignments r JOIN public.role_permission_assignments p ON p.role_code=r.role_code WHERE r.user_id=a.assignee_user_id AND p.permission_code='dashboard.view') THEN
 INSERT INTO private.notifications(recipient_user_id,actor_user_id,category,event_code,title,message,priority,deduplication_key) VALUES(a.assignee_user_id,auth.uid(),'correspondence','assignment_revoked','Makluman tugasan','Satu penetapan tugasan anda telah ditamatkan.','normal',a.id::text||':revoked') ON CONFLICT(recipient_user_id,deduplication_key) DO NOTHING;
 END IF;
 RETURN private.correspondence_workflow_result('updated',c.id,v)||jsonb_build_object('assignment_id',a.id,'assignment_version',av);
END;$fn$;
CREATE FUNCTION public.update_correspondence_assignment(p_id uuid,p_expected_version bigint,p_assignment_id uuid,p_expected_assignment_version bigint,p_status text,p_resolution_notes text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; a private.correspondence_assignments; v bigint; av bigint;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.update');
 IF private.has_role('technical_officer') IS NOT TRUE OR NOT private.correspondence_pic_eligible(auth.uid()) THEN RAISE EXCEPTION 'Assignment access denied' USING ERRCODE='42501'; END IF;
 SELECT * INTO a FROM private.correspondence_assignments WHERE id=p_assignment_id AND correspondence_id=c.id AND assignee_user_id=auth.uid() AND status IN ('pending','in_progress') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assignment not found' USING ERRCODE='P0002'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 OR p_expected_assignment_version IS NULL OR p_expected_assignment_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF c.version<>p_expected_version OR a.version<>p_expected_assignment_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version)||jsonb_build_object('assignment_version',a.version); END IF;
 IF c.direction<>'incoming' OR c.status NOT IN ('awaiting_action','in_progress') OR p_status IS NULL OR p_status NOT IN ('in_progress','completed') OR (a.status='pending' AND p_status<>'in_progress') OR char_length(p_resolution_notes)>4000 OR (p_status='completed' AND (p_resolution_notes IS NULL OR p_resolution_notes !~ '[^[:space:]]')) THEN RAISE EXCEPTION 'Invalid assignment transition' USING ERRCODE='22023'; END IF;
 IF a.status=p_status AND a.resolution_notes IS NOT DISTINCT FROM p_resolution_notes THEN RETURN private.correspondence_workflow_result('unchanged',c.id,c.version)||jsonb_build_object('assignment_version',a.version); END IF;
 UPDATE private.correspondence_assignments SET status=p_status,resolution_notes=p_resolution_notes,closed_at=CASE WHEN p_status='completed' THEN clock_timestamp() END,closed_by=CASE WHEN p_status='completed' THEN auth.uid() END WHERE id=a.id RETURNING version INTO av;
 UPDATE private.correspondence SET status='in_progress' WHERE id=c.id RETURNING version INTO v;
 IF p_status='completed' THEN PERFORM private.correspondence_notify_heads(c.id,'assignment_completed',v,false); END IF;
 RETURN private.correspondence_workflow_result('updated',c.id,v)||jsonb_build_object('assignment_id',a.id,'assignment_version',av);
END;$fn$;
CREATE FUNCTION public.complete_correspondence(p_id uuid,p_expected_version bigint,p_instruction text) RETURNS jsonb
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; v bigint;
BEGIN
 c:=private.correspondence_workflow_lock(p_id,'correspondence.review');
 IF private.has_role('unit_head') IS NOT TRUE THEN RAISE EXCEPTION 'Completion denied' USING ERRCODE='42501'; END IF;
 IF p_expected_version IS NULL OR p_expected_version<1 THEN RAISE EXCEPTION 'Invalid version' USING ERRCODE='22023'; END IF;
 IF c.version<>p_expected_version THEN RETURN private.correspondence_workflow_result('conflict',c.id,c.version); END IF;
 IF c.direction<>'incoming' OR c.status<>'in_progress' OR p_instruction IS NULL OR char_length(p_instruction)>4000 OR p_instruction !~ '[^[:space:]]' OR EXISTS(SELECT 1 FROM private.correspondence_assignments WHERE correspondence_id=c.id AND status IN ('pending','in_progress')) OR NOT EXISTS(SELECT 1 FROM private.correspondence_assignments WHERE correspondence_id=c.id AND status='completed') THEN RAISE EXCEPTION 'Completion requirements not met' USING ERRCODE='22023'; END IF;
 INSERT INTO private.correspondence_minutes(correspondence_id,instruction,created_by) VALUES(c.id,p_instruction,auth.uid());
 UPDATE private.correspondence SET status='completed' WHERE id=c.id RETURNING version INTO v;
 PERFORM private.correspondence_workflow_notify(c.created_by,c.id,'completed',c.id::text||':completed:'||v::text);
 RETURN private.correspondence_workflow_result('updated',c.id,v);
END;$fn$;

-- Explicit scoped read of workflow details, required for assignment versions and review notes.
-- No unrestricted audit, document URLs or other PIC details for ordinary assignees.
CREATE FUNCTION public.get_correspondence_workflow(p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $fn$
DECLARE c private.correspondence; a uuid; privileged boolean; mins jsonb; assignments jsonb;
BEGIN
 a:=private.correspondence_require_access('correspondence.view');
 SELECT x.* INTO c FROM private.correspondence x WHERE x.id=p_id AND private.correspondence_can_read(x);
 IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE='P0002'; END IF;
 privileged:=private.has_role('unit_head') IS TRUE OR private.has_role('management') IS TRUE;
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',m.id,'instruction',m.instruction,'created_at',m.created_at) ORDER BY m.created_at,m.id),'[]'::jsonb) INTO mins FROM private.correspondence_minutes m WHERE m.correspondence_id=c.id AND (privileged OR (c.direction='outgoing' AND c.created_by=a) OR EXISTS(SELECT 1 FROM private.correspondence_assignments x WHERE x.correspondence_id=c.id AND x.minute_id=m.id AND x.assignee_user_id=a AND x.status IN ('pending','in_progress')));
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',x.id,'minute_id',x.minute_id,'assignee_user_id',x.assignee_user_id,'instruction',x.instruction,'status',x.status,'due_date',x.due_date,'resolution_notes',x.resolution_notes,'version',x.version,'closed_at',x.closed_at) ORDER BY x.created_at,x.id),'[]'::jsonb) INTO assignments FROM private.correspondence_assignments x WHERE x.correspondence_id=c.id AND (privileged OR (x.assignee_user_id=a AND x.status IN ('pending','in_progress')));
 RETURN jsonb_build_object('id',c.id,'version',c.version,'status',c.status,'minutes',mins,'assignments',assignments);
END;$fn$;

-- Harden exact new signatures, fail closed on unexpected overloads/configuration.
DO $grants$
DECLARE f record; r text; np integer:=0; ni integer:=0;
BEGIN
 FOR f IN SELECT p.oid,p.oid::regprocedure AS sig,p.prosecdef,p.proconfig,p.proowner,n.nspname FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace WHERE
 (n.nspname='private' AND p.proname IN ('correspondence_workflow_lock','correspondence_workflow_result','correspondence_pic_eligible','correspondence_workflow_notify','correspondence_notify_heads')) OR
 (n.nspname='public' AND p.proname IN ('update_correspondence','update_file_reference','submit_correspondence','review_correspondence','list_correspondence_assignees','assign_correspondence','revoke_correspondence_assignment','update_correspondence_assignment','complete_correspondence','get_correspondence_workflow')) LOOP
 EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC,anon,authenticated,service_role',f.sig);
 IF f.nspname='public' THEN np:=np+1; EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated',f.sig); ELSE ni:=ni+1; END IF;
 IF f.prosecdef IS DISTINCT FROM (f.nspname='public') OR NOT COALESCE('search_path=""'=ANY(f.proconfig),false) OR pg_get_userbyid(f.proowner)<>'postgres' THEN RAISE EXCEPTION 'Unsafe function configuration: %',f.sig; END IF;
 FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
 IF has_function_privilege(r,f.oid,'EXECUTE') IS DISTINCT FROM (r='authenticated' AND f.nspname='public') THEN RAISE EXCEPTION 'Unexpected RPC privilege: %',f.sig; END IF;
 END LOOP;
 END LOOP;
 IF np<>10 OR ni<>5 THEN RAISE EXCEPTION 'Unexpected function count'; END IF;
END;$grants$;
DO $verify$
DECLARE t text; r text; p text; o oid;
BEGIN
 FOREACH t IN ARRAY ARRAY['file_references','correspondence','correspondence_minutes','correspondence_assignments','correspondence_documents','correspondence_document_access','correspondence_dispatches','correspondence_relations','correspondence_status_history','correspondence_audit_log','correspondence_creation_requests'] LOOP
 o:=to_regclass('private.'||t);
 IF o IS NULL OR NOT EXISTS(SELECT 1 FROM pg_class WHERE oid=o AND relrowsecurity) OR EXISTS(SELECT 1 FROM pg_policy WHERE polrelid=o) THEN RAISE EXCEPTION 'Unsafe table: %',t; END IF;
 FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
 FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER','MAINTAIN'] LOOP
 IF has_table_privilege(r,o,p) THEN RAISE EXCEPTION 'Unexpected table grant: %',t; END IF;
 END LOOP;
 FOREACH p IN ARRAY ARRAY['SELECT','INSERT','UPDATE','REFERENCES'] LOOP
 IF has_any_column_privilege(r,o,p) THEN RAISE EXCEPTION 'Unexpected column grant: %',t; END IF;
 END LOOP;
 END LOOP;
 END LOOP;
 IF (SELECT count(*) FROM public.access_roles)<>8 OR (SELECT count(*) FROM public.access_permissions)<>56 OR (SELECT count(*) FROM public.role_permission_assignments)<>154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;$verify$;
COMMIT;
-- Live session, multi-user conflicts, notification access/revocation, document safety,
-- and all remaining release gates require verification before pilot or operational use.
