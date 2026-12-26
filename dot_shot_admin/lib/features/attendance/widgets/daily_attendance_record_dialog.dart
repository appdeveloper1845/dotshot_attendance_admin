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

class DailyAttendanceRecordDialog extends StatefulWidget {
  final AttendanceRecord record;
  final DateTime selectedDate;
  final AttendanceController repository;
  final VoidCallback? onFullCorrectionPressed;

  const DailyAttendanceRecordDialog({
    super.key,
    required this.record,
    required this.selectedDate,
    required this.repository,
    this.onFullCorrectionPressed,
  });

  /// Static helper to open the Daily Attendance Record dialog or bottom sheet
  static Future<void> show(
    BuildContext context, {
    required AttendanceRecord record,
    required DateTime selectedDate,
    required AttendanceController repository,
    VoidCallback? onFullCorrectionPressed,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    if (isMobile) {
      return showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          return Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                width: 1,
              ),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: DailyAttendanceRecordDialog(
              record: record,
              selectedDate: selectedDate,
              repository: repository,
              onFullCorrectionPressed: onFullCorrectionPressed,
            ),
          );
        },
      );
    }

    return showDialog(
      context: context,
      builder: (context) {
        return DailyAttendanceRecordDialog(
          record: record,
          selectedDate: selectedDate,
          repository: repository,
          onFullCorrectionPressed: onFullCorrectionPressed,
        );
      },
    );
  }

  @override
  State<DailyAttendanceRecordDialog> createState() =>
      _DailyAttendanceRecordDialogState();
}

class _DailyAttendanceRecordDialogState
    extends State<DailyAttendanceRecordDialog> {
  late AttendanceRecord _currentRecord;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentRecord = widget.record;
  }

  @override
  void didUpdateWidget(covariant DailyAttendanceRecordDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.record != widget.record) {
      _currentRecord = widget.record;
    }
  }

  TimeOfDay _parseTimeOfDay(String timeStr) {
    if (timeStr.isEmpty || timeStr == '--' || timeStr == '-- : --') {
      return const TimeOfDay(hour: 9, minute: 0);
    }
    try {
      final parsed = DateFormat('hh:mm a').parse(timeStr.trim().toUpperCase());
      return TimeOfDay(hour: parsed.hour, minute: parsed.minute);
    } catch (_) {
      try {
        final parts = timeStr.trim().split(':');
        if (parts.length >= 2) {
          final h = int.tryParse(parts[0]) ?? 9;
          final m = int.tryParse(parts[1].substring(0, 2)) ?? 0;
          return TimeOfDay(hour: h, minute: m);
        }
      } catch (_) {}
      return const TimeOfDay(hour: 9, minute: 0);
    }
  }

  Future<void> _editCheckInTime() async {
    final initial = _parseTimeOfDay(_currentRecord.checkIn);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'SELECT CHECK IN TIME',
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
      await _saveTimeUpdates(newCheckIn: formattedTime);
    }
  }

  Future<void> _editCheckOutTime() async {
    final initial = _parseTimeOfDay(_currentRecord.checkOut.isNotEmpty && _currentRecord.checkOut != '--' ? _currentRecord.checkOut : '07:00 PM');
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'SELECT CHECK OUT TIME',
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
      await _saveTimeUpdates(newCheckOut: formattedTime);
    }
  }

  Future<void> _saveTimeUpdates({
    String? newCheckIn,
    String? newCheckOut,
  }) async {
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await widget.repository.updateAttendanceTimes(
        record: _currentRecord,
        newCheckIn: newCheckIn,
        newCheckOut: newCheckOut,
      );

      if (mounted) {
        setState(() {
          _currentRecord = updated;
          _isSaving = false;
        });

        messenger.showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            content: Text(
              'Attendance time updated for ${_currentRecord.employeeName}',
              style: AppTextStyles.body(color: Colors.white),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        messenger.showSnackBar(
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final subCardBg = isDark ? const Color(0xFF141D30) : const Color(0xFFF8FAFC);

    final r = _currentRecord;
    final dateStr = DateFormat('d MMM yyyy').format(widget.selectedDate);
    final dayStr = DateFormat('EEEE').format(widget.selectedDate);

    final checkInDisplay = (r.checkIn.isNotEmpty && r.checkIn != '-- : --') ? r.checkIn : '--';
    final checkOutDisplay = (r.checkOut.isNotEmpty && r.checkOut != '-- : --') ? r.checkOut : '--';
    final workTimeDisplay = (r.workTime.isNotEmpty && r.workTime != '00h 00m' && r.workTime != '--')
        ? r.workTime
        : '--';
    final breakDisplay = r.totalBreakMinutes > 0
        ? '${r.totalBreakMinutes}m'
        : (r.breakMinutes > 0 ? '${r.breakMinutes}m' : '--');

    final content = SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 12 : 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 0. Drag Handle on Mobile
          if (isMobile) ...[
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],

          // 1. Header Bar: Title + Status Badge + Close
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Attendance Record',
                      style: AppTextStyles.h2(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Live employee attendance telemetry',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge.fromStatus(r.status, style: BadgeStyle.pill),
              const SizedBox(width: 6),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 2. Employee Profile Card (Zero Overflow Guaranteed)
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
                  size: 44,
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
                      const SizedBox(height: 3),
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
                                'UID: ${r.uid!.length > 8 ? '${r.uid!.substring(0, 6)}...' : r.uid}',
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

          // 3. Selected Date Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: subCardBg,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_note_outlined, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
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

          // 4. Editable Check-In Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: subCardBg,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.present.withValues(alpha: 0.12),
                    borderRadius: AppDimensions.roundedSmall,
                  ),
                  child: const Icon(Icons.login, size: 18, color: AppColors.present),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Check In',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        checkInDisplay,
                        style: AppTextStyles.h3(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _isSaving ? null : _editCheckInTime,
                  icon: const Icon(Icons.edit_outlined, size: 14, color: AppColors.primary),
                  label: Text(
                    'Edit',
                    style: AppTextStyles.caption(
                      color: AppColors.primary,
                      weight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedSmall,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 5. Editable Check-Out Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: subCardBg,
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (checkOutDisplay != '--' ? AppColors.info : AppColors.darkTextMuted)
                        .withValues(alpha: 0.12),
                    borderRadius: AppDimensions.roundedSmall,
                  ),
                  child: Icon(
                    Icons.logout,
                    size: 18,
                    color: checkOutDisplay != '--' ? AppColors.info : AppColors.darkTextMuted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Check Out',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        checkOutDisplay,
                        style: AppTextStyles.h3(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _isSaving ? null : _editCheckOutTime,
                  icon: const Icon(Icons.edit_outlined, size: 14, color: AppColors.primary),
                  label: Text(
                    'Edit',
                    style: AppTextStyles.caption(
                      color: AppColors.primary,
                      weight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedSmall,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 6. 2-Column Telemetry: Work Duration & Break Duration
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: subCardBg,
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(color: border.withValues(alpha: 0.7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 14, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Work Duration',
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
                      const SizedBox(height: 4),
                      Text(
                        workTimeDisplay,
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: subCardBg,
                    borderRadius: AppDimensions.roundedMedium,
                    border: Border.all(color: border.withValues(alpha: 0.7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.coffee_outlined, size: 14, color: AppColors.halfDay),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Break Time',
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
                      const SizedBox(height: 4),
                      Text(
                        breakDisplay,
                        style: AppTextStyles.body(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // 7a. Forgot Checkout callout
          if (r.isForgotCheckout ||
              (r.checkInTime != null &&
                  r.checkOutTime == null &&
                  !r.isOnLeave &&
                  !r.isWeekOff &&
                  !r.isAbsent)) ...[
            const SizedBox(height: 10),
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
                          ? 'Auto-closed at 10:00 PM IST (Forgot Checkout). Edit Check Out to enter actual departure time.'
                          : 'Missing check-out detected. Edit Check Out to correct this record.',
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

          // 7. Approved Leave info if on Leave
          if (r.isOnLeave || (r.leaveType != null && r.leaveType!.isNotEmpty)) ...[
            const SizedBox(height: 10),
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
                  const SizedBox(height: 4),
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

          const SizedBox(height: 10),

          // 8. Location & Face Verification Badges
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
                        size: 14,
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
                        size: 14,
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

          const SizedBox(height: 16),

          // 9. Bottom Action Buttons
          Row(
            children: [
              Expanded(
                child: ActionButton(
                  text: 'Close',
                  variant: ButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              if (widget.onFullCorrectionPressed != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ActionButton(
                    icon: Icons.edit_calendar_outlined,
                    text: 'Full Audit',
                    variant: ButtonVariant.primary,
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onFullCorrectionPressed!();
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (isMobile) {
      return content;
    }

    return Dialog(
      backgroundColor: cardBg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(color: border, width: 1),
      ),
      child: Container(
        width: (screenWidth - 32).clamp(280.0, 480.0),
        constraints: const BoxConstraints(maxHeight: 700),
        child: content,
      ),
    );
  }
}
