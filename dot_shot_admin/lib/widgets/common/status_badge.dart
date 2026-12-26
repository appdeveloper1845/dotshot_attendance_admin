import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';

enum BadgeStyle { dot, pill }

class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final BadgeStyle style;

  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.style = BadgeStyle.dot,
  });

  factory StatusBadge.fromStatus(String status, {BadgeStyle style = BadgeStyle.dot}) {
    final lower = status.toLowerCase().trim();
    switch (lower) {
      case 'present':
      case 'full day':
      case 'working':
      case 'active':
      case 'approved':
      case 'completed':
      case 'submitted':
        return StatusBadge(
          label: status,
          color: AppColors.present,
          style: style,
        );
      case 'half day':
      case 'half-day':
      case 'on break':
      case 'pending':
      case 'in progress':
        return StatusBadge(
          label: status,
          color: AppColors.halfDay,
          style: style,
        );
      case 'forgot checkout':
      case 'forgot-checkout':
      case 'auto checkout':
        return StatusBadge(
          label: status,
          color: AppColors.warning,
          style: style,
        );
      case 'absent':
      case 'inactive':
      case 'rejected':
      case 'missing':
        return StatusBadge(
          label: status,
          color: AppColors.absent,
          style: style,
        );
      case 'week off':
      case 'sunday':
        return StatusBadge(
          label: status,
          color: AppColors.weekOff,
          style: style,
        );
      case 'leave':
      case 'on leave':
      case 'approved leave':
        return StatusBadge(
          label: status,
          color: AppColors.leave,
          style: style,
        );
      case 'checked out':
        return StatusBadge(
          label: status,
          color: AppColors.info,
          style: style,
        );
      default:
        return StatusBadge(
          label: status,
          color: AppColors.darkTextMuted,
          style: style,
        );
    }
  }

  factory StatusBadge.faceId(String faceIdStatus) {
    final isRegistered = faceIdStatus.toLowerCase() == 'registered';
    return StatusBadge(
      label: isRegistered ? 'Registered' : 'Pending',
      color: isRegistered ? AppColors.success : AppColors.warning,
      style: BadgeStyle.pill,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (style == BadgeStyle.pill) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: color.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.caption(
                  color: color,
                  weight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    // Dot style
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 4,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: AppTextStyles.bodySmall(
              color: color,
              weight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
