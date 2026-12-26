import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/responsive/screen_type.dart';

class StatCard extends StatefulWidget {
  final String title;
  final String value;
  final String? subtext;
  final Color? subtextColor;
  final IconData icon;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    this.subtext,
    this.subtextColor,
    required this.icon,
    this.onTap,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final isTablet = ResponsiveBreakpoints.isTablet(context);
    final isDesktop = !isMobile && !isTablet;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = _isHovered
        ? AppColors.primary.withValues(alpha: 0.5)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final cardPadding = isMobile ? 12.0 : (isTablet ? 14.0 : 15.0);

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0.0, _isHovered ? -3.0 : 0.0, 0.0),
        constraints: BoxConstraints(
          minHeight: isMobile ? 96 : (isTablet ? 116 : 124),
        ),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: isMobile ? AppDimensions.roundedMedium : AppDimensions.roundedLarge,
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            if (_isHovered)
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Decorative subtle watermark in bottom-right corner
            Positioned(
              right: isMobile ? -10 : -15,
              bottom: isMobile ? -15 : -20,
              child: Container(
                width: isMobile ? 65 : 90,
                height: isMobile ? 65 : 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0xFF161F32).withValues(alpha: 0.5)
                      : const Color(0xFFF1F5F9),
                ),
              ),
            ),

            // Content
            Padding(
              padding: EdgeInsets.all(cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: isDesktop ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
                mainAxisSize: isDesktop ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  // Top row: Title and Icon
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: AppTextStyles.body(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                            weight: FontWeight.w500,
                          ).copyWith(
                            fontSize: isMobile ? 12 : 13.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: isMobile ? 32 : 36,
                        height: isMobile ? 32 : 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF26190D), // dark orange container
                          borderRadius: AppDimensions.roundedMedium,
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          widget.icon,
                          size: isMobile ? 16 : 19,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: isMobile ? 6 : (isDesktop ? 6 : 10)),

                  // Middle row: Big Value
                  Text(
                    widget.value,
                    style: AppTextStyles.statNumber(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ).copyWith(
                      fontSize: isMobile ? 22 : (isTablet ? 25 : 26),
                    ),
                  ),

                  SizedBox(height: isMobile ? 3 : (isDesktop ? 3 : 5)),

                  // Bottom row: Subtext
                  if (widget.subtext != null)
                    Text(
                      widget.subtext!,
                      style: AppTextStyles.bodySmall(
                        color: widget.subtextColor ??
                            (isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted),
                        weight: FontWeight.w500,
                      ).copyWith(
                        fontSize: isMobile ? 10.5 : 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
