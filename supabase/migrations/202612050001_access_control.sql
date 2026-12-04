BEGIN;

-- ============================================
-- UPP ONE
-- Module 1.4H - Package H-C1
-- Access Control Database V1.0
-- ============================================


-- 1. SYSTEM ROLE CATALOG

CREATE TABLE public.access_roles (
  code TEXT PRIMARY KEY,

  label TEXT NOT NULL,

  description TEXT NOT NULL,

  created_at TIMESTAMPTZ NOT NULL
    DEFAULT NOW(),

  CONSTRAINT valid_access_role_code
    CHECK (
      code IN (
        'system_admin',
        'management',
        'unit_head',
        'technical_officer',
        'administration',
        'finance',
        'operational_support',
        'viewer'
      )
    )
);


-- 2. USER ACCESS PROFILES

CREATE TABLE public.user_access_profiles (
  user_id UUID PRIMARY KEY
    REFERENCES auth.users(id)
    ON DELETE CASCADE,

  status TEXT NOT NULL
    DEFAULT 'pending',

  created_at TIMESTAMPTZ NOT NULL
    DEFAULT NOW(),

  updated_at TIMESTAMPTZ NOT NULL
    DEFAULT NOW(),

  CONSTRAINT valid_user_access_status
    CHECK (
      status IN (
        'active',
        'inactive',
        'suspended',
        'pending'
      )
    )
);


-- 3. USER ROLE ASSIGNMENTS

CREATE TABLE public.user_role_assignments (
  user_id UUID NOT NULL
    REFERENCES public.user_access_profiles(user_id)
    ON DELETE CASCADE,

  role_code TEXT NOT NULL
    REFERENCES public.access_roles(code)
    ON DELETE RESTRICT,

  assigned_at TIMESTAMPTZ NOT NULL
    DEFAULT NOW(),

  PRIMARY KEY (user_id, role_code)
);


-- 4. ROLE CATALOG DATA

INSERT INTO public.access_roles (
  code,
  label,
  description
)
VALUES
(
  'system_admin',
  'Pentadbir Sistem',
  'Pengurusan akaun dan tetapan sistem.'
),
(
  'management',
  'Pengurusan',
  'Pemantauan dan penyeliaan pengurusan unit.'
),
(
  'unit_head',
  'Ketua Unit',
  'Penyelarasan kakitangan dan tugasan.'
),
(
  'technical_officer',
  'Pegawai Teknikal',
  'Pengurusan kerja teknikal dan projek.'
),
(
  'administration',
  'Pentadbiran',
  'Pengurusan surat, fail dan rekod pejabat.'
),
(
  'finance',
  'Kewangan',
  'Pengurusan rekod peruntukan dan kewangan.'
),
(
  'operational_support',
  'Sokongan Operasi',
  'Penghantaran surat dan tugasan sokongan.'
),
(
  'viewer',
  'Pemerhati',
  'Akses baca sahaja yang dibenarkan.'
);


-- 5. ROLE LOOKUP INDEX

CREATE INDEX user_role_assignments_role_idx
ON public.user_role_assignments(role_code);


-- 6. PROFILE UPDATE TIMESTAMP

CREATE FUNCTION public.set_access_profile_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

CREATE TRIGGER access_profile_updated_at
BEFORE UPDATE
ON public.user_access_profiles
FOR EACH ROW
EXECUTE FUNCTION
  public.set_access_profile_updated_at();

REVOKE ALL
ON FUNCTION public.set_access_profile_updated_at()
FROM PUBLIC, anon, authenticated;


-- 7. ENABLE ROW LEVEL SECURITY

ALTER TABLE public.access_roles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.user_access_profiles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.user_role_assignments
ENABLE ROW LEVEL SECURITY;


-- 8. REMOVE DEFAULT CLIENT PRIVILEGES

REVOKE ALL
ON TABLE public.access_roles
FROM PUBLIC, anon, authenticated;

REVOKE ALL
ON TABLE public.user_access_profiles
FROM PUBLIC, anon, authenticated;

REVOKE ALL
ON TABLE public.user_role_assignments
FROM PUBLIC, anon, authenticated;


-- 9. GRANT READ ONLY ACCESS

GRANT SELECT
ON TABLE public.access_roles
TO authenticated;

GRANT SELECT
ON TABLE public.user_access_profiles
TO authenticated;

GRANT SELECT
ON TABLE public.user_role_assignments
TO authenticated;


-- 10. ROLE CATALOG READ POLICY

CREATE POLICY access_roles_read_authenticated
ON public.access_roles
FOR SELECT
TO authenticated
USING (true);


-- 11. OWN PROFILE READ POLICY

CREATE POLICY access_profiles_read_own
ON public.user_access_profiles
FOR SELECT
TO authenticated
USING (
  user_id = (SELECT auth.uid())
);


-- 12. OWN ROLE ASSIGNMENTS READ POLICY

CREATE POLICY role_assignments_read_own
ON public.user_role_assignments
FOR SELECT
TO authenticated
USING (
  user_id = (SELECT auth.uid())
);


COMMIT;
