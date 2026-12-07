-- ============================================
-- UPP ONE
-- Module: H-E3B-2
-- Seed Approved Access Permissions
-- ============================================
--
-- Approved Flutter permission matrix:
-- 8 user roles
-- 154 role-permission assignments
-- 56 unique permission codes
-- 11 access modules
--
-- This migration seeds the catalog only.
-- No user or role assignments are changed.
-- Client access remains restricted.
-- ============================================

BEGIN;

-- Prevent concurrent catalog modifications.

LOCK TABLE public.access_permissions
    IN ACCESS EXCLUSIVE MODE;

-- Ensure the catalog is empty before seeding.

DO $precheck$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM public.access_permissions
    ) THEN

        RAISE EXCEPTION
            'Permission catalog is not empty. '
            'Migration aborted.';

    END IF;

END;
$precheck$;

-- ============================================
-- INSERT APPROVED PERMISSION CATALOG
-- ============================================

INSERT INTO public.access_permissions (
    code,
    module_code,
    action_code,
    description
)

SELECT
    module_code || '.' || action_code,
    module_code,
    action_code,
    description

FROM (

    VALUES

    -- ========================================
    -- 01. DASHBOARD
    -- Total: 1
    -- ========================================

    (
        'dashboard',
        'view',
        'Melihat maklumat Dashboard.'
    ),

    -- ========================================
    -- 02. CORRESPONDENCE
    -- Total: 8
    -- ========================================

    (
        'correspondence',
        'view',
        'Melihat rekod surat menyurat.'
    ),
    (
        'correspondence',
        'create',
        'Mencipta rekod surat menyurat.'
    ),
    (
        'correspondence',
        'update',
        'Mengemas kini rekod surat menyurat.'
    ),
    (
        'correspondence',
        'assign',
        'Menetapkan tindakan dan PIC surat.'
    ),
    (
        'correspondence',
        'review',
        'Menyemak rekod surat menyurat.'
    ),
    (
        'correspondence',
        'approve',
        'Meluluskan surat mengikut bidang kuasa.'
    ),
    (
        'correspondence',
        'archive',
        'Mengarkib rekod surat menyurat.'
    ),
    (
        'correspondence',
        'export',
        'Mengeksport rekod surat yang dibenarkan.'
    ),

    -- ========================================
    -- 03. DOCUMENTS
    -- Total: 9
    -- ========================================

    (
        'documents',
        'view',
        'Melihat fail dan dokumen.'
    ),
    (
        'documents',
        'create',
        'Mencipta rekod fail dan dokumen.'
    ),
    (
        'documents',
        'update',
        'Mengemas kini fail dan dokumen.'
    ),
    (
        'documents',
        'assign',
        'Menetapkan tindakan berkaitan dokumen.'
    ),
    (
        'documents',
        'review',
        'Menyemak fail dan dokumen.'
    ),
    (
        'documents',
        'approve',
        'Meluluskan dokumen mengikut bidang kuasa.'
    ),
    (
        'documents',
        'archive',
        'Mengarkib fail dan dokumen.'
    ),
    (
        'documents',
        'export',
        'Mengeksport dokumen yang dibenarkan.'
    ),
    (
        'documents',
        'manage',
        'Mengurus fail dan dokumen dalam skop dibenarkan.'
    ),

    -- ========================================
    -- 04. TASKS
    -- Total: 6
    -- ========================================

    (
        'tasks',
        'view',
        'Melihat rekod tugasan.'
    ),
    (
        'tasks',
        'create',
        'Mencipta tugasan.'
    ),
    (
        'tasks',
        'update',
        'Mengemas kini rekod tugasan.'
    ),
    (
        'tasks',
        'assign',
        'Mengagihkan tugasan kepada kakitangan.'
    ),
    (
        'tasks',
        'review',
        'Menyemak pelaksanaan tugasan.'
    ),
    (
        'tasks',
        'approve',
        'Meluluskan tugasan mengikut bidang kuasa.'
    ),

    -- ========================================
    -- 05. PROJECTS
    -- Total: 7
    -- ========================================

    (
        'projects',
        'view',
        'Melihat rekod projek dan kontrak.'
    ),
    (
        'projects',
        'create',
        'Mencipta rekod projek dan kontrak.'
    ),
    (
        'projects',
        'update',
        'Mengemas kini rekod projek dan kontrak.'
    ),
    (
        'projects',
        'assign',
        'Menetapkan PIC atau tindakan projek.'
    ),
    (
        'projects',
        'review',
        'Menyemak rekod projek dan kontrak.'
    ),
    (
        'projects',
        'approve',
        'Meluluskan projek mengikut bidang kuasa.'
    ),
    (
        'projects',
        'export',
        'Mengeksport rekod projek yang dibenarkan.'
    ),

    -- ========================================
    -- 06. FINANCE
    -- Total: 6
    -- ========================================

    (
        'finance',
        'view',
        'Melihat maklumat kewangan.'
    ),
    (
        'finance',
        'create',
        'Mencipta rekod kewangan.'
    ),
    (
        'finance',
        'update',
        'Mengemas kini rekod kewangan dalam skop dibenarkan.'
    ),
    (
        'finance',
        'review',
        'Menyemak rekod kewangan.'
    ),
    (
        'finance',
        'approve',
        'Meluluskan rekod kewangan mengikut bidang kuasa.'
    ),
    (
        'finance',
        'export',
        'Mengeksport rekod kewangan yang dibenarkan.'
    ),

    -- ========================================
    -- 07. ACTIVITIES
    -- Total: 5
    -- ========================================

    (
        'activities',
        'view',
        'Melihat aktiviti unit.'
    ),
    (
        'activities',
        'create',
        'Mencipta rekod aktiviti unit.'
    ),
    (
        'activities',
        'update',
        'Mengemas kini rekod aktiviti unit.'
    ),
    (
        'activities',
        'review',
        'Menyemak rekod aktiviti unit.'
    ),
    (
        'activities',
        'approve',
        'Meluluskan aktiviti mengikut bidang kuasa.'
    ),

    -- ========================================
    -- 08. REPORTS
    -- Total: 6
    -- ========================================

    (
        'reports',
        'view',
        'Melihat laporan.'
    ),
    (
        'reports',
        'create',
        'Mencipta rekod laporan.'
    ),
    (
        'reports',
        'update',
        'Mengemas kini laporan.'
    ),
    (
        'reports',
        'review',
        'Menyemak laporan.'
    ),
    (
        'reports',
        'approve',
        'Meluluskan laporan mengikut bidang kuasa.'
    ),
    (
        'reports',
        'export',
        'Mengeksport laporan yang dibenarkan.'
    ),

    -- ========================================
    -- 09. ACCOUNTS
    -- Total: 4
    -- ========================================

    (
        'accounts',
        'view',
        'Melihat maklumat akaun yang dibenarkan.'
    ),
    (
        'accounts',
        'create',
        'Mendaftarkan akaun melalui mekanisme terkawal.'
    ),
    (
        'accounts',
        'update',
        'Mengemas kini akaun melalui mekanisme terkawal.'
    ),
    (
        'accounts',
        'manage',
        'Mengurus akaun melalui mekanisme terkawal.'
    ),

    -- ========================================
    -- 10. SETTINGS
    -- Total: 2
    -- ========================================

    (
        'settings',
        'view',
        'Melihat tetapan yang dibenarkan.'
    ),
    (
        'settings',
        'manage',
        'Mengurus tetapan dalam bidang kuasa dibenarkan.'
    ),

    -- ========================================
    -- 11. AUDIT
    -- Total: 2
    -- ========================================

    (
        'audit',
        'view',
        'Melihat rekod audit yang dibenarkan.'
    ),
    (
        'audit',
        'export',
        'Mengeksport rekod audit yang dibenarkan.'
    )

) AS approved (
    module_code,
    action_code,
    description
);

-- ============================================
-- VERIFY CATALOG BEFORE COMMIT
-- ============================================

DO $verify$
DECLARE

    v_total integer;

    v_modules integer;

    v_case record;

BEGIN

    SELECT COUNT(*)
    INTO v_total
    FROM public.access_permissions;

    IF v_total <> 56 THEN

        RAISE EXCEPTION
            'Expected 56 permissions, found %',
            v_total;

    END IF;

    SELECT COUNT(DISTINCT module_code)
    INTO v_modules
    FROM public.access_permissions;

    IF v_modules <> 11 THEN

        RAISE EXCEPTION
            'Expected 11 modules, found %',
            v_modules;

    END IF;

    FOR v_case IN

        SELECT *
        FROM (
            VALUES
                ('dashboard', 1),
                ('correspondence', 8),
                ('documents', 9),
                ('tasks', 6),
                ('projects', 7),
                ('finance', 6),
                ('activities', 5),
                ('reports', 6),
                ('accounts', 4),
                ('settings', 2),
                ('audit', 2)
        ) AS expected (
            module_code,
            expected_count
        )

    LOOP

        IF (
            SELECT COUNT(*)
            FROM public.access_permissions AS p
            WHERE p.module_code =
                v_case.module_code
        ) <> v_case.expected_count

        THEN

            RAISE EXCEPTION
                'Incorrect count for module: %',
                v_case.module_code;

        END IF;

    END LOOP;

    IF EXISTS (
        SELECT 1
        FROM public.access_permissions
        WHERE action_code = 'restore'
    ) THEN

        RAISE EXCEPTION
            'Unapproved restore permission found';

    END IF;

    RAISE NOTICE
        'Approved permission catalog: 56 records';

END;
$verify$;

COMMIT;
