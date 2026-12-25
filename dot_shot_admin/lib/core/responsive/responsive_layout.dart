import 'package:flutter/material.dart';
import 'screen_type.dart';

class ResponsiveLayout extends StatelessWidget {
  final Widget Function(BuildContext context) desktop;
  final Widget Function(BuildContext context)? tablet;
  final Widget Function(BuildContext context) mobile;

  const ResponsiveLayout({
    super.key,
    required this.desktop,
    this.tablet,
    required this.mobile,
  });

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveBreakpoints.getScreenType(context);

    switch (screenType) {
      case ScreenType.desktop:
        return desktop(context);
      case ScreenType.tablet:
        return tablet != null ? tablet!(context) : desktop(context);
      case ScreenType.mobile:
        return mobile(context);
    }
  }
}
