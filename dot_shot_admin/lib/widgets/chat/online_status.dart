import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';

class OnlineStatusDot extends StatelessWidget {
  final bool isOnline;
  final double size;
  final bool showBorder;
  final Color? borderColor;

  const OnlineStatusDot({
    super.key,
    required this.isOnline,
    this.size = 10,
    this.showBorder = true,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBorderColor = isDark ? AppColors.darkCard : AppColors.lightCard;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isOnline ? AppColors.success : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(
                color: borderColor ?? defaultBorderColor,
                width: 1.5,
              )
            : null,
        boxShadow: isOnline
            ? [
                BoxShadow(
                  color: AppColors.success.withValues(alpha: 0.4),
                  blurRadius: 4,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }
}

class OnlineStatusBadge extends StatelessWidget {
  final bool isOnline;
  final String statusText;
  final double dotSize;

  const OnlineStatusBadge({
    super.key,
    required this.isOnline,
    required this.statusText,
    this.dotSize = 8,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        OnlineStatusDot(
          isOnline: isOnline,
          size: dotSize,
          showBorder: false,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            statusText,
            style: AppTextStyles.caption(
              color: isOnline
                  ? AppColors.success
                  : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
              weight: isOnline ? FontWeight.w600 : FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
