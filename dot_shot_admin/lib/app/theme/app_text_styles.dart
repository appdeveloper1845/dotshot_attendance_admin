import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized typography: Manrope for headings, Inter for body/UI.
class AppTextStyles {
  AppTextStyles._();

  // Headings (Manrope)
  static TextStyle display({Color? color, FontWeight weight = FontWeight.w700}) {
    return GoogleFonts.manrope(
      fontSize: 32,
      fontWeight: weight,
      color: color,
      letterSpacing: -0.5,
      height: 1.2,
    );
  }

  static TextStyle h1({Color? color, FontWeight weight = FontWeight.w700}) {
    return GoogleFonts.manrope(
      fontSize: 24,
      fontWeight: weight,
      color: color,
      letterSpacing: -0.3,
      height: 1.25,
    );
  }

  static TextStyle h2({Color? color, FontWeight weight = FontWeight.w600}) {
    return GoogleFonts.manrope(
      fontSize: 18,
      fontWeight: weight,
      color: color,
      letterSpacing: -0.2,
      height: 1.3,
    );
  }

  static TextStyle h3({Color? color, FontWeight weight = FontWeight.w600}) {
    return GoogleFonts.manrope(
      fontSize: 15,
      fontWeight: weight,
      color: color,
      letterSpacing: -0.1,
      height: 1.35,
    );
  }

  // Body & UI (Inter)
  static TextStyle body({
    Color? color,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
  }) {
    return GoogleFonts.inter(
      fontSize: 14,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  static TextStyle bodyMedium({
    Color? color,
    FontWeight weight = FontWeight.w500,
  }) {
    return GoogleFonts.inter(
      fontSize: 14,
      fontWeight: weight,
      color: color,
      height: 1.4,
    );
  }

  static TextStyle bodySmall({
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) {
    return GoogleFonts.inter(
      fontSize: 12,
      fontWeight: weight,
      color: color,
      height: 1.4,
    );
  }

  static TextStyle caption({
    Color? color,
    FontWeight weight = FontWeight.w500,
    bool uppercase = false,
  }) {
    return GoogleFonts.inter(
      fontSize: 11,
      fontWeight: weight,
      color: color,
      letterSpacing: uppercase ? 0.8 : 0.2,
      height: 1.3,
    );
  }

  static TextStyle button({
    Color? color,
    FontWeight weight = FontWeight.w600,
  }) {
    return GoogleFonts.inter(
      fontSize: 13,
      fontWeight: weight,
      color: color,
      letterSpacing: 0.1,
      height: 1.2,
    );
  }

  // Stat numbers (Display / Stat cards)
  static TextStyle statNumber({
    Color? color,
    FontWeight weight = FontWeight.w700,
  }) {
    return GoogleFonts.manrope(
      fontSize: 28,
      fontWeight: weight,
      color: color,
      letterSpacing: -0.5,
      height: 1.1,
    );
  }
}
