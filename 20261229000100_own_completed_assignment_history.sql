-- UPP ONE E2: own completion receipts only; no parent/document joins.
-- No role, permission, existing function, RLS, or gate changes.
BEGIN;
CREATE FUNCTION public.list_my_completed_correspondence_assignments(
    p_limit integer DEFAULT 20,
    p_before_created_at timestamptz DEFAULT NULL,
    p_before_id uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
    actor uuid;
    result jsonb;
BEGIN
    actor := private.correspondence_require_access('correspondence.update');
    IF private.has_role('technical_officer') IS NOT TRUE
       OR private.correspondence_pic_eligible(actor) IS NOT TRUE THEN
        RAISE EXCEPTION 'Assignment history denied' USING ERRCODE = '42501';
    END IF;
    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
       OR ((p_before_created_at IS NULL) <> (p_before_id IS NULL))
       OR (p_before_created_at IS NOT NULL AND NOT pg_catalog.isfinite(p_before_created_at)) THEN
        RAISE EXCEPTION 'Invalid history filter' USING ERRCODE = '22023';
    END IF;
    WITH page AS (
        SELECT a.id, a.closed_at, a.created_at, a.due_date, a.resolution_notes
        FROM private.correspondence_assignments a
        WHERE a.assignee_user_id = actor AND a.closed_by = actor
          AND a.status = 'completed' AND a.closed_at IS NOT NULL
          AND (p_before_created_at IS NULL OR
               (a.closed_at, a.id) < (p_before_created_at, p_before_id))
        ORDER BY a.closed_at DESC, a.id DESC LIMIT (p_limit + 1)
    ), shown AS (
        SELECT * FROM page ORDER BY closed_at DESC, id DESC LIMIT p_limit
    )
    SELECT pg_catalog.jsonb_build_object(
        'items', COALESCE((SELECT pg_catalog.jsonb_agg(
            pg_catalog.jsonb_build_object(
                'assignment_id', s.id,
                'assigned_at', s.created_at,
                'completed_at', s.closed_at,
                'due_date', s.due_date,
                'resolution_notes', s.resolution_notes
            ) ORDER BY s.closed_at DESC, s.id DESC) FROM shown s), '[]'::jsonb),
        'has_more', (SELECT count(*) > p_limit FROM page),
        'next_cursor', CASE WHEN (SELECT count(*) > p_limit FROM page)
            THEN (SELECT pg_catalog.jsonb_build_object('created_at', closed_at, 'id', id)
                  FROM shown ORDER BY closed_at, id LIMIT 1) END
    ) INTO result;
    RETURN result;
END;
$function$;

REVOKE ALL ON FUNCTION public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)
    FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)
    TO authenticated;
COMMIT;
