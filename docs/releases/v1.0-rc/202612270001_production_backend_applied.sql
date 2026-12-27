-- UPP ONE | V1.0 Release Candidate | 2026-12-27
-- PRODUCTION ONLY: cygghggbaeeasvdwpplf. Verify the project in the dashboard.
-- Run as ONE complete SQL query, only after backup and rollback snapshot.
-- Replaces eight functions, creates two. No table, data, storage or gate change.
-- This is a strict one-time migration; a baseline mismatch aborts the transaction.
BEGIN;
SET LOCAL search_path = '';
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);
DO $old_checks$
DECLARE
    r record;
    f record;
    function_oid oid;
    actual_hash text;
    authenticated_oid oid := 'authenticated'::regrole::oid;
BEGIN
    IF current_user <> 'postgres' THEN
        RAISE EXCEPTION 'RC: run through the authorized postgres SQL editor';
    END IF;
    FOR r IN SELECT * FROM (VALUES
        ('private.correspondence_can_read_for_workflow(private.correspondence)', NULL::text, false),
        ('private.correspondence_document_can_read(private.correspondence_documents,private.correspondence)', 'a24cbb2a13b2fa06ae1a951519a9bda9'::text, false),
        ('private.correspondence_workflow_lock(uuid,text)', '5031c2f42b205826fbeefb6f817824af'::text, false),
        ('public.authorize_correspondence_document_access(uuid,uuid,text)', '4cfd5808d210305df21d226300ed69ba'::text, true),
        ('public.get_correspondence(uuid)', '9c3810b0fa4186bb16d6e51a387a96f5'::text, true),
        ('public.get_correspondence_workflow(uuid)', 'b42571ef734ab9596e37b3dc4c7c0d2c'::text, true),
        ('public.list_correspondence(text,text,text,text,uuid,date,date,boolean,text,integer,timestamp with time zone,uuid)', '834db1cfa9b2b681c75c7cc9a8151e73'::text, true),
        ('public.list_correspondence_documents(uuid)', '7d5f3aa3eed17d165b3d6973a9414f36'::text, true),
        ('public.list_correspondence_status_history(uuid,integer,timestamp with time zone,uuid)', '053960f4187fd4474d31d7b420c26edb'::text, true),
        ('public.search_correspondence_documents(text,integer,timestamp with time zone,uuid)', NULL::text, true),
        ('private.correspondence_outgoing_workflow_enabled()', 'ce1807681bf420fe07a9f2fae37c5a56'::text, false)
    ) AS manifest(signature, expected_hash, is_public)
    LOOP
        function_oid := to_regprocedure(r.signature);
        IF r.expected_hash IS NULL THEN
            IF function_oid IS NOT NULL THEN
                RAISE EXCEPTION 'RC: expected function absent: %', r.signature;
            END IF;
            CONTINUE;
        END IF;
        IF function_oid IS NULL THEN
            RAISE EXCEPTION 'RC: missing function: %', r.signature;
        END IF;
        SELECT p.proowner, p.proacl, p.prosecdef INTO STRICT f
        FROM pg_catalog.pg_proc p WHERE p.oid = function_oid;
        actual_hash := md5(btrim(regexp_replace(
            pg_get_functiondef(function_oid), '[[:space:]]+', ' ', 'g')));
        IF actual_hash IS DISTINCT FROM r.expected_hash THEN
            RAISE EXCEPTION 'RC: fingerprint mismatch for %; expected %, found %',
                r.signature, r.expected_hash, actual_hash;
        END IF;
        IF f.proowner <> 'postgres'::regrole::oid
            OR f.prosecdef IS DISTINCT FROM r.is_public THEN
            RAISE EXCEPTION 'RC: owner or security context mismatch: %', r.signature;
        END IF;
        IF has_function_privilege('anon', function_oid, 'EXECUTE')
           OR has_function_privilege('service_role', function_oid, 'EXECUTE')
           OR has_function_privilege('authenticated', function_oid, 'EXECUTE')
                IS DISTINCT FROM r.is_public
           OR EXISTS (
                SELECT 1 FROM aclexplode(COALESCE(f.proacl, acldefault('f', f.proowner))) a
                WHERE a.privilege_type = 'EXECUTE'
                  AND (a.grantee <> f.proowner
                       AND (NOT r.is_public OR a.grantee <> authenticated_oid
                            OR a.is_grantable OR a.grantor <> f.proowner))
           ) THEN
            RAISE EXCEPTION 'RC: unexpected EXECUTE grants: %', r.signature;
        END IF;
    END LOOP;
    IF private.correspondence_outgoing_workflow_enabled() IS DISTINCT FROM false THEN
        RAISE EXCEPTION 'RC: outgoing workflow gate must remain OFF';
    END IF;
    IF (SELECT count(*) FROM pg_catalog.pg_tables
        WHERE schemaname IN ('public','private')) <> 24
       OR EXISTS (SELECT 1 FROM pg_catalog.pg_tables
           WHERE schemaname IN ('public','private') AND NOT rowsecurity) THEN
        RAISE EXCEPTION 'RC: table or RLS baseline mismatch';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM storage.buckets b WHERE b.id = 'upp-documents'
          AND b.public IS FALSE AND b.file_size_limit = 10485760
          AND b.allowed_mime_types = ARRAY['application/pdf']::text[]
    ) THEN
        RAISE EXCEPTION 'RC: private document storage baseline mismatch';
    END IF;
END;
$old_checks$;

CREATE OR REPLACE FUNCTION private.correspondence_can_read_for_workflow(p_row private.correspondence)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
    SELECT COALESCE(
        private.correspondence_can_read(p_row) IS TRUE
        OR (
            auth.uid() IS NOT NULL
            AND private.is_authorized_session() IS TRUE
            AND private.is_access_eligible() IS TRUE
            AND private.has_permission('correspondence.view') IS TRUE
            AND private.has_permission('correspondence.update') IS TRUE
            AND private.correspondence_outgoing_workflow_enabled() IS TRUE
            AND p_row.direction = 'outgoing'
            AND p_row.visibility = 'restricted'
            AND p_row.archived_at IS NULL
            AND (
                (
                    private.has_role('administration') IS TRUE
                    AND p_row.status IN ('signed', 'registered', 'sent')
                )
                OR (
                    private.has_role('operational_support') IS TRUE
                    AND p_row.status IN ('registered', 'sent')
                )
            )
        ),
        false
    );
$function$;

REVOKE ALL ON FUNCTION private.correspondence_can_read_for_workflow(private.correspondence) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.correspondence_document_can_read(p_document private.correspondence_documents, p_parent private.correspondence)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$

    SELECT COALESCE(

        auth.uid() IS NOT NULL

        AND private.is_authorized_session()
            IS TRUE

        AND private.is_access_eligible()
            IS TRUE

        AND private.has_permission(
            'correspondence.view'
        ) IS TRUE

        AND private.has_permission(
            'documents.view'
        ) IS TRUE

        AND p_document.id IS NOT NULL

        AND p_parent.id IS NOT NULL

        AND p_document.correspondence_id =
            p_parent.id

        AND (private.correspondence_can_read(p_parent) IS TRUE OR 
            (
                auth.uid() IS NOT NULL
                AND private.is_authorized_session()
                    IS TRUE
                AND private.is_access_eligible()
                    IS TRUE
                AND private.has_role(
                    'administration'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.view'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.update'
                ) IS TRUE
                AND private.has_permission(
                    'documents.view'
                ) IS TRUE
                AND private.correspondence_outgoing_workflow_enabled()
                    IS TRUE
                AND p_parent.direction = 'outgoing'
                AND p_parent.visibility = 'restricted'
                AND p_parent.archived_at IS NULL
                AND p_parent.status IN (
                    'signed',
                    'registered',
                    'sent'
                )
                AND private.correspondence_can_read_for_workflow(
                    p_parent
                ) IS TRUE
            )

            ) IS TRUE

        AND p_document.provider = 'supabase'

        AND p_document.mime_type =
            'application/pdf'

        AND (

            -- Normal documents follow parent
            -- correspondence visibility.

            p_document.access_level = 'normal'

            OR (

                -- Restricted documents require
                -- additional authorization.

                p_document.access_level =
                    'restricted'

                AND (

                    private.has_role(
                        'management'
                    ) IS TRUE

                    OR private.has_role(
                        'unit_head'
                    ) IS TRUE

                    OR p_parent.created_by = auth.uid() OR 
            (
                auth.uid() IS NOT NULL
                AND private.is_authorized_session()
                    IS TRUE
                AND private.is_access_eligible()
                    IS TRUE
                AND private.has_role(
                    'administration'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.view'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.update'
                ) IS TRUE
                AND private.has_permission(
                    'documents.view'
                ) IS TRUE
                AND private.correspondence_outgoing_workflow_enabled()
                    IS TRUE
                AND p_parent.direction = 'outgoing'
                AND p_parent.visibility = 'restricted'
                AND p_parent.archived_at IS NULL
                AND p_parent.status IN (
                    'signed',
                    'registered',
                    'sent'
                )
                AND private.correspondence_can_read_for_workflow(
                    p_parent
                ) IS TRUE
            )


                    OR EXISTS (

                        SELECT 1

                        FROM
                            private.correspondence_assignments
                            AS a

                        WHERE a.correspondence_id =
                            p_parent.id

                          AND a.assignee_user_id =
                            auth.uid()

                          AND a.status IN (
                              'pending',
                              'in_progress'
                          )

                    )

                )

            )

        ),

        FALSE

    );

$function$;

CREATE OR REPLACE FUNCTION private.correspondence_workflow_lock(p_id uuid, p_permission text)
 RETURNS private.correspondence
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE c private.correspondence;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(15002001::bigint);
 PERFORM private.correspondence_require_access(p_permission);
 SELECT x.* INTO c FROM private.correspondence x WHERE x.id=p_id AND private.correspondence_can_read_for_workflow(x) FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE='P0002'; END IF;
 IF c.archived_at IS NOT NULL OR c.status IN ('cancelled','completed','sent') THEN RAISE EXCEPTION 'Record is closed' USING ERRCODE='22023'; END IF;
 RETURN c;
END;$function$;

CREATE OR REPLACE FUNCTION public.authorize_correspondence_document_access(p_correspondence_id uuid, p_document_id uuid, p_action text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$

DECLARE

    v_actor uuid;

    v_parent private.correspondence;

    v_document private.correspondence_documents;

    v_expected_path text;

BEGIN

    -- A. Validate live session and view permission.

    v_actor :=
        private.correspondence_require_access(
            'documents.view'
        );

    IF v_actor IS NULL THEN

        RETURN FALSE;

    END IF;

    -- B. Reject missing identities.

    IF p_correspondence_id IS NULL

    OR p_document_id IS NULL

    THEN

        RETURN FALSE;

    END IF;

    -- C. Allow supported actions only.

    IF p_action IS NULL

    OR p_action NOT IN (
        'preview',
        'download'
    )

    THEN

        RETURN FALSE;

    END IF;

    -- D. Require explicit export permission
    -- for the official download operation.

    IF p_action = 'download'

    AND private.has_permission(
        'documents.export'
    ) IS NOT TRUE

    THEN

        RETURN FALSE;

    END IF;

    -- E. Validate parent correspondence access.

    SELECT c.*

    INTO v_parent

    FROM private.correspondence AS c

    WHERE c.id = p_correspondence_id

      AND (private.correspondence_can_read(c) IS TRUE OR 
            (
                auth.uid() IS NOT NULL
                AND private.is_authorized_session()
                    IS TRUE
                AND private.is_access_eligible()
                    IS TRUE
                AND private.has_role(
                    'administration'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.view'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.update'
                ) IS TRUE
                AND private.has_permission(
                    'documents.view'
                ) IS TRUE
                AND private.correspondence_outgoing_workflow_enabled()
                    IS TRUE
                AND c.direction = 'outgoing'
                AND c.visibility = 'restricted'
                AND c.archived_at IS NULL
                AND c.status IN (
                    'signed',
                    'registered',
                    'sent'
                )
                AND private.correspondence_can_read_for_workflow(
                    c
                ) IS TRUE
            )

            )
          IS TRUE;

    IF NOT FOUND THEN

        RETURN FALSE;

    END IF;

    -- F. Resolve document from the specified
    -- parent correspondence only.

    SELECT d.*

    INTO v_document

    FROM private.correspondence_documents AS d

    WHERE d.id = p_document_id

      AND d.correspondence_id =
          v_parent.id;

    IF NOT FOUND THEN

        RETURN FALSE;

    END IF;

    -- G. Enforce normal / restricted access.

    IF private.correspondence_document_can_read(
        v_document,
        v_parent
    ) IS NOT TRUE

    THEN

        RETURN FALSE;

    END IF;

    -- H. Validate supported document provider.

    IF v_document.provider
        IS DISTINCT FROM 'supabase'

    OR v_document.mime_type
        IS DISTINCT FROM 'application/pdf'

    OR v_document.document_url IS NOT NULL

    OR v_document.file_size IS NULL

    OR v_document.file_size
        NOT BETWEEN 1 AND 10485760

    THEN

        RETURN FALSE;

    END IF;

    -- I. Derive trusted storage path.
    -- Never accept a storage path from a client.

    v_expected_path :=

        'correspondence/'

        || v_parent.id::text

        || '/'

        || v_document.id::text

        || '.pdf';

    IF v_document.storage_reference

        IS DISTINCT FROM v_expected_path

    THEN

        RETURN FALSE;

    END IF;

    -- J. Verify private storage configuration.

    IF NOT EXISTS (

        SELECT 1

        FROM storage.buckets AS b

        WHERE b.id = 'upp-documents'

          AND b.public IS FALSE

          AND b.file_size_limit = 10485760

          AND b.allowed_mime_types =
              ARRAY['application/pdf']::text[]

    )

    THEN

        RETURN FALSE;

    END IF;

    -- K. Verify that the registered object exists
    -- and its recorded metadata matches.

    IF NOT EXISTS (

        SELECT 1

        FROM storage.objects AS o

        WHERE o.bucket_id = 'upp-documents'

          AND o.name = v_expected_path

          AND o.metadata->>'size' =
              v_document.file_size::text

          AND o.metadata->>'mimetype' =
              'application/pdf'

    )

    THEN

        RETURN FALSE;

    END IF;

    -- L. Authorization successful.
    -- Return boolean only.
    -- Signed URLs are issued exclusively by
    -- the trusted access Edge Function.

    RETURN TRUE;

END;

$function$;

CREATE OR REPLACE FUNCTION public.get_correspondence(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_actor uuid; v_row private.correspondence; v_result jsonb;
BEGIN
 v_actor:=private.correspondence_require_access('correspondence.view');
 SELECT c.* INTO v_row FROM private.correspondence c WHERE c.id=p_id AND private.correspondence_can_read_for_workflow(c);
 IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE='P0002'; END IF;
 v_result:=private.correspondence_metadata(v_row);
 IF v_row.created_by=v_actor OR private.has_role('management') IS TRUE OR private.has_role('unit_head') IS TRUE
 OR EXISTS (SELECT 1 FROM private.correspondence_assignments a WHERE a.correspondence_id=v_row.id AND a.assignee_user_id=v_actor AND a.status IN ('pending','in_progress')) THEN
   v_result:=v_result||jsonb_build_object('sender',v_row.sender,'recipient',v_row.recipient,'notes',v_row.notes,'created_by',v_row.created_by);
 END IF;
 RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_correspondence_workflow(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE c private.correspondence; a uuid; privileged boolean; mins jsonb; assignments jsonb;
BEGIN
 a:=private.correspondence_require_access('correspondence.view');
 SELECT x.* INTO c FROM private.correspondence x WHERE x.id=p_id AND private.correspondence_can_read_for_workflow(x);
 IF NOT FOUND THEN RAISE EXCEPTION 'Correspondence not found' USING ERRCODE='P0002'; END IF;
 privileged:=private.has_role('unit_head') IS TRUE OR private.has_role('management') IS TRUE;
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',m.id,'instruction',m.instruction,'created_at',m.created_at) ORDER BY m.created_at,m.id),'[]'::jsonb) INTO mins FROM private.correspondence_minutes m WHERE m.correspondence_id=c.id AND (privileged OR (c.direction='outgoing' AND c.created_by=a) OR EXISTS(SELECT 1 FROM private.correspondence_assignments x WHERE x.correspondence_id=c.id AND x.minute_id=m.id AND x.assignee_user_id=a AND x.status IN ('pending','in_progress')));
 SELECT COALESCE(jsonb_agg(jsonb_build_object('id',x.id,'minute_id',x.minute_id,'assignee_user_id',x.assignee_user_id,'instruction',x.instruction,'status',x.status,'due_date',x.due_date,'resolution_notes',x.resolution_notes,'version',x.version,'closed_at',x.closed_at) ORDER BY x.created_at,x.id),'[]'::jsonb) INTO assignments FROM private.correspondence_assignments x WHERE x.correspondence_id=c.id AND (privileged OR (x.assignee_user_id=a AND x.status IN ('pending','in_progress')));
 RETURN jsonb_build_object('id',c.id,'version',c.version,'status',c.status,'minutes',mins,'assignments',assignments);
END;$function$;

CREATE OR REPLACE FUNCTION public.list_correspondence(p_search text DEFAULT NULL::text, p_direction text DEFAULT NULL::text, p_status text DEFAULT NULL::text, p_priority text DEFAULT NULL::text, p_file_reference_id uuid DEFAULT NULL::uuid, p_date_from date DEFAULT NULL::date, p_date_to date DEFAULT NULL::date, p_assigned_to_me boolean DEFAULT false, p_archive_filter text DEFAULT 'active'::text, p_limit integer DEFAULT 20, p_before_created_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_before_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
   WHERE private.correspondence_can_read_for_workflow(c)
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
$function$;

CREATE OR REPLACE FUNCTION public.list_correspondence_documents(p_correspondence_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$

DECLARE

    v_actor uuid;

    v_parent private.correspondence;

    v_documents jsonb;

    v_can_download boolean;

BEGIN

    -- A. Validate live session and permissions.

    v_actor :=
        private.correspondence_require_access(
            'documents.view'
        );

    IF v_actor IS NULL THEN

        RAISE EXCEPTION
            'Document access denied'
            USING ERRCODE = '42501';

    END IF;

    -- B. Validate correspondence identity.

    IF p_correspondence_id IS NULL THEN

        RAISE EXCEPTION
            'Invalid correspondence identity'
            USING ERRCODE = '22023';

    END IF;

    -- C. Validate parent correspondence access.

    SELECT c.*

    INTO v_parent

    FROM private.correspondence AS c

    WHERE c.id = p_correspondence_id

      AND (private.correspondence_can_read(c) IS TRUE OR 
            (
                auth.uid() IS NOT NULL
                AND private.is_authorized_session()
                    IS TRUE
                AND private.is_access_eligible()
                    IS TRUE
                AND private.has_role(
                    'administration'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.view'
                ) IS TRUE
                AND private.has_permission(
                    'correspondence.update'
                ) IS TRUE
                AND private.has_permission(
                    'documents.view'
                ) IS TRUE
                AND private.correspondence_outgoing_workflow_enabled()
                    IS TRUE
                AND c.direction = 'outgoing'
                AND c.visibility = 'restricted'
                AND c.archived_at IS NULL
                AND c.status IN (
                    'signed',
                    'registered',
                    'sent'
                )
                AND private.correspondence_can_read_for_workflow(
                    c
                ) IS TRUE
            )

            )
          IS TRUE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Correspondence not found'
            USING ERRCODE = 'P0002';

    END IF;

    -- D. Determine download permission.
    -- Preview permission alone does not grant
    -- the official download operation.

    v_can_download :=
        private.has_permission(
            'documents.export'
        ) IS TRUE;

    -- E. Return authorized metadata only.
    -- Never expose private storage paths,
    -- external URLs, checksums or signed URLs.

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(

                'id',
                d.id,

                'correspondence_id',
                d.correspondence_id,

                'document_group_id',
                d.document_group_id,

                'document_version',
                d.document_version,

                'document_kind',
                d.document_kind,

                'title',
                d.title,

                'provider',
                d.provider,

                'access_level',
                d.access_level,

                'original_file_name',
                d.original_file_name,

                'mime_type',
                d.mime_type,

                'file_size',
                d.file_size,

                'created_at',
                d.created_at,

                'can_preview',
                TRUE,

                'can_download',
                v_can_download

            )

            ORDER BY
                d.created_at DESC,
                d.id DESC

        ),

        '[]'::jsonb

    )

    INTO v_documents

    FROM private.correspondence_documents AS d

    WHERE d.correspondence_id =
        v_parent.id

      AND private.correspondence_document_can_read(
          d,
          v_parent
      ) IS TRUE;

    RETURN jsonb_build_object(

        'success',
        TRUE,

        'correspondence_id',
        v_parent.id,

        'documents',
        v_documents

    );

END;

$function$;

CREATE OR REPLACE FUNCTION public.list_correspondence_status_history(p_id uuid, p_limit integer DEFAULT 20, p_before_created_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_before_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE c private.correspondence; privileged boolean; output jsonb;
BEGIN
    PERFORM private.correspondence_require_access('correspondence.view');
    IF p_id IS NULL OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
       OR ((p_before_created_at IS NULL) <> (p_before_id IS NULL))
       OR (p_before_created_at IS NOT NULL AND NOT isfinite(p_before_created_at)) THEN
        RAISE EXCEPTION 'Invalid history filter' USING ERRCODE = '22023';
    END IF;
    SELECT x.* INTO c FROM private.correspondence x WHERE x.id = p_id AND private.correspondence_can_read_for_workflow(x);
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
$function$;

CREATE OR REPLACE FUNCTION public.search_correspondence_documents(p_search text DEFAULT NULL::text, p_limit integer DEFAULT 25, p_before_created_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_before_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_actor uuid;
    v_search text;
    v_can_download boolean;
    v_documents jsonb;
    v_has_more boolean;
    v_next_cursor jsonb;
    v_last jsonb;
BEGIN
    -- A. VERIFY AUTHORIZED SESSION
    v_actor :=
        private.correspondence_require_access(
            'documents.view'
        );
    IF v_actor IS NULL
        OR private.has_permission(
            'correspondence.view'
        ) IS NOT TRUE
    THEN
        RAISE EXCEPTION 'Document access denied'
            USING ERRCODE = '42501';
    END IF;
    -- B. VALIDATE SEARCH PARAMETERS
    v_search := NULLIF(
        lower(btrim(p_search)),
        ''
    );
    IF char_length(v_search) > 200 THEN
        RAISE EXCEPTION 'Search query too long'
            USING ERRCODE = '22023';
    END IF;
    IF p_limit IS NULL
        OR p_limit NOT BETWEEN 1 AND 50
    THEN
        RAISE EXCEPTION 'Invalid page limit'
            USING ERRCODE = '22023';
    END IF;
    IF (p_before_created_at IS NULL)
        <> (p_before_id IS NULL)
    THEN
        RAISE EXCEPTION 'Invalid pagination cursor'
            USING ERRCODE = '22023';
    END IF;
    -- C. DETERMINE DOWNLOAD PERMISSION
    v_can_download :=
        private.has_permission(
            'documents.export'
        ) IS TRUE;
    -- D. SELECT AUTHORIZED DOCUMENTS ONLY
    WITH authorized_documents AS (
        SELECT
            d.id,
            d.created_at,
            jsonb_build_object(
                'id',
                d.id,
                'correspondence_id',
                d.correspondence_id,
                'document_group_id',
                d.document_group_id,
                'document_version',
                d.document_version,
                'document_kind',
                d.document_kind,
                'title',
                d.title,
                'provider',
                d.provider,
                'access_level',
                d.access_level,
                'original_file_name',
                d.original_file_name,
                'mime_type',
                d.mime_type,
                'file_size',
                d.file_size,
                'created_at',
                d.created_at,
                'correspondence_subject',
                c.subject,
                'registration_number',
                c.registration_number,
                'reference_number',
                c.reference_number,
                'direction',
                c.direction,
                'can_preview',
                TRUE,
                'can_download',
                v_can_download
            ) AS document_data
        FROM private.correspondence_documents AS d
        JOIN private.correspondence AS c
            ON c.id = d.correspondence_id
        WHERE
            private.correspondence_document_can_read(
                d,
                c
            ) IS TRUE
            AND (
                p_before_created_at IS NULL
                OR (d.created_at, d.id) <
                    (p_before_created_at, p_before_id)
            )
            AND (
                v_search IS NULL
                OR strpos(
                    lower(COALESCE(d.title, '')),
                    v_search
                ) > 0
                OR strpos(
                    lower(COALESCE(
                        d.original_file_name, ''
                    )),
                    v_search
                ) > 0
                OR strpos(
                    lower(COALESCE(c.subject, '')),
                    v_search
                ) > 0
                OR strpos(
                    lower(COALESCE(
                        c.registration_number, ''
                    )),
                    v_search
                ) > 0
                OR strpos(
                    lower(COALESCE(
                        c.reference_number, ''
                    )),
                    v_search
                ) > 0
            )
        ORDER BY
            d.created_at DESC,
            d.id DESC
        LIMIT (p_limit + 1)
    )
    SELECT COALESCE(
        jsonb_agg(
            document_data
            ORDER BY created_at DESC, id DESC
        ),
        '[]'::jsonb
    )
    INTO v_documents
    FROM authorized_documents;
    -- E. CURSOR PAGINATION
    v_has_more :=
        jsonb_array_length(v_documents) > p_limit;
    v_next_cursor := NULL;
    IF v_has_more THEN
        v_documents :=
            v_documents - p_limit;
        v_last :=
            v_documents -> (p_limit - 1);
        v_next_cursor :=
            jsonb_build_object(
                'created_at',
                v_last ->> 'created_at',
                'id',
                v_last ->> 'id'
            );
    END IF;
    -- F. RETURN SAFE DOCUMENT METADATA
    RETURN jsonb_build_object(
        'success',
        TRUE,
        'documents',
        v_documents,
        'has_more',
        v_has_more,
        'next_cursor',
        v_next_cursor
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.search_correspondence_documents(text,integer,timestamp with time zone,uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.search_correspondence_documents(text,integer,timestamp with time zone,uuid) TO authenticated;

DO $new_checks$
DECLARE
    r record;
    f record;
    function_oid oid;
    actual_hash text;
    authenticated_oid oid := 'authenticated'::regrole::oid;
BEGIN
    IF current_user <> 'postgres' THEN
        RAISE EXCEPTION 'RC: run through the authorized postgres SQL editor';
    END IF;
    FOR r IN SELECT * FROM (VALUES
        ('private.correspondence_can_read_for_workflow(private.correspondence)', '953eef13749e681a2b99b7032da6f8c5'::text, false),
        ('private.correspondence_document_can_read(private.correspondence_documents,private.correspondence)', 'eea7b16fa9b2e779f3e39caf6014c897'::text, false),
        ('private.correspondence_workflow_lock(uuid,text)', '8db639297d5291d60f646bd26e6635f4'::text, false),
        ('public.authorize_correspondence_document_access(uuid,uuid,text)', '1edd4d8d38510578677fb85c2078fc8f'::text, true),
        ('public.get_correspondence(uuid)', '785d88a24741053ff6acffc77f55694f'::text, true),
        ('public.get_correspondence_workflow(uuid)', '22cb79a558aaa40fb108e97ca32bf8ee'::text, true),
        ('public.list_correspondence(text,text,text,text,uuid,date,date,boolean,text,integer,timestamp with time zone,uuid)', 'b42217f0b4ed303a721690b6ba8bbd8e'::text, true),
        ('public.list_correspondence_documents(uuid)', 'bbd6882e0776d89e30efce42669cb53b'::text, true),
        ('public.list_correspondence_status_history(uuid,integer,timestamp with time zone,uuid)', '75e0dd4e70ed942d1c6389b7824c981d'::text, true),
        ('public.search_correspondence_documents(text,integer,timestamp with time zone,uuid)', '38e2596c9f8ab34c2d86c36d5282e4fa'::text, true),
        ('private.correspondence_outgoing_workflow_enabled()', 'ce1807681bf420fe07a9f2fae37c5a56'::text, false)
    ) AS manifest(signature, expected_hash, is_public)
    LOOP
        function_oid := to_regprocedure(r.signature);
        IF r.expected_hash IS NULL THEN
            IF function_oid IS NOT NULL THEN
                RAISE EXCEPTION 'RC: expected function absent: %', r.signature;
            END IF;
            CONTINUE;
        END IF;
        IF function_oid IS NULL THEN
            RAISE EXCEPTION 'RC: missing function: %', r.signature;
        END IF;
        SELECT p.proowner, p.proacl, p.prosecdef INTO STRICT f
        FROM pg_catalog.pg_proc p WHERE p.oid = function_oid;
        actual_hash := md5(btrim(regexp_replace(
            pg_get_functiondef(function_oid), '[[:space:]]+', ' ', 'g')));
        IF actual_hash IS DISTINCT FROM r.expected_hash THEN
            RAISE EXCEPTION 'RC: fingerprint mismatch for %; expected %, found %',
                r.signature, r.expected_hash, actual_hash;
        END IF;
        IF f.proowner <> 'postgres'::regrole::oid
            OR f.prosecdef IS DISTINCT FROM r.is_public THEN
            RAISE EXCEPTION 'RC: owner or security context mismatch: %', r.signature;
        END IF;
        IF has_function_privilege('anon', function_oid, 'EXECUTE')
           OR has_function_privilege('service_role', function_oid, 'EXECUTE')
           OR has_function_privilege('authenticated', function_oid, 'EXECUTE')
                IS DISTINCT FROM r.is_public
           OR EXISTS (
                SELECT 1 FROM aclexplode(COALESCE(f.proacl, acldefault('f', f.proowner))) a
                WHERE a.privilege_type = 'EXECUTE'
                  AND (a.grantee <> f.proowner
                       AND (NOT r.is_public OR a.grantee <> authenticated_oid
                            OR a.is_grantable OR a.grantor <> f.proowner))
           ) THEN
            RAISE EXCEPTION 'RC: unexpected EXECUTE grants: %', r.signature;
        END IF;
    END LOOP;
    IF private.correspondence_outgoing_workflow_enabled() IS DISTINCT FROM false THEN
        RAISE EXCEPTION 'RC: outgoing workflow gate must remain OFF';
    END IF;
    IF (SELECT count(*) FROM pg_catalog.pg_tables
        WHERE schemaname IN ('public','private')) <> 24
       OR EXISTS (SELECT 1 FROM pg_catalog.pg_tables
           WHERE schemaname IN ('public','private') AND NOT rowsecurity) THEN
        RAISE EXCEPTION 'RC: table or RLS baseline mismatch';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM storage.buckets b WHERE b.id = 'upp-documents'
          AND b.public IS FALSE AND b.file_size_limit = 10485760
          AND b.allowed_mime_types = ARRAY['application/pdf']::text[]
    ) THEN
        RAISE EXCEPTION 'RC: private document storage baseline mismatch';
    END IF;
END;
$new_checks$;

COMMIT;

-- Independent visible verification after commit. The gate is not altered.
WITH manifest(signature, expected_hash, is_public) AS (
    VALUES
        ('private.correspondence_can_read_for_workflow(private.correspondence)', '953eef13749e681a2b99b7032da6f8c5'::text, false),
        ('private.correspondence_document_can_read(private.correspondence_documents,private.correspondence)', 'eea7b16fa9b2e779f3e39caf6014c897'::text, false),
        ('private.correspondence_workflow_lock(uuid,text)', '8db639297d5291d60f646bd26e6635f4'::text, false),
        ('public.authorize_correspondence_document_access(uuid,uuid,text)', '1edd4d8d38510578677fb85c2078fc8f'::text, true),
        ('public.get_correspondence(uuid)', '785d88a24741053ff6acffc77f55694f'::text, true),
        ('public.get_correspondence_workflow(uuid)', '22cb79a558aaa40fb108e97ca32bf8ee'::text, true),
        ('public.list_correspondence(text,text,text,text,uuid,date,date,boolean,text,integer,timestamp with time zone,uuid)', 'b42217f0b4ed303a721690b6ba8bbd8e'::text, true),
        ('public.list_correspondence_documents(uuid)', 'bbd6882e0776d89e30efce42669cb53b'::text, true),
        ('public.list_correspondence_status_history(uuid,integer,timestamp with time zone,uuid)', '75e0dd4e70ed942d1c6389b7824c981d'::text, true),
        ('public.search_correspondence_documents(text,integer,timestamp with time zone,uuid)', '38e2596c9f8ab34c2d86c36d5282e4fa'::text, true),
        ('private.correspondence_outgoing_workflow_enabled()', 'ce1807681bf420fe07a9f2fae37c5a56'::text, false)
)
SELECT signature AS check_name,
       CASE WHEN md5(btrim(regexp_replace(
           pg_get_functiondef(to_regprocedure(signature)), '[[:space:]]+', ' ', 'g'
       ))) = expected_hash THEN 'PASS' ELSE 'FAIL' END AS result
FROM manifest
UNION ALL
SELECT 'Outgoing workflow gate remains OFF',
       CASE WHEN private.correspondence_outgoing_workflow_enabled() IS FALSE
            THEN 'PASS' ELSE 'FAIL' END;
