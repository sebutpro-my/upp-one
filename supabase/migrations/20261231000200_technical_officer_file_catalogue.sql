-- UPP ONE | Katalog fail untuk Pegawai Teknikal (baca sahaja).
-- Pegawai Teknikal mencipta surat keluar dan perlu memilih nombor fail AKTIF.
-- Hanya private.correspondence_can_read_file diubah. Surat, PDF, peranan,
-- kebenaran, pendaftaran fail dan pengubahan fail tidak berubah.
BEGIN;
SET LOCAL lock_timeout = '10s';
SELECT pg_catalog.pg_advisory_xact_lock(15002001::bigint);

DO $preflight$
BEGIN
  IF (SELECT md5(regexp_replace(prosrc, '\s+', '', 'g')) FROM pg_catalog.pg_proc
      WHERE oid = to_regprocedure('private.correspondence_can_read_file(private.file_references)'))
     IS DISTINCT FROM '7ab969fed9fcb1fdd2f9e154ad388dc8' THEN
    RAISE EXCEPTION 'File visibility rule differs from reviewed source; stop for review';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION private.correspondence_can_read_file(p_row private.file_references) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $fn$
 SELECT COALESCE(private.has_permission('correspondence.view') IS TRUE AND (
   private.has_role('administration') IS TRUE OR p_row.created_by=auth.uid()
   OR (p_row.is_active AND private.has_role('technical_officer') IS TRUE
       AND private.has_permission('correspondence.create') IS TRUE)
   OR EXISTS (SELECT 1 FROM private.correspondence c WHERE c.file_reference_id=p_row.id
     AND private.correspondence_can_read(c))
 ),false);
$fn$;

DO $verify$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    IF has_function_privilege(r, 'private.correspondence_can_read_file(private.file_references)', 'EXECUTE') THEN
      RAISE EXCEPTION 'Unexpected function privilege: %', r;
    END IF;
  END LOOP;
END;
$verify$;
COMMIT;
SELECT 'PEMBETULAN KATALOG FAIL DIPASANG' AS result;
