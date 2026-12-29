-- Read-only; STAGING/PRODUCTION after E2 migration.
SELECT
  to_regprocedure('public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)') IS NOT NULL AS history_rpc_exists,
  has_function_privilege('authenticated','public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)','EXECUTE') AS authenticated_execute,
  has_function_privilege('anon','public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)','EXECUTE') AS anon_execute,
  has_function_privilege('service_role','public.list_my_completed_correspondence_assignments(integer,timestamptz,uuid)','EXECUTE') AS service_role_execute,
  (SELECT enabled FROM private.unit_head_appointment_gate WHERE singleton) AS appointment_gate_enabled,
  (SELECT count(*) FROM public.access_roles) AS total_roles,
  (SELECT count(*) FROM public.access_permissions) AS total_permissions,
  (SELECT count(*) FROM public.role_permission_assignments) AS total_role_permissions;
SELECT n.nspname AS schema_name,p.proname AS function_name,
       md5(p.prosrc) AS source_hash
FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='private' AND p.proname IN (
    'correspondence_can_read','correspondence_can_read_file','correspondence_require_access',
    'correspondence_workflow_lock','correspondence_pic_eligible','correspondence_can_read_for_workflow'))
OR (n.nspname='public' AND p.proname IN ('dispatch_correspondence','update_correspondence_assignment'))
ORDER BY n.nspname,p.proname;
