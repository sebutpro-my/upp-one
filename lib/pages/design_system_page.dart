import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import 'design_identity_page.dart';
import 'design_colors_page.dart';
import 'design_typography_page.dart';
import 'design_components_page.dart';
import 'design_form_page.dart';
import 'design_status_page.dart';

class DesignSystemPage extends StatelessWidget {
  const DesignSystemPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Design System'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 900,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(isDark),

                  const SizedBox(height: 24),

                  Text(
                    'Kategori Komponen',
                    style:
                        AppTypography.headingMedium(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Pusat rujukan komponen '
                    'antaramuka UPP ONE.',
                    style: AppTypography.bodyMedium(
                      isDark,
                    ).copyWith(
                      color: AppColors.secondaryText(
                        isDark,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  _buildCategories(context, isDark),

                  const SizedBox(height: 32),

                  const Divider(),

                  const SizedBox(height: 16),

                  Text(
                    'UPP ONE | Design System V1.0',
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Halaman rujukan pembangunan.',
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(
                      isDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            'UPP ONE',
            style: AppTypography.label(
              isDark,
            ).copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Design System',
            style: AppTypography.headingLarge(
              isDark,
            ).copyWith(
              color: Colors.white,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'Pusat rujukan identiti visual, '
            'komponen antaramuka dan '
            'piawaian reka bentuk UPP ONE.',
            style: AppTypography.bodyMedium(
              isDark,
            ).copyWith(
              color: const Color(0xFFA8B8CC),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              const Icon(
                Icons.layers_outlined,
                color: AppColors.gold,
                size: 20,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  'UPP ONE Design System V1.0',
                  style: AppTypography.label(
                    isDark,
                  ).copyWith(
                    color: AppColors.gold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategories(
    BuildContext context,
    bool isDark,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool useTwoColumns =
            constraints.maxWidth >= 320;

        final double itemWidth = useTwoColumns
            ? (constraints.maxWidth - 12) / 2
            : constraints.maxWidth;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildCategoryCard(
                title: 'Identiti Visual',
                description: 'Logo dan aset rasmi.',
                icon: Icons.image_outlined,
                isDark: isDark,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) =>
                          const DesignIdentityPage(),
                    ),
                  );
                },
              ),
            ),

            SizedBox(
  width: itemWidth,
  child: _buildCategoryCard(
    title: 'Sistem Warna',
    description:
        'Palet warna Light dan Dark.',
    icon: Icons.palette_outlined,
    isDark: isDark,
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              const DesignColorsPage(),
        ),
      );
    },
  ),
),

            SizedBox(
  width: itemWidth,
  child: _buildCategoryCard(
    title: 'Tipografi',
    description:
        'Font, tajuk dan teks.',
    icon: Icons.text_fields,
    isDark: isDark,
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              const DesignTypographyPage(),
        ),
      );
    },
  ),
),

            SizedBox(
  width: itemWidth,
  child: _buildCategoryCard(
    title: 'Butang dan Kad',
    description:
        'Komponen antaramuka.',
    icon: Icons.touch_app_outlined,
    isDark: isDark,
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              const DesignComponentsPage(),
        ),
      );
    },
  ),
),

            SizedBox(
  width: itemWidth,
  child: _buildCategoryCard(
    title: 'Komponen Borang',
    description:
        'Input dan pengesahan.',
    icon: Icons.edit_note,
    isDark: isDark,
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              const DesignFormPage(),
        ),
      );
    },
  ),
),

            SizedBox(
  width: itemWidth,
  child: _buildCategoryCard(
    title: 'Status dan Notifikasi',
    description:
        'Badge, makluman dan ralat.',
    icon: Icons.notifications_outlined,
    isDark: isDark,
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) =>
              const DesignStatusPage(),
        ),
      );
    },
  ),
),
          ],
        );
      },
    );
  }

  Widget _buildCategoryCard({
  required String title,
  required String description,
  required IconData icon,
  required bool isDark,
  VoidCallback? onTap,
}) {
  final bool isActive = onTap != null;

  return AppCard(
    onTap: onTap,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.secondarySurface(
              isDark,
            ),
            borderRadius:
                BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: AppColors.primary(isDark),
            size: 24,
          ),
        ),

        const SizedBox(height: 16),

        Text(
          title,
          style: AppTypography.bodyMedium(
            isDark,
          ).copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          description,
          style: AppTypography.bodySmall(
            isDark,
          ),
        ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: Text(
                isActive
                    ? 'Lihat komponen'
                    : 'Dalam integrasi',
                style: AppTypography.caption(
                  isDark,
                ).copyWith(
                  color: isActive
                      ? AppColors.primary(isDark)
                      : AppColors.secondaryText(
                          isDark,
                        ),
                  fontWeight: isActive
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
            ),

            Icon(
              isActive
                  ? Icons.chevron_right
                  : Icons.schedule_outlined,
              size: 16,
              color: isActive
                  ? AppColors.primary(isDark)
                  : AppColors.secondaryText(
                      isDark,
                    ),
            ),
          ],
        ),
      ],
    ),
  );
 }
}
