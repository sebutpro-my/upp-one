-- Bacaan sahaja. Jangkaan: 2, 12, true, true, true, 8, 56, 154.
WITH f AS (
  SELECT p.oid FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.proname IN ('list_tasks','get_task_summary','get_task',
    'list_task_assignees','create_task','update_task','reassign_task','update_task_progress',
    'submit_task','review_task','cancel_task','add_task_note'))
SELECT
  (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
   WHERE n.nspname = 'private' AND c.relname IN ('tasks','task_events') AND c.relrowsecurity) AS tables_with_rls,
  (SELECT count(*) FROM f) AS rpc_count,
  (SELECT bool_and(has_function_privilege('authenticated', oid, 'EXECUTE')) FROM f) AS authenticated_allowed,
  (SELECT bool_and(NOT has_function_privilege('anon', oid, 'EXECUTE')) FROM f) AS anon_denied,
  (SELECT bool_and(NOT has_function_privilege('service_role', oid, 'EXECUTE')) FROM f) AS service_role_denied,
  (SELECT count(*) FROM public.access_roles) AS roles,
  (SELECT count(*) FROM public.access_permissions) AS permissions,
  (SELECT count(*) FROM public.role_permission_assignments) AS role_permissions;
