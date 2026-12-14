
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/responsive/app_breakpoints.dart';
import 'package:upp_one/core/responsive/app_responsive.dart';

void main() {
  group('Centralized Breakpoints', () {
    test('01 - Minimum supported width', () {
      expect(AppBreakpoints.minimumSupportedWidth, 320.0);
    });

    test('02 - Mobile breakpoint lower boundary', () {
      expect(AppBreakpoints.isMobile(320), isTrue);
    });

    test('03 - Mobile breakpoint upper boundary', () {
      expect(AppBreakpoints.isMobile(599.99), isTrue);
      expect(AppBreakpoints.isMobile(600), isFalse);
    });

    test('04 - Tablet breakpoint lower boundary', () {
      expect(AppBreakpoints.isTablet(600), isTrue);
    });

    test('05 - Tablet breakpoint upper boundary', () {
      expect(AppBreakpoints.isTablet(1023.99), isTrue);
      expect(AppBreakpoints.isTablet(1024), isFalse);
    });

    test('06 - Desktop breakpoint', () {
      expect(AppBreakpoints.isDesktop(1023.99), isFalse);
      expect(AppBreakpoints.isDesktop(1024), isTrue);
    });

    test('07 - Wide desktop breakpoint', () {
      expect(AppBreakpoints.isWideDesktop(1439.99), isFalse);
      expect(AppBreakpoints.isWideDesktop(1440), isTrue);
    });

    test('08 - Supported width validation', () {
      expect(AppBreakpoints.isSupported(319), isFalse);
      expect(AppBreakpoints.isSupported(320), isTrue);
      expect(AppBreakpoints.isSupported(1920), isTrue);
    });

    test('09 - Invalid supported widths', () {
      expect(AppBreakpoints.isSupported(-1), isFalse);
      expect(AppBreakpoints.isSupported(0), isFalse);
      expect(AppBreakpoints.isSupported(double.nan), isFalse);
      expect(
        AppBreakpoints.isSupported(double.infinity),
        isFalse,
      );
    });

    test('10 - Mobile screen classification', () {
      expect(
        AppBreakpoints.screenSize(390),
        AppScreenSize.mobile,
      );
    });

    test('11 - Tablet screen classification', () {
      expect(
        AppBreakpoints.screenSize(768),
        AppScreenSize.tablet,
      );
    });

    test('12 - Desktop screen classification', () {
      expect(
        AppBreakpoints.screenSize(1440),
        AppScreenSize.desktop,
      );
    });
  });

  group('Responsive Layout Utilities', () {
    test('13 - Mobile page padding', () {
      expect(AppResponsive.pagePadding(390), 16.0);
    });

    test('14 - Tablet page padding', () {
      expect(AppResponsive.pagePadding(768), 24.0);
    });

    test('15 - Desktop page padding', () {
      expect(AppResponsive.pagePadding(1440), 32.0);
    });

    test('16 - Mobile section spacing', () {
      expect(AppResponsive.sectionSpacing(390), 12.0);
    });

    test('17 - Tablet section spacing', () {
      expect(AppResponsive.sectionSpacing(768), 16.0);
    });

    test('18 - Desktop section spacing', () {
      expect(AppResponsive.sectionSpacing(1440), 24.0);
    });

    test('19 - Single column dashboard', () {
      expect(AppResponsive.dashboardColumns(320), 1);
      expect(AppResponsive.dashboardColumns(599.99), 1);
    });

    test('20 - Two column dashboard', () {
      expect(AppResponsive.dashboardColumns(600), 2);
      expect(AppResponsive.dashboardColumns(899.99), 2);
    });

    test('21 - Three column dashboard', () {
      expect(AppResponsive.dashboardColumns(900), 3);
      expect(AppResponsive.dashboardColumns(1199.99), 3);
    });

    test('22 - Four column dashboard', () {
      expect(AppResponsive.dashboardColumns(1200), 4);
      expect(AppResponsive.dashboardColumns(1920), 4);
    });

    test('23 - Invalid dashboard content widths', () {
      expect(AppResponsive.dashboardColumns(0), 1);
      expect(AppResponsive.dashboardColumns(-100), 1);
      expect(AppResponsive.dashboardColumns(double.nan), 1);
      expect(
        AppResponsive.dashboardColumns(double.infinity),
        1,
      );
    });

    test('24 - Single column form', () {
      expect(AppResponsive.formColumns(320), 1);
      expect(AppResponsive.formColumns(719.99), 1);
    });

    test('25 - Two column form', () {
      expect(AppResponsive.formColumns(720), 2);
      expect(AppResponsive.formColumns(1024), 2);
    });

    test('26 - Invalid form content widths', () {
      expect(AppResponsive.formColumns(0), 1);
      expect(AppResponsive.formColumns(-100), 1);
      expect(AppResponsive.formColumns(double.nan), 1);
      expect(
        AppResponsive.formColumns(double.infinity),
        1,
      );
    });

    test('27 - Content width constraint', () {
      expect(AppResponsive.constrainedContentWidth(390), 390);
      expect(AppResponsive.constrainedContentWidth(1600), 1600);
      expect(AppResponsive.constrainedContentWidth(1920), 1600);
    });

    test('28 - Form width constraint', () {
      expect(AppResponsive.constrainedFormWidth(390), 390);
      expect(AppResponsive.constrainedFormWidth(720), 720);
      expect(AppResponsive.constrainedFormWidth(1024), 720);
    });

    test('29 - Invalid constrained content widths', () {
      expect(AppResponsive.constrainedContentWidth(0), 0);
      expect(AppResponsive.constrainedContentWidth(-1), 0);
      expect(
        AppResponsive.constrainedContentWidth(double.nan),
        0,
      );
      expect(
        AppResponsive.constrainedContentWidth(double.infinity),
        0,
      );
    });

    test('30 - Invalid constrained form widths', () {
      expect(AppResponsive.constrainedFormWidth(0), 0);
      expect(AppResponsive.constrainedFormWidth(-1), 0);
      expect(
        AppResponsive.constrainedFormWidth(double.nan),
        0,
      );
      expect(
        AppResponsive.constrainedFormWidth(double.infinity),
        0,
      );
    });
  });

  group('Responsive Navigation Policy', () {
    test('31 - Mobile permanent sidebar disabled', () {
      expect(
        AppResponsive.showPermanentSidebar(390),
        isFalse,
      );
    });

    test('32 - Tablet permanent sidebar disabled', () {
      expect(
        AppResponsive.showPermanentSidebar(768),
        isFalse,
      );
    });

    test('33 - Desktop permanent sidebar enabled', () {
      expect(
        AppResponsive.showPermanentSidebar(1024),
        isTrue,
      );
    });

    test('34 - Mobile bottom navigation enabled', () {
      expect(
        AppResponsive.showBottomNavigation(390),
        isTrue,
      );
    });

    test('35 - Tablet bottom navigation enabled', () {
      expect(
        AppResponsive.showBottomNavigation(768),
        isTrue,
      );
    });

    test('36 - Desktop bottom navigation disabled', () {
      expect(
        AppResponsive.showBottomNavigation(1024),
        isFalse,
      );
    });

    test('37 - Navigation breakpoint consistency', () {
      for (final width in <double>[
        320,
        390,
        599.99,
        600,
        768,
        1023.99,
        1024,
        1440,
        1920,
      ]) {
        expect(
          AppResponsive.showPermanentSidebar(width),
          isNot(AppResponsive.showBottomNavigation(width)),
        );
      }
    });
  });
}
