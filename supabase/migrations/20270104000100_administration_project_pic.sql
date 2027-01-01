-- UPP ONE | Pentadbiran boleh ditetapkan sebagai PIC projek.
-- Hanya private.project_pic_eligible diubah. 154 kebenaran peranan, akses
-- Kewangan dan data projek TIDAK berubah. PIC Pentadbiran tidak boleh
-- memperakukan tuntutan, merekod APK atau mengisi unjuran.
BEGIN;
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF (SELECT md5(regexp_replace(prosrc, '\s+', '', 'g')) FROM pg_catalog.pg_proc
      WHERE oid = to_regprocedure('private.project_pic_eligible(uuid)'))
     IS DISTINCT FROM '7d3281349414e81c6b0e16361dbbb4e1' THEN
    RAISE EXCEPTION 'PIC rule differs from reviewed source; stop for review';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION private.project_pic_eligible(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $fn$
  SELECT COALESCE(EXISTS (
      SELECT 1 FROM public.staff_profiles s JOIN public.user_access_profiles u ON u.user_id = s.user_id
      WHERE s.user_id = p_user AND u.status = 'active')
    AND private.task_user_has_permission(p_user, 'projects.view')
    AND (private.task_user_has_permission(p_user, 'projects.update')
      OR EXISTS (SELECT 1 FROM public.user_role_assignments a
        WHERE a.user_id = p_user AND a.role_code = 'administration')), false);
$fn$;

DO $verify$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    IF has_function_privilege(r, 'private.project_pic_eligible(uuid)', 'EXECUTE') THEN
      RAISE EXCEPTION 'Unexpected function privilege: %', r;
    END IF;
  END LOOP;
  IF (SELECT count(*) FROM public.role_permission_assignments) <> 154 THEN RAISE EXCEPTION 'RBAC baseline changed'; END IF;
END;
$verify$;
COMMIT;
SELECT 'PIC PENTADBIRAN DIBENARKAN' AS result;
