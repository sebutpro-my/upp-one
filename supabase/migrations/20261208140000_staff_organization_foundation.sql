
-- ============================================
-- UPP ONE
-- MODULE 1.5A-4B
-- STAFF & ORGANIZATION FOUNDATION
-- PERMANENT DATABASE MIGRATION
-- ============================================

BEGIN;

-- ============================================
-- 01. ORGANIZATION POSITIONS
-- ============================================

CREATE TABLE public.organization_positions (

    code text PRIMARY KEY,

    label text NOT NULL,

    sort_order integer NOT NULL UNIQUE,

    is_active boolean NOT NULL DEFAULT true,

    created_at timestamptz
        NOT NULL DEFAULT now(),

    CONSTRAINT organization_positions_code_check
        CHECK (code ~ '^[a-z][a-z0-9_]*$'),

    CONSTRAINT organization_positions_label_check
        CHECK (label ~ '[^[:space:]]'),

    CONSTRAINT organization_positions_sort_check
        CHECK (sort_order > 0)

);

-- ============================================
-- 02. STAFF PROFILES
-- ============================================

CREATE TABLE public.staff_profiles (

    user_id uuid PRIMARY KEY,

    full_name text NOT NULL,

    display_name text,

    position_code text NOT NULL,

    position_grade text,

    official_email text,

    phone_number text,

    avatar_path text,

    supervisor_user_id uuid,

    created_at timestamptz
        NOT NULL DEFAULT now(),

    updated_at timestamptz
        NOT NULL DEFAULT now(),

    CONSTRAINT staff_profiles_user_fkey
        FOREIGN KEY (user_id)
        REFERENCES public.user_access_profiles(user_id)
        ON DELETE CASCADE,

    CONSTRAINT staff_profiles_position_fkey
        FOREIGN KEY (position_code)
        REFERENCES public.organization_positions(code)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,

    CONSTRAINT staff_profiles_supervisor_fkey
        FOREIGN KEY (supervisor_user_id)
        REFERENCES public.staff_profiles(user_id)
        ON DELETE SET NULL,

    CONSTRAINT staff_profiles_name_check
        CHECK (
            char_length(full_name) <= 200
            AND full_name ~ '[^[:space:]]'
        ),

    CONSTRAINT staff_profiles_display_name_check
        CHECK (
            display_name IS NULL
            OR (
                char_length(display_name) <= 100
                AND display_name ~ '[^[:space:]]'
            )
        ),

    CONSTRAINT staff_profiles_grade_check
        CHECK (
            position_grade IS NULL
            OR (
                char_length(position_grade) <= 30
                AND position_grade ~ '[^[:space:]]'
            )
        ),

    CONSTRAINT staff_profiles_email_check
        CHECK (
            official_email IS NULL
            OR (
                char_length(official_email) <= 254
                AND official_email ~
                    '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
            )
        ),

    CONSTRAINT staff_profiles_phone_check
        CHECK (
            phone_number IS NULL
            OR (
                char_length(phone_number) <= 30
                AND phone_number ~
                    '^[+]?[0-9][0-9 ()-]*$'
            )
        ),

    CONSTRAINT staff_profiles_avatar_check
        CHECK (
            avatar_path IS NULL
            OR (
                char_length(avatar_path) <= 500
                AND avatar_path ~ '[^[:space:]]'
            )
        ),

    CONSTRAINT staff_profiles_supervisor_check
        CHECK (
            supervisor_user_id IS NULL
            OR supervisor_user_id <> user_id
        )

);

-- ============================================
-- 03. STAFF SUPERVISION AREAS
-- ============================================

CREATE TABLE public.staff_supervision_areas (

    id uuid PRIMARY KEY
        DEFAULT gen_random_uuid(),

    user_id uuid NOT NULL,

    area_name text NOT NULL,

    created_at timestamptz
        NOT NULL DEFAULT now(),

    CONSTRAINT staff_supervision_areas_user_fkey
        FOREIGN KEY (user_id)
        REFERENCES public.staff_profiles(user_id)
        ON DELETE CASCADE,

    CONSTRAINT staff_supervision_areas_name_check
        CHECK (
            char_length(area_name) <= 150
            AND area_name = btrim(area_name)
            AND area_name ~ '[^[:space:]]'
        )

);

-- ============================================
-- 04. INDEXES
-- ============================================

CREATE INDEX staff_profiles_position_idx
ON public.staff_profiles(position_code);

CREATE INDEX staff_profiles_supervisor_idx
ON public.staff_profiles(supervisor_user_id);

CREATE UNIQUE INDEX staff_supervision_areas_unique_idx
ON public.staff_supervision_areas(
    user_id,
    lower(area_name)
);

-- ============================================
-- 05. POSITION CATALOG
-- ============================================

INSERT INTO public.organization_positions
    (code, label, sort_order)

VALUES
    ('ppp', 'Penolong Pengarah Pembangunan', 10),
    ('jurutera', 'Jurutera', 20),
    ('pj', 'Penolong Jurutera', 30),
    ('ptk', 'Pembantu Teknikal/Kemahiran', 40),
    ('pt', 'Kerani/Pembantu Tadbir', 50),
    ('ps', 'Penghantar Surat/Pembantu Am', 60),
    ('pk', 'Pembantu Kewangan', 70);

-- ============================================
-- 06. EXPLICIT ROW LEVEL SECURITY
-- ============================================

ALTER TABLE public.organization_positions
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.staff_profiles
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.staff_supervision_areas
    ENABLE ROW LEVEL SECURITY;

-- ============================================
-- 07. CLIENT PRIVILEGES
-- ============================================

REVOKE ALL PRIVILEGES ON TABLE
    public.organization_positions,
    public.staff_profiles,
    public.staff_supervision_areas
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE
    public.organization_positions,
    public.staff_profiles,
    public.staff_supervision_areas
TO authenticated;

-- ============================================
-- 08. RESTRICTIVE SESSION POLICIES
-- ============================================

CREATE POLICY session_isolation_required
ON public.organization_positions
AS RESTRICTIVE
FOR ALL
TO authenticated
USING (
    (SELECT private.is_authorized_session())
    IS TRUE
)
WITH CHECK (
    (SELECT private.is_authorized_session())
    IS TRUE
);

CREATE POLICY session_isolation_required
ON public.staff_profiles
AS RESTRICTIVE
FOR ALL
TO authenticated
USING (
    (SELECT private.is_authorized_session())
    IS TRUE
)
WITH CHECK (
    (SELECT private.is_authorized_session())
    IS TRUE
);

CREATE POLICY session_isolation_required
ON public.staff_supervision_areas
AS RESTRICTIVE
FOR ALL
TO authenticated
USING (
    (SELECT private.is_authorized_session())
    IS TRUE
)
WITH CHECK (
    (SELECT private.is_authorized_session())
    IS TRUE
);

-- ============================================
-- 09. PERMISSIVE READ POLICIES
-- ============================================

CREATE POLICY organization_positions_read_eligible
ON public.organization_positions
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (
    (SELECT private.is_access_eligible())
    IS TRUE
);

CREATE POLICY staff_profiles_read_authorized
ON public.staff_profiles
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (

    (SELECT private.is_access_eligible())
    IS TRUE

    AND

    (
        user_id = (SELECT auth.uid())

        OR

        (
            SELECT private.has_permission(
                'accounts.manage'
            )
        ) IS TRUE
    )

);

CREATE POLICY staff_supervision_areas_read_authorized
ON public.staff_supervision_areas
AS PERMISSIVE
FOR SELECT
TO authenticated
USING (

    (SELECT private.is_access_eligible())
    IS TRUE

    AND

    (
        user_id = (SELECT auth.uid())

        OR

        (
            SELECT private.has_permission(
                'accounts.manage'
            )
        ) IS TRUE
    )

);

-- ============================================
-- 10. PERMANENT MIGRATION COMMIT
-- ============================================

COMMIT;
