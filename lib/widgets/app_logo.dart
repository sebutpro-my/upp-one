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

  const AppLogo({
    super.key,
    this.type = AppLogoType.primary,
    this.height = 120,
    this.width,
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

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    return Image.asset(
      assetFor(type, isDark),
      height: height,
      width: width,
      fit: BoxFit.contain,
      semanticLabel: 'UPP ONE',
    );
  }
}
