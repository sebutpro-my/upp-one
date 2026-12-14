
import 'app_breakpoints.dart';

class AppResponsive {
  AppResponsive._();

  static const double mobilePadding = 16.0;
  static const double tabletPadding = 24.0;
  static const double desktopPadding = 32.0;

  static const double mobileSpacing = 12.0;
  static const double tabletSpacing = 16.0;
  static const double desktopSpacing = 24.0;

  static const double maximumContentWidth = 1600.0;
  static const double maximumFormWidth = 720.0;

  static double pagePadding(double width) {
    if (AppBreakpoints.isDesktop(width)) {
      return desktopPadding;
    }

    if (AppBreakpoints.isTablet(width)) {
      return tabletPadding;
    }

    return mobilePadding;
  }

  static double sectionSpacing(double width) {
    if (AppBreakpoints.isDesktop(width)) {
      return desktopSpacing;
    }

    if (AppBreakpoints.isTablet(width)) {
      return tabletSpacing;
    }

    return mobileSpacing;
  }

  static int dashboardColumns(double contentWidth) {
    if (!contentWidth.isFinite || contentWidth <= 0) {
      return 1;
    }

    if (contentWidth >= 1200) {
      return 4;
    }

    if (contentWidth >= 900) {
      return 3;
    }

    if (contentWidth >= 600) {
      return 2;
    }

    return 1;
  }

  static int formColumns(double contentWidth) {
    if (!contentWidth.isFinite || contentWidth <= 0) {
      return 1;
    }

    return contentWidth >= 720 ? 2 : 1;
  }

  static double constrainedContentWidth(
    double availableWidth,
  ) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return 0.0;
    }

    return availableWidth > maximumContentWidth
        ? maximumContentWidth
        : availableWidth;
  }

  static double constrainedFormWidth(
    double availableWidth,
  ) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return 0.0;
    }

    return availableWidth > maximumFormWidth
        ? maximumFormWidth
        : availableWidth;
  }

  static bool showPermanentSidebar(double width) {
    return AppBreakpoints.isDesktop(width);
  }

  static bool showBottomNavigation(double width) {
    return !AppBreakpoints.isDesktop(width);
  }
}
