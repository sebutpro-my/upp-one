import 'package:material_ui/material_ui.dart';

enum AppLogoType {
  primary,
  horizontal,
  monogram,
}

/// Official UPP ONE adaptive logo component.
class AppLogo extends StatelessWidget {
  final AppLogoType type;
  final double height;
  final double? width;
  final Key? imageKey;
  
  const AppLogo({
    super.key,
    this.type = AppLogoType.primary,
    this.height = 120,
    this.width,
    this.imageKey,
  });

  static String assetFor(
    AppLogoType type,
    bool isDark,
  ) {
    switch (type) {
      case AppLogoType.primary:
        return isDark
            ? 'assets/logos/logo_white.PNG'
            : 'assets/logos/logo_primary.png';

      case AppLogoType.horizontal:
        return isDark
            ? 'assets/logos/logo_horizontal_white.png'
            : 'assets/logos/logo_horizontal.png';

      case AppLogoType.monogram:
        return isDark
            ? 'assets/logos/logo_monogram_white.png'
            : 'assets/logos/logo_monogram.png';
    }
  }

  static double visualHeight(
    AppLogoType type,
    bool isDark,
    double height,
  ) {
    if (type == AppLogoType.primary && isDark) {
      return height * (221 / 240);
    }

    return height;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: height,
      width: width,
      child: Center(
        child: Image.asset(
          assetFor(type, isDark),
          key: imageKey,
          height: visualHeight(type, isDark, height),
          width: width,
          fit: BoxFit.contain,
          semanticLabel: 'UPP ONE',
        ),
      ),
    );
  }
}
