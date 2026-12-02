import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_logo.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      backgroundColor:
          AppColors.background(isDark),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      constraints.maxHeight > 48
                          ? constraints.maxHeight - 48
                          : 0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 460,
                    ),
                    child: Column(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      children: [
                        _buildIdentity(isDark),

                        const SizedBox(height: 40),

                        _buildLoading(isDark),

                        const SizedBox(height: 48),

                        _buildFooter(isDark),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildIdentity(bool isDark) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        const AppLogo(
          type: AppLogoType.primary,
          height: 220,
          imageKey: Key('splash_logo'),
        ),

        const SizedBox(height: 24),

        Text(
          'Unit Pembangunan dan '
          'Penyelenggaraan',
          textAlign: TextAlign.center,
          style: AppTypography.headingSmall(
            isDark,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Jabatan Agama Islam Negeri Johor',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium(
            isDark,
          ).copyWith(
            color: AppColors.secondaryText(
              isDark,
            ),
          ),
        ),

        const SizedBox(height: 24),

        Center(
          child: Container(
            width: 48,
            height: 3,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius:
                  BorderRadius.circular(4),
            ),
          ),
        ),

        const SizedBox(height: 24),

        Text(
          'Satu Sistem. Satu Pusat Data. '
          'Satu Pengurusan.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium(
            isDark,
          ).copyWith(
            color: AppColors.secondaryText(
              isDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoading(bool isDark) {
    return Column(
      children: [
        SizedBox(
          width: 30,
          height: 30,
          child: CircularProgressIndicator(
            key: const Key('splash_loading'),
            strokeWidth: 3,
            color: AppColors.primary(isDark),
            backgroundColor:
                AppColors.secondarySurface(
              isDark,
            ),
            semanticsLabel:
                'Memulakan sistem',
          ),
        ),

        const SizedBox(height: 16),

        Text(
          'Memulakan sistem...',
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall(
            isDark,
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(bool isDark) {
    return Column(
      children: [
        Text(
          'UPP ONE | V1.0',
          textAlign: TextAlign.center,
          style: AppTypography.caption(
            isDark,
          ).copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Sistem Pengurusan Dalaman UPP JAINJ',
          textAlign: TextAlign.center,
          style: AppTypography.caption(
            isDark,
          ),
        ),
      ],
    );
  }
}
