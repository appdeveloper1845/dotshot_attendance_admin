import 'dart:convert';
import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import 'shimmer_loading.dart';

class EmployeeAvatar extends StatelessWidget {
  final String initials;
  final String? photoUrl;
  final double size;
  final Color? backgroundColor;
  final Color? textColor;
  final BorderRadius? borderRadius;
  final bool isCircle;

  const EmployeeAvatar({
    super.key,
    required this.initials,
    this.photoUrl,
    this.size = 36,
    this.backgroundColor,
    this.textColor,
    this.borderRadius,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveRadius = isCircle
        ? BorderRadius.circular(size / 2)
        : (borderRadius ?? AppDimensions.roundedMedium);

    final defaultBgColor = isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFF1F5F9);

    final defaultBorderColor = isDark
        ? const Color(0xFF334155).withValues(alpha: 0.6)
        : const Color(0xFFCBD5E1).withValues(alpha: 0.8);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultBgColor,
        borderRadius: effectiveRadius,
        border: Border.all(
          color: defaultBorderColor,
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: effectiveRadius,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    final cleanUrl = photoUrl?.trim();
    if (cleanUrl == null || cleanUrl.isEmpty) {
      return _buildInitials();
    }

    // 1. Network image (HTTP / HTTPS / Firebase Storage download URL)
    if (cleanUrl.startsWith('http://') || cleanUrl.startsWith('https://')) {
      return Image.network(
        cleanUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return ShimmerLoading(
            child: Container(
              width: size,
              height: size,
              color: isDark ? const Color(0xFF1E283D) : const Color(0xFFCBD5E1),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildInitials();
        },
      );
    }

    // 2. Data URL or raw base64 string
    if (cleanUrl.startsWith('data:image') ||
        (cleanUrl.length > 200 && !cleanUrl.startsWith('/'))) {
      try {
        final commaIdx = cleanUrl.indexOf(',');
        final base64String = commaIdx != -1 ? cleanUrl.substring(commaIdx + 1) : cleanUrl;
        final bytes = base64Decode(base64String.replaceAll(RegExp(r'\s+'), ''));
        return Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => _buildInitials(),
        );
      } catch (_) {
        return _buildInitials();
      }
    }

    // 3. Local file path (when not running on web)
    if (!kIsWeb) {
      try {
        final file = File(cleanUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) => _buildInitials(),
          );
        }
      } catch (_) {
        // Fallback to initials
      }
    }

    return _buildInitials();
  }

  Widget _buildInitials() {
    final displayText = initials.trim().isNotEmpty ? initials.trim() : 'EM';
    return Center(
      child: Text(
        displayText,
        style: AppTextStyles.caption(
          color: textColor ?? AppColors.primary,
          weight: FontWeight.w700,
        ).copyWith(
          fontSize: size * 0.38,
        ),
      ),
    );
  }
}
