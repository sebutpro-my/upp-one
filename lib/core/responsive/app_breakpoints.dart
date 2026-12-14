
enum AppScreenSize {
  mobile,
  tablet,
  desktop,
}

class AppBreakpoints {
  AppBreakpoints._();

  static const double minimumSupportedWidth = 320.0;

  static const double tablet = 600.0;
  static const double desktop = 1024.0;
  static const double wideDesktop = 1440.0;

  static bool isMobile(double width) {
    return width < tablet;
  }

  static bool isTablet(double width) {
    return width >= tablet && width < desktop;
  }

  static bool isDesktop(double width) {
    return width >= desktop;
  }

  static bool isWideDesktop(double width) {
    return width >= wideDesktop;
  }

  static bool isSupported(double width) {
    return width.isFinite &&
        width >= minimumSupportedWidth;
  }

  static AppScreenSize screenSize(double width) {
    if (isDesktop(width)) {
      return AppScreenSize.desktop;
    }

    if (isTablet(width)) {
      return AppScreenSize.tablet;
    }

    return AppScreenSize.mobile;
  }
}
