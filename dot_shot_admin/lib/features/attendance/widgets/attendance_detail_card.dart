import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/attendance_record.dart';
import '../controllers/attendance_controller.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/status_badge.dart';

class AttendanceDetailCard extends StatelessWidget {
  final AttendanceRecord? record;
  final DateTime selectedDate;
  final VoidCallback? onCorrectPressed;
  final AttendanceController? repository;
  final bool isDialogMode;

  const AttendanceDetailCard({
    super.key,
    required this.record,
    required this.selectedDate,
    this.onCorrectPressed,
    this.repository,
    this.isDialogMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final subCardBg = isDark ? const Color(0xFF141D30) : const Color(0xFFF8FAFC);

    if (record == null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: AppDimensions.roundedLarge,
          border: Border.all(color: border, width: 1),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_search_outlined,
                size: 48,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'No Employee Selected',
                style: AppTextStyles.h3(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Select an employee from the table or filter to inspect detailed attendance telemetry.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final r = record!;
    final dateStr = DateFormat('d MMM yyyy').format(selectedDate);
    final dayStr = DateFormat('EEEE').format(selectedDate);

    final checkInDisplay = (r.checkIn.isNotEmpty && r.checkIn != '-- : --') ? r.checkIn : '--';
    final checkOutDisplay = (r.checkOut.isNotEmpty && r.checkOut != '-- : --') ? r.checkOut : '--';
    final workTimeDisplay = (r.workTime.isNotEmpty && r.workTime != '00h 00m' && r.workTime != '--')
        ? r.workTime
        : '--';
    final breakDisplay = r.totalBreakMinutes > 0
        ? '${r.totalBreakMinutes}m'
        : (r.breakMinutes > 0 ? '${r.breakMinutes}m' : '--');

    Future<void> editTime(BuildContext context, bool isCheckIn) async {
      if (repository == null) return;
      final current = isCheckIn ? r.checkIn : r.checkOut;
      TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
      try {
        if (current.isNotEmpty && current != '--' && current != '-- : --') {
          final dt = DateFormat('hh:mm a').parse(current.trim().toUpperCase());
          initial = TimeOfDay(hour: dt.hour, minute: dt.minute);
        }
      } catch (_) {}

      final picked = await showTimePicker(
        context: context,
        initialTime: initial,
        helpText: isCheckIn ? 'SELECT CHECK IN TIME' : 'SELECT CHECK OUT TIME',
        builder: (context, child) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Theme(
            data: isDark
                ? ThemeData.dark().copyWith(
                    colorScheme: const ColorScheme.dark(
                      primary: AppColors.primary,
                      surface: AppColors.darkCard,
                      onSurface: AppColors.darkTextPrimary,
                    ),
                  )
                : ThemeData.light().copyWith(
                    colorScheme: const ColorScheme.light(
                      primary: AppColors.primary,
                      surface: AppColors.lightCard,
                      onSurface: AppColors.lightTextPrimary,
                    ),
                  ),
            child: child!,
          );
        },
      );

      if (picked != null) {
        final dt = DateTime(2026, 1, 1, picked.hour, picked.minute);
        final formattedTime = DateFormat('hh:mm a').format(dt);
        try {
          await repository!.updateAttendanceTimes(
            record: r,
            newCheckIn: isCheckIn ? formattedTime : null,
            newCheckOut: !isCheckIn ? formattedTime : null,
          );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: AppColors.primary,
                content: Text(
                  '${isCheckIn ? "Check-In" : "Check-Out"} time updated for ${r.employeeName}',
                  style: AppTextStyles.body(color: Colors.white),
                ),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                  'Failed to update attendance: $e',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          }
        }
      }
    }

    return Container(
      padding: EdgeInsets.all(isDialogMode ? 20 : 18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title & Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Attendance Details',
                  style: AppTextStyles.h2(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge.fromStatus(r.status, style: BadgeStyle.pill),
            ],
          ),

          const SizedBox(height: 14),

          // 1. Employee Header Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: subCardBg,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                EmployeeAvatar(
                  initials: r.initials,
                  photoUrl: r.photoUrl,
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.employeeName.isNotEmpty && r.employeeName.toLowerCase() != 'employee'
                            ? r.employeeName
                            : (r.employeeId.isNotEmpty ? r.employeeId : 'Employee'),
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: AppDimensions.roundedSmall,
                            ),
                            child: Text(
                              r.employeeId,
                              style: AppTextStyles.caption(
                                color: AppColors.primary,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (r.uid != null && r.uid!.isNotEmpty && r.uid != r.employeeId) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'UID: ${r.uid!.length > 10 ? '${r.uid!.substring(0, 8)}...' : r.uid}',
                                style: AppTextStyles.caption(
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 2. Selected Date Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: subCardBg,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: border.withValues(alpha: 0.7)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.event_note_outlined, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          dateStr,
                          style: AppTextStyles.bodySmall(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1B263B) : const Color(0xFFE2E8F0),
                    borderRadius: AppDimensions.roundedFull,
                  ),
                  child: Text(
                    dayStr,
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. Telemetry 2x2 Grid (Check-In, Check-Out, Work Duration, Break Time)
          Row(
            children: [
              Expanded(
                child: _TelemetryCard(
                  icon: Icons.login,
                  label: 'Check-In',
                  value: checkInDisplay,
                  iconColor: AppColors.present,
                  isDark: isDark,
                  subCardBg: subCardBg,
                  border: border,
                  onEdit: repository != null ? () => editTime(context, true) : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TelemetryCard(
                  icon: Icons.logout,
                  label: 'Check-Out',
                  value: checkOutDisplay,
                  iconColor: checkOutDisplay != '--' ? AppColors.info : AppColors.darkTextMuted,
                  isDark: isDark,
                  subCardBg: subCardBg,
                  border: border,
                  onEdit: repository != null ? () => editTime(context, false) : null,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              Expanded(
                child: _TelemetryCard(
                  icon: Icons.timer_outlined,
                  label: 'Work Duration',
                  value: workTimeDisplay,
                  iconColor: AppColors.primary,
                  isDark: isDark,
                  subCardBg: subCardBg,
                  border: border,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TelemetryCard(
                  icon: Icons.coffee_outlined,
                  label: 'Break Time',
                  value: breakDisplay,
                  iconColor: AppColors.halfDay,
                  isDark: isDark,
                  subCardBg: subCardBg,
                  border: border,
                ),
              ),
            ],
          ),

          // 4a. Forgot Checkout / Missing Checkout callout
          if (r.isForgotCheckout ||
              (r.checkInTime != null &&
                  r.checkOutTime == null &&
                  !r.isOnLeave &&
                  !r.isWeekOff &&
                  !r.isAbsent)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: isDark ? 0.14 : 0.1),
                borderRadius: AppDimensions.roundedMedium,
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.isAutoCheckout
                          ? 'Auto-closed at 10:00 PM IST (Forgot Checkout). Use Edit on Check-Out to enter actual departure time.'
                          : 'Missing check-out detected. Use Edit on Check-Out to correct this record.',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 4. Leave details if on Leave
          if (r.isOnLeave || (r.leaveType != null && r.leaveType!.isNotEmpty)) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.leave.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: AppDimensions.roundedMedium,
                border: Border.all(color: AppColors.leave.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flight_takeoff, size: 16, color: AppColors.leave),
                      const SizedBox(width: 6),
                      Text(
                        'Approved Leave Info',
                        style: AppTextStyles.bodySmall(
                          color: AppColors.leave,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Type: ${r.leaveType ?? "General Leave"}',
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (r.leaveReason != null && r.leaveReason!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Reason: ${r.leaveReason}',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // 5. Verification status badges
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: subCardBg,
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        r.locationVerified ? Icons.location_on : Icons.location_off,
                        size: 16,
                        color: r.locationVerified ? AppColors.present : AppColors.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          r.locationVerified ? (r.gpsDistance ?? 'Within Geofence') : 'Out of Bounds',
                          style: AppTextStyles.caption(
                            color: r.locationVerified ? AppColors.present : AppColors.error,
                            weight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: subCardBg,
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        r.faceVerified ? Icons.face_retouching_natural : Icons.face,
                        size: 16,
                        color: r.faceVerified ? AppColors.present : AppColors.halfDay,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          r.faceVerified ? 'Face Verified' : 'Face Pending',
                          style: AppTextStyles.caption(
                            color: r.faceVerified ? AppColors.present : AppColors.halfDay,
                            weight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (onCorrectPressed != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ActionButton(
                icon: Icons.edit_calendar_outlined,
                text: 'Manual Correction / Audit',
                variant: ButtonVariant.secondary,
                onPressed: onCorrectPressed!,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TelemetryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;
  final bool isDark;
  final Color subCardBg;
  final Color border;
  final VoidCallback? onEdit;

  const _TelemetryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.iconColor,
    required this.isDark,
    required this.subCardBg,
    required this.border,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: subCardBg,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(icon, size: 14, color: iconColor),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          weight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                InkWell(
                  onTap: onEdit,
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.edit, size: 12, color: AppColors.primary),
                        const SizedBox(width: 2),
                        Text(
                          'Edit',
                          style: AppTextStyles.caption(
                            color: AppColors.primary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTextStyles.body(
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              weight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
