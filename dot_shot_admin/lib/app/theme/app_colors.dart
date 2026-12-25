import 'package:flutter/material.dart';

/// Centralized color tokens for DOTSHOT Digital Admin.
class AppColors {
  AppColors._();

  // Primary Accent (Orange)
  static const Color primary = Color(0xFFFF7A00);
  static const Color primaryHover = Color(0xFFFF8500);
  static const Color primaryDark = Color(0xFFE06500);
  static const Color primaryTint = Color(0x1AFF7A00); // ~10% opacity
  static const Color primaryBorder = Color(0x4DFF7A00); // ~30% opacity

  // Dark Theme Palette (Matching screenshots: very dark navy / black)
  static const Color darkBackground = Color(0xFF0B0F19);
  static const Color darkSidebar = Color(0xFF0D121F);
  static const Color darkCard = Color(0xFF101726);
  static const Color darkCardHover = Color(0xFF141D30);
  static const Color darkBorder = Color(0xFF1E283D);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF64748B);
  static const Color darkInputFill = Color(0xFF0D121F);

  // Light Theme Palette (Clean, modern SaaS)
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSidebar = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardHover = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);
  static const Color lightTextMuted = Color(0xFF94A3B8);
  static const Color lightInputFill = Color(0xFFF1F5F9);

  // Status Colors
  static const Color success = Color(0xFF10B981); // Emerald Green
  static const Color successTint = Color(0x1A10B981);
  static const Color warning = Color(0xFFF59E0B); // Amber / Orange
  static const Color warningTint = Color(0x1AF59E0B);
  static const Color error = Color(0xFFEF4444); // Red
  static const Color errorTint = Color(0x1AEF4444);
  static const Color info = Color(0xFF3B82F6); // Blue
  static const Color infoTint = Color(0x1A3B82F6);

  // Attendance Status Colors (as shown in reference screenshots)
  static const Color present = Color(0xFF10B981); // Emerald Green
  static const Color presentTint = Color(0x1A10B981);
  static const Color halfDay = Color(0xFFF59E0B); // Amber / Orange
  static const Color halfDayTint = Color(0x1AF59E0B);
  static const Color absent = Color(0xFFEF4444); // Red
  static const Color absentTint = Color(0x1AEF4444);
  static const Color weekOff = Color(0xFFEF4444); // Red per requirements
  static const Color weekOffTint = Color(0x1AEF4444);
  static const Color leave = Color(0xFF8B5CF6); // Purple
  static const Color leaveTint = Color(0x1A8B5CF6);

  // Admin Leave Colors
  static const Color officeLeave = Color(0xFF06B6D4); // Cyan / Teal
  static const Color officeLeaveTint = Color(0x1A06B6D4);
  static const Color publicHoliday = Color(0xFF10B981); // Emerald Green
  static const Color publicHolidayTint = Color(0x1A10B981);
  static const Color emergencyLeave = Color(0xFFF43F5E); // Rose / Crimson
  static const Color emergencyLeaveTint = Color(0x1AF43F5E);
  static const Color customLeave = Color(0xFFA855F7); // Violet / Purple
  static const Color customLeaveTint = Color(0x1AA855F7);

  // Avatar / Tag Backgrounds
  static const Color avatarBg = Color(0xFF1E2638);
  static const Color avatarText = Color(0xFFFF7A00);
}
