import 'package:flutter/material.dart';
import '../../app/theme/app_dimensions.dart';

enum ScreenType { mobile, tablet, desktop }

class ResponsiveBreakpoints {
  ResponsiveBreakpoints._();

  static ScreenType getScreenType(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < AppDimensions.mobileBreakpoint) {
      return ScreenType.mobile;
    } else if (width <= AppDimensions.tabletBreakpoint) {
      return ScreenType.tablet;
    } else {
      return ScreenType.desktop;
    }
  }

  static bool isMobile(BuildContext context) =>
      getScreenType(context) == ScreenType.mobile;

  static bool isTablet(BuildContext context) =>
      getScreenType(context) == ScreenType.tablet;

  static bool isDesktop(BuildContext context) =>
      getScreenType(context) == ScreenType.desktop;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width <= AppDimensions.tabletBreakpoint;
}
