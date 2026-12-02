import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/main.dart';
import 'package:upp_one/core/theme/app_typography.dart';
import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_logo.dart';

List<String> displayedLogoAssets(
  WidgetTester tester,
) {
  return tester
      .widgetList<Image>(
        find.byType(Image, skipOffstage: false),
      )
      .map((image) => image.image)
      .whereType<AssetImage>()
      .map((image) => image.assetName)
      .toList();
}

void main() {
  testWidgets('UPP ONE application startup',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.text('UPP ONE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE default light mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    expect(find.text('LIGHT MODE'), findsOneWidget);

    final Image logo = tester.widget<Image>(
      find.byKey(const Key('main_logo')),
    );

    expect(
      (logo.image as AssetImage).assetName,
      AppAssets.logoPrimary,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE switch to dark mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );
    await tester.pumpAndSettle();

    expect(find.text('DARK MODE'), findsOneWidget);

    final Image logo = tester.widget<Image>(
      find.byKey(const Key('main_logo')),
    );

    expect(
      (logo.image as AssetImage).assetName,
      AppAssets.logoWhite
    );
        
    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE return to light mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    final toggle =
        find.byKey(const Key('theme_toggle'));

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('DARK MODE'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('LIGHT MODE'), findsOneWidget);

    final Image logo = tester.widget<Image>(
      find.byKey(const Key('main_logo')),
    );

    expect(
      (logo.image as AssetImage).assetName,
      AppAssets.logoPrimary,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE all light mode logos',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    final images = displayedLogoAssets(tester);

    expect(images, contains('assets/logos/logo_primary.png'));
    expect(images, contains('assets/logos/logo_horizontal.png'));
    expect(images, contains('assets/logos/logo_monogram.png'));

    expect(images, isNot(contains('assets/logos/logo_white.PNG')));
    expect(
      images,
      isNot(contains('assets/logos/logo_horizontal_white.png')),
    );
    expect(
      images,
      isNot(contains('assets/logos/logo_monogram_white.png')),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE all dark mode logos',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );
    await tester.pumpAndSettle();

    final images = displayedLogoAssets(tester);

    expect(images, contains(AppAssets.logoWhite));
    expect(
      images,
      contains(AppAssets.logoHorizontalWhite),
    );
    expect(
      images,
      contains(AppAssets.logoMonogramWhite),
    );

    expect(images, isNot(contains(AppAssets.logoPrimary)));
    expect(
      images,
      isNot(contains(AppAssets.logoHorizontal)),
    );
    expect(
      images,
      isNot(contains(AppAssets.logoMonogram)),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE repeated theme switching',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    final toggle =
        find.byKey(const Key('theme_toggle'));

    for (int i = 0; i < 3; i++) {
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.text('DARK MODE'), findsOneWidget);

      final darkImages = displayedLogoAssets(tester);

      expect(darkImages, contains(AppAssets.logoWhite));
      expect(
        darkImages,
        contains(AppAssets.logoHorizontalWhite),
      );
      expect(
        darkImages,
        contains(AppAssets.logoMonogramWhite),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.text('LIGHT MODE'), findsOneWidget);

      final lightImages = displayedLogoAssets(tester);

      expect(lightImages, contains(AppAssets.logoPrimary));
      expect(
        lightImages,
        contains(AppAssets.logoHorizontal),
      );
      expect(
        lightImages,
        contains(AppAssets.logoMonogram),
      );

      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('UPP ONE Inter light mode font',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );

    expect(
      app.theme!.textTheme.bodyMedium!.fontFamily,
      AppTypography.bodyFont,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE Inter dark mode font',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );

    await tester.pumpAndSettle();

    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );

    expect(app.themeMode, ThemeMode.dark);

    expect(
      app.darkTheme!.textTheme.bodyMedium!.fontFamily,
      AppTypography.bodyFont,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('UPP ONE Plus Jakarta Sans headings',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    final headings = [
      'UPP ONE',
      'PENGUJIAN IDENTITI VISUAL',
      'Logo Horizontal',
      'Logo Monogram',
    ];

    for (final heading in headings) {
      final Text text = tester.widget<Text>(
        find.text(heading),
      );

      expect(
        text.style?.fontFamily,
        AppTypography.headingFont,
      );
    }

    expect(tester.takeException(), isNull);
  });
  test('UPP ONE light theme configuration', () {
    final theme = AppTheme.light;

    expect(theme.brightness, Brightness.light);
    expect(
      theme.colorScheme.primary,
      AppColors.navy,
    );
    expect(
      theme.scaffoldBackgroundColor,
      AppColors.lightBackground,
    );
    expect(
      theme.colorScheme.surface,
      AppColors.lightSurface,
    );
    expect(
      theme.colorScheme.onSurface,
      AppColors.lightPrimaryText,
    );
  });

  test('UPP ONE dark theme configuration', () {
    final theme = AppTheme.dark;

    expect(theme.brightness, Brightness.dark);
    expect(
      theme.colorScheme.primary,
      AppColors.gold,
    );
    expect(
      theme.scaffoldBackgroundColor,
      AppColors.darkBackground,
    );
    expect(
      theme.colorScheme.surface,
      AppColors.darkSurface,
    );
    expect(
      theme.colorScheme.onSurface,
      AppColors.darkPrimaryText,
    );
  });

  test('UPP ONE central theme typography', () {
    final themes = [
      AppTheme.light,
      AppTheme.dark,
    ];

    for (final theme in themes) {
      expect(
        theme.textTheme.headlineLarge!.fontFamily,
        AppTypography.headingFont,
      );
      expect(
        theme.textTheme.bodyMedium!.fontFamily,
        AppTypography.bodyFont,
      );
      expect(
        theme.textTheme.headlineLarge!.fontSize,
        26,
      );
      expect(
        theme.textTheme.bodyMedium!.fontSize,
        14,
      );
    }
  });

  testWidgets('UPP ONE adaptive theme integration',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    final scaffold = find.byType(Scaffold);

    ThemeData currentTheme() {
      return Theme.of(tester.element(scaffold));
    }

    expect(
      currentTheme().brightness,
      Brightness.light,
    );
    expect(
      currentTheme().colorScheme.primary,
      AppColors.navy,
    );

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );
    await tester.pumpAndSettle();

    expect(
      currentTheme().brightness,
      Brightness.dark,
    );
    expect(
      currentTheme().colorScheme.primary,
      AppColors.gold,
    );

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );
    await tester.pumpAndSettle();

    expect(
      currentTheme().brightness,
      Brightness.light,
    );
    expect(
      currentTheme().colorScheme.primary,
      AppColors.navy,
    );

    expect(tester.takeException(), isNull);
  });
  test('UPP ONE adaptive logo asset mapping', () {
    expect(
      AppLogo.assetFor(AppLogoType.primary, false),
      AppAssets.logoPrimary,
    );
    expect(
      AppLogo.assetFor(AppLogoType.primary, true),
      AppAssets.logoWhite,
    );
    expect(
      AppLogo.assetFor(AppLogoType.horizontal, false),
      AppAssets.logoHorizontal,
    );
    expect(
      AppLogo.assetFor(AppLogoType.horizontal, true),
      AppAssets.logoHorizontalWhite,
    );
    expect(
      AppLogo.assetFor(AppLogoType.monogram, false),
      AppAssets.logoMonogram,
    );
    expect(
      AppLogo.assetFor(AppLogoType.monogram, true),
      AppAssets.logoMonogramWhite,
    );
  });

  test('UPP ONE primary logo size normalization', () {
    expect(
      AppLogo.visualHeight(
        AppLogoType.primary, false, 240,
      ),
      240,
    );

    expect(
      AppLogo.visualHeight(
        AppLogoType.primary, true, 240,
      ),
      closeTo(221, 0.001),
    );

    expect(
      AppLogo.visualHeight(
        AppLogoType.primary, true, 120,
      ),
      closeTo(110.5, 0.001),
    );
  });

  test('UPP ONE secondary logo sizes preserved', () {
    for (final type in [
      AppLogoType.horizontal,
      AppLogoType.monogram,
    ]) {
      expect(
        AppLogo.visualHeight(type, false, 120),
        120,
      );
      expect(
        AppLogo.visualHeight(type, true, 120),
        120,
      );
    }
  });

  testWidgets('UPP ONE reusable logo components',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(showDesignPreview: true));
    await tester.pumpAndSettle();

    expect(
      find.byType(AppLogo),
      findsNWidgets(3),
    );

    Image primaryLogo() {
      return tester.widget<Image>(
        find.byKey(const Key('main_logo')),
      );
    }

    expect(primaryLogo().height, 240);

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byType(AppLogo),
      findsNWidgets(3),
    );

    expect(
      primaryLogo().height,
      closeTo(221, 0.001),
    );

    await tester.tap(
      find.byKey(const Key('theme_toggle')),
    );
    await tester.pumpAndSettle();

    expect(primaryLogo().height, 240);
    expect(tester.takeException(), isNull);
  });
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
