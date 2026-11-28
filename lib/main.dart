import 'package:material_ui/material_ui.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_typography.dart';

void main() {
  runApp(const MyApp());
}

class AppAssets {
  static const String logoPrimary =
      'assets/logos/logo_primary.png';

  static const String logoWhite =
      'assets/logos/logo_white.PNG';

  static const String logoHorizontal =
      'assets/logos/logo_horizontal.png';

  static const String logoHorizontalWhite =
      'assets/logos/logo_horizontal_white.png';

  static const String logoMonogram =
      'assets/logos/logo_monogram.png';

  static const String logoMonogramWhite =
      'assets/logos/logo_monogram_white.png';
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _isDarkMode = false;

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UPP ONE',
      debugShowCheckedModeBanner: false,
      themeMode:
          _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: AppTypography.bodyFont,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.navy,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor:
            AppColors.lightBackground,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        fontFamily: AppTypography.bodyFont,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.gold,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor:
            AppColors.darkBackground,
      ),
      home: LogoPreviewPage(
        isDarkMode: _isDarkMode,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class LogoPreviewPage extends StatelessWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const LogoPreviewPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  Widget build(BuildContext context) {
    final Color textColor =
    AppColors.primaryText(isDarkMode);

    final Color surfaceColor =
    AppColors.surface(isDarkMode);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text(
          'UPP ONE',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('theme_toggle'),
            tooltip: isDarkMode
                ? 'Light Mode'
                : 'Dark Mode',
            onPressed: onToggleTheme,
            icon: Icon(
              isDarkMode
                  ? Icons.light_mode
                  : Icons.dark_mode,
              color: AppColors.gold,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 600,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),

                  Text(
                    'PENGUJIAN IDENTITI VISUAL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: textColor,
                      fontSize: 12,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 24),

                  Image.asset(
                    isDarkMode
                        ? AppAssets.logoWhite
                        : AppAssets.logoPrimary,
                    key: const Key('main_logo'),
                    height: 240,
                    fit: BoxFit.contain,
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'Satu Sistem. Satu Pusat Data.\n'
                    'Satu Pengurusan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius:
                            BorderRadius.circular(20),
                      ),
                      child: Text(
                        isDarkMode
                            ? 'DARK MODE'
                            : 'LIGHT MODE',
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  _buildLogoCard(
                    title: 'Logo Horizontal',
                    asset: isDarkMode
                        ? AppAssets.logoHorizontalWhite
                        : AppAssets.logoHorizontal,
                    height: 100,
                    surfaceColor: surfaceColor,
                    textColor: textColor,
                  ),

                  const SizedBox(height: 16),

                  _buildLogoCard(
                    title: 'Logo Monogram',
                    asset: isDarkMode
                        ? AppAssets.logoMonogramWhite
                        : AppAssets.logoMonogram,
                    height: 120,
                    surfaceColor: surfaceColor,
                    textColor: textColor,
                  ),

                  const SizedBox(height: 32),

                  Text(
                    'UPP ONE | Modul 1.1E',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: textColor,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Halaman Pengujian Aset Logo',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: textColor,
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

  Widget _buildLogoCard({
    required String title,
    required String asset,
    required double height,
    required Color surfaceColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: AppTypography.headingFont,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          Image.asset(
            asset,
            height: height,
            fit: BoxFit.contain,
          ),
        ],
      ),
    );
  }
}
