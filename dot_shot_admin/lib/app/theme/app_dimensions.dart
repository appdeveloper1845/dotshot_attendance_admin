import 'package:flutter/material.dart';

/// Centralized dimensions, paddings, and breakpoints.
class AppDimensions {
  AppDimensions._();

  // Responsive Breakpoints
  static const double mobileBreakpoint = 600.0;
  static const double tabletBreakpoint = 1024.0;

  // Sidebar Dimensions
  static const double desktopSidebarWidth = 240.0;
  static const double tabletSidebarWidth = 72.0;
  static const double headerHeight = 72.0;
  static const double mobileBottomNavHeight = 64.0;

  // Spacing
  static const double space2 = 2.0;
  static const double space4 = 4.0;
  static const double space6 = 6.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  // Border Radii
  static const double radiusSmall = 6.0;
  static const double radiusMedium = 10.0;
  static const double radiusLarge = 14.0;
  static const double radiusXLarge = 20.0;
  static const double radiusFull = 999.0;

  static final BorderRadius roundedSmall = BorderRadius.circular(radiusSmall);
  static final BorderRadius roundedMedium = BorderRadius.circular(radiusMedium);
  static final BorderRadius roundedLarge = BorderRadius.circular(radiusLarge);
  static final BorderRadius roundedXLarge = BorderRadius.circular(radiusXLarge);
  static final BorderRadius roundedFull = BorderRadius.circular(radiusFull);

  // Content Max Width
  static const double maxContentWidth = 1440.0;
}
