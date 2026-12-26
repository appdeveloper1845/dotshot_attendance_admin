import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../core/services/firestore_service.dart';
import '../../../models/admin_leave.dart';
import '../../../models/user_model.dart';
import '../controllers/attendance_controller.dart';
import 'admin_leave_detail_dialog.dart';
import 'admin_leave_dialog.dart';

class AttendanceCalendar extends StatefulWidget {
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;
  final AttendanceController repository;
  final AttendanceController? adminLeaveRepo;
  final UserModel? currentUser;
  final VoidCallback? onManageLeavesPressed;

  const AttendanceCalendar({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
    required this.repository,
    this.adminLeaveRepo,
    this.currentUser,
    this.onManageLeavesPressed,
  });

  @override
  State<AttendanceCalendar> createState() => _AttendanceCalendarState();
}

class _AttendanceCalendarState extends State<AttendanceCalendar> {
  bool _isMultiSelectMode = false;
  final Set<DateTime> _multiSelectedDates = {};

  void _toggleMultiSelectMode() {
    setState(() {
      _isMultiSelectMode = !_isMultiSelectMode;
      if (!_isMultiSelectMode) {
        _multiSelectedDates.clear();
      } else {
        // Pre-select current selected date
        final norm = DateTime(
          widget.selectedDate.year,
          widget.selectedDate.month,
          widget.selectedDate.day,
        );
        _multiSelectedDates.add(norm);
      }
    });
  }

  void _onDateCellTapped(DateTime dayDate, AdminLeave? adminLeave) {
    final norm = DateTime(dayDate.year, dayDate.month, dayDate.day);

    if (_isMultiSelectMode) {
      setState(() {
        if (_multiSelectedDates.any((d) =>
            d.year == norm.year && d.month == norm.month && d.day == norm.day)) {
          _multiSelectedDates.removeWhere((d) =>
              d.year == norm.year && d.month == norm.month && d.day == norm.day);
        } else {
          _multiSelectedDates.add(norm);
        }
      });
    } else {
      widget.onDateSelected(dayDate);
      if (adminLeave != null && widget.adminLeaveRepo != null) {
        final dateKey = '${dayDate.year}-${dayDate.month.toString().padLeft(2, '0')}-${dayDate.day.toString().padLeft(2, '0')}';
        final resolvedLeave = widget.adminLeaveRepo!.getLeaveForDate(dateKey) ?? adminLeave;
        AdminLeaveDetailDialog.show(
          context,
          leave: resolvedLeave,
          adminLeaveRepo: widget.adminLeaveRepo!,
          currentUser: widget.currentUser,
          onUpdated: () => setState(() {}),
        );
      }
    }
  }

  void _openDeclareLeaveDialog({List<DateTime>? prefilledDates}) {
    if (widget.adminLeaveRepo == null) return;
    final dates = prefilledDates ??
        (_multiSelectedDates.isNotEmpty
            ? _multiSelectedDates.toList()
            : [widget.selectedDate]);

    AdminLeaveDialog.show(
      context,
      adminLeaveRepo: widget.adminLeaveRepo!,
      initialDates: dates,
      currentUser: widget.currentUser,
      onSaved: () {
        setState(() {
          _isMultiSelectMode = false;
          _multiSelectedDates.clear();
        });
      },
    );
  }

  Widget _buildMultiDateButton(bool isDark, Color border, {required bool isMobile, bool expand = false}) {
    final btn = Tooltip(
      message: _isMultiSelectMode
          ? 'Exit Multi-Date Selection'
          : 'Select Multiple Dates to Declare Leave',
      child: InkWell(
        onTap: _toggleMultiSelectMode,
        borderRadius: AppDimensions.roundedSmall,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 8 : 10,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: _isMultiSelectMode
                ? AppColors.primary.withValues(alpha: 0.15)
                : (isDark ? const Color(0xFF131A29) : const Color(0xFFF1F5F9)),
            borderRadius: AppDimensions.roundedSmall,
            border: Border.all(
              color: _isMultiSelectMode ? AppColors.primary : border,
            ),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _isMultiSelectMode ? Icons.check_box : Icons.check_box_outline_blank,
                size: 15,
                color: _isMultiSelectMode
                    ? AppColors.primary
                    : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'Multi-Date',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(
                  color: _isMultiSelectMode
                      ? AppColors.primary
                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                  weight: FontWeight.w600,
                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expand ? Expanded(child: btn) : btn;
  }

  Widget _buildDeclareLeaveButton({required bool isMobile, bool expand = false}) {
    final btn = InkWell(
      onTap: () => _openDeclareLeaveDialog(),
      borderRadius: AppDimensions.roundedSmall,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: AppColors.error, // Red for Declare Leave per requirements
          borderRadius: AppDimensions.roundedSmall,
          boxShadow: [
            BoxShadow(
              color: AppColors.error.withValues(alpha: 0.35),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add, size: 16, color: Colors.white),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'Declare Leave',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(
                color: Colors.white,
                weight: FontWeight.w700,
              ),
              ),
            ),
          ],
        ),
      ),
    );
    return expand ? Expanded(child: btn) : btn;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    // Full 7 days of week with Sunday
    const daysOfWeek = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

    DateTime currentMonthDate;
    try {
      currentMonthDate = DateFormat('MMMM yyyy').parse(widget.repository.selectedMonth);
    } catch (_) {
      currentMonthDate = widget.selectedDate;
    }

    final year = currentMonthDate.year;
    final month = currentMonthDate.month;
    final monthLabel = DateFormat('MMMM yyyy').format(currentMonthDate);

    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);

    // Calculate actual days in this month
    final totalDaysInMonth = DateTime(year, month + 1, 0).day;
    final firstWeekday = DateTime(year, month, 1).weekday; // 1 (Mon) to 7 (Sun)
    final startWeekdayOffset = (firstWeekday - 1) % 7; // 0 for Mon, 6 for Sun

    final totalSlots = startWeekdayOffset + totalDaysInMonth;
    final totalWeeks = (totalSlots / 7).ceil();

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: isMobile ? AppDimensions.roundedMedium : AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Responsive LayoutBuilder preventing any right overflow
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 530;

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_month_outlined, size: 20, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  monthLabel,
                                  style: AppTextStyles.h2(
                                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                  ).copyWith(fontSize: 16),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _CalendarNavButton(
                              icon: Icons.chevron_left,
                              tooltip: 'Previous Month',
                              onPressed: widget.repository.previousMonth,
                            ),
                            const SizedBox(width: 6),
                            _CalendarNavButton(
                              icon: Icons.chevron_right,
                              tooltip: 'Next Month',
                              onPressed: widget.repository.nextMonth,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildMultiDateButton(isDark, border, isMobile: isMobile, expand: true),
                        const SizedBox(width: 8),
                        _buildDeclareLeaveButton(isMobile: isMobile, expand: true),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_month_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            monthLabel,
                            style: AppTextStyles.h2(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CalendarNavButton(
                        icon: Icons.chevron_left,
                        tooltip: 'Previous Month',
                        onPressed: widget.repository.previousMonth,
                      ),
                      const SizedBox(width: 6),
                      _CalendarNavButton(
                        icon: Icons.chevron_right,
                        tooltip: 'Next Month',
                        onPressed: widget.repository.nextMonth,
                      ),
                      const SizedBox(width: 8),
                      _buildMultiDateButton(isDark, border, isMobile: isMobile),
                      const SizedBox(width: 8),
                      _buildDeclareLeaveButton(isMobile: isMobile),
                    ],
                  ),
                ],
              );
            },
          ),

          // Multi-Select Action Banner
          if (_isMultiSelectMode) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: AppDimensions.roundedMedium,
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_available, color: AppColors.primary, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_multiSelectedDates.length} date${_multiSelectedDates.length == 1 ? '' : 's'} selected on calendar',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => _multiSelectedDates.clear());
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Clear',
                      style: AppTextStyles.caption(color: AppColors.error, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ElevatedButton(
                    onPressed: _multiSelectedDates.isEmpty
                        ? null
                        : () => _openDeclareLeaveDialog(prefilledDates: _multiSelectedDates.toList()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Apply Leave',
                      style: AppTextStyles.caption(color: Colors.white, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Day of week headers (MON - SUN, SUN in Red)
          Row(
            children: daysOfWeek.map((day) {
              final isSun = day == 'SUN';
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: AppTextStyles.caption(
                      color: isSun
                          ? AppColors.error
                          : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                      weight: isSun ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 6),

          // Calendar Grid (7 columns: Mon - Sun)
          LayoutBuilder(
            builder: (context, constraints) {
              final cellWidth = constraints.maxWidth / 7;
              final cellHeight = cellWidth * 0.80;

              return Column(
                children: List.generate(totalWeeks, (weekIndex) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: List.generate(7, (dayIndex) {
                        final cellNumber = (weekIndex * 7) + dayIndex;
                        final dayOfMonth = cellNumber - startWeekdayOffset + 1;

                        if (dayOfMonth < 1 || dayOfMonth > totalDaysInMonth) {
                          // Empty placeholder tile
                          return Expanded(
                            child: Container(
                              height: cellHeight.clamp(36.0, 50.0),
                              margin: const EdgeInsets.symmetric(horizontal: 2.0),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F1522).withValues(alpha: 0.25)
                                    : const Color(0xFFF1F5F9).withValues(alpha: 0.35),
                                borderRadius: AppDimensions.roundedMedium,
                              ),
                            ),
                          );
                        }

                        final dayDate = DateTime(year, month, dayOfMonth);
                        final dateKey = '$year-${month.toString().padLeft(2, '0')}-${dayOfMonth.toString().padLeft(2, '0')}';
                        final isSunday = dayDate.weekday == DateTime.sunday;
                        final isFuture = dayDate.isAfter(todayMidnight);

                        final isSelected = widget.selectedDate.day == dayOfMonth &&
                            widget.selectedDate.month == month &&
                            widget.selectedDate.year == year;

                        final isMultiSelected = _multiSelectedDates.any((d) =>
                            d.year == year && d.month == month && d.day == dayOfMonth);

                        // Check for Admin Leave
                        final adminLeave = widget.adminLeaveRepo?.getLeaveForDate(dateKey) ??
                            widget.repository.findAdminLeaveForDate(dateKey);

                        final status = widget.repository.getStatusForDay(dayOfMonth);

                        return Expanded(
                          child: _CalendarDayTile(
                            day: dayOfMonth,
                            status: status,
                            adminLeave: adminLeave,
                            isSelected: isSelected,
                            isMultiSelected: isMultiSelected,
                            isSunday: isSunday,
                            isFuture: isFuture,
                            height: cellHeight.clamp(36.0, 50.0),
                            onTap: () => _onDateCellTapped(dayDate, adminLeave),
                          ),
                        );
                      }),
                    ),
                  );
                }),
              );
            },
          ),

          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),

          // Color Legend Row with Distinct Colors for all leave types
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: const [
              _LegendItem(label: 'Present', color: AppColors.present),
              _LegendItem(label: 'Half Day', color: AppColors.halfDay),
              _LegendItem(label: 'Forgot Checkout', color: AppColors.warning),
              _LegendItem(label: 'Leave', color: AppColors.leave),
              _LegendItem(label: 'Pending Leave', color: Color(0xFFF59E0B)),
              _LegendItem(label: 'Absent', color: AppColors.absent),
              _LegendItem(label: 'Week Off', color: AppColors.error),
              _LegendItem(label: 'Declare Admin Leave', color: AppColors.error),
              _LegendItem(label: 'Office Leave', color: AppColors.officeLeave),
              _LegendItem(label: 'Public Holiday', color: AppColors.publicHoliday),
              _LegendItem(label: 'Emergency Leave', color: AppColors.emergencyLeave),
              _LegendItem(label: 'Custom Leave', color: AppColors.customLeave),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendItem({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.5),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            weight: FontWeight.w500,
          ).copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

class _CalendarNavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _CalendarNavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131A29) : const Color(0xFFF1F5F9),
        borderRadius: AppDimensions.roundedSmall,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        icon: Icon(
          icon,
          size: 18,
          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
        ),
        onPressed: onPressed,
      ),
    );
  }
}

class _CalendarDayTile extends StatefulWidget {
  final int day;
  final AttendanceDayStatus? status;
  final AdminLeave? adminLeave;
  final bool isSelected;
  final bool isMultiSelected;
  final bool isSunday;
  final bool isFuture;
  final double height;
  final VoidCallback onTap;

  const _CalendarDayTile({
    required this.day,
    required this.status,
    this.adminLeave,
    required this.isSelected,
    this.isMultiSelected = false,
    this.isSunday = false,
    this.isFuture = false,
    required this.height,
    required this.onTap,
  });

  @override
  State<_CalendarDayTile> createState() => _CalendarDayTileState();
}

class _CalendarDayTileState extends State<_CalendarDayTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bool isWeekOffDate = widget.isSunday ||
        widget.status == AttendanceDayStatus.weekOff ||
        (widget.adminLeave?.isWeekOff ?? false);
    final bool isOfficeLeaveDate = (widget.adminLeave?.isOfficeLeave ?? false) ||
        widget.status == AttendanceDayStatus.officeLeave ||
        (widget.adminLeave?.leaveType.toLowerCase().contains('office') ?? false);
    final bool isDeclareAdminLeaveDate = widget.adminLeave != null;
    final bool shouldShowRedIndicator = isDeclareAdminLeaveDate && !isOfficeLeaveDate;

    Color bg;
    Color border;

    // 1. If admin-declared leave exists for this date, style with RED per requirement 2
    if (isDeclareAdminLeaveDate) {
      bg = isDark ? const Color(0xFF241215) : const Color(0xFFFEF2F2);
      border = isDark ? const Color(0xFF501C22) : const Color(0xFFFECACA);
    } else if (isWeekOffDate) {
      // 2. Week Off dates styled with RED per requirement 1
      bg = isDark ? const Color(0xFF241215) : const Color(0xFFFEF2F2);
      border = isDark ? const Color(0xFF501C22) : const Color(0xFFFECACA);
    } else {
      switch (widget.status) {
        case AttendanceDayStatus.present:
          bg = isDark ? const Color(0xFF0F221B) : const Color(0xFFECFDF5);
          border = isDark ? const Color(0xFF164E3A) : const Color(0xFFA7F3D0);
          break;
        case AttendanceDayStatus.halfDay:
          bg = isDark ? const Color(0xFF241A0E) : const Color(0xFFFFFBEB);
          border = isDark ? const Color(0xFF5A3E16) : const Color(0xFFFDE68A);
          break;
        case AttendanceDayStatus.forgotCheckout:
          bg = AppColors.warning.withValues(alpha: isDark ? 0.22 : 0.15);
          border = AppColors.warning.withValues(alpha: isDark ? 0.75 : 0.55);
          break;
        case AttendanceDayStatus.leave:
          bg = isDark ? const Color(0xFF1E142B) : const Color(0xFFF5F3FF);
          border = isDark ? const Color(0xFF4C1D95) : const Color(0xFFDDD6FE);
          break;
        case AttendanceDayStatus.absent:
          bg = isDark ? const Color(0xFF221113) : const Color(0xFFFEF2F2);
          border = isDark ? const Color(0xFF541C21) : const Color(0xFFFECACA);
          break;
        case AttendanceDayStatus.future:
          bg = isDark ? AppColors.darkCard : AppColors.lightCard;
          border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
          break;
        case AttendanceDayStatus.officeLeave:
          bg = AppColors.officeLeave.withValues(alpha: isDark ? 0.22 : 0.14);
          border = AppColors.officeLeave.withValues(alpha: isDark ? 0.65 : 0.45);
          break;
        case AttendanceDayStatus.publicHoliday:
          bg = AppColors.publicHoliday.withValues(alpha: isDark ? 0.22 : 0.14);
          border = AppColors.publicHoliday.withValues(alpha: isDark ? 0.65 : 0.45);
          break;
        case AttendanceDayStatus.weekOff:
          bg = isDark ? const Color(0xFF241215) : const Color(0xFFFEF2F2);
          border = isDark ? const Color(0xFF501C22) : const Color(0xFFFECACA);
          break;
        case AttendanceDayStatus.emergencyLeave:
          bg = AppColors.emergencyLeave.withValues(alpha: isDark ? 0.22 : 0.14);
          border = AppColors.emergencyLeave.withValues(alpha: isDark ? 0.65 : 0.45);
          break;
        case AttendanceDayStatus.customLeave:
          bg = AppColors.customLeave.withValues(alpha: isDark ? 0.22 : 0.14);
          border = AppColors.customLeave.withValues(alpha: isDark ? 0.65 : 0.45);
          break;
        default:
          bg = isDark ? AppColors.darkCard : AppColors.lightCard;
          border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
      }
    }

    if (widget.isMultiSelected) {
      border = AppColors.primary;
      bg = AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.20);
    } else if (widget.isSelected) {
      border = AppColors.primary;
    }

    // Text color determination
    Color textColor;
    if (widget.isMultiSelected) {
      textColor = AppColors.primary;
    } else if (widget.isSelected) {
      textColor = isDark ? Colors.white : AppColors.primary;
    } else if (isDeclareAdminLeaveDate || isWeekOffDate) {
      textColor = AppColors.error; // RED per requirements 1 & 2
    } else if (widget.isFuture) {
      textColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    } else {
      textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    }

    Widget tileContent = Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: Text(
            '${widget.day}',
            style: AppTextStyles.body(
              color: textColor,
              weight: (widget.isSelected || widget.isMultiSelected || isWeekOffDate || isDeclareAdminLeaveDate)
                  ? FontWeight.w700
                  : FontWeight.w600,
            ).copyWith(
              fontSize: ResponsiveBreakpoints.isMobile(context) ? 12.5 : 13.5,
            ),
          ),
        ),
        // Indicator for Forgot Checkout - Amber warning dot
        if (widget.status == AttendanceDayStatus.forgotCheckout &&
            !isDeclareAdminLeaveDate)
          Positioned(
            top: 2,
            right: 2,
            child: Container(
              key: Key('forgot_checkout_dot_${widget.day}'),
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: AppColors.warning,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.warning.withValues(alpha: 0.8),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          ),
        // Indicator for Declare Admin Leave - Red dot (specifically excluded for Office Leave dates)
        if (shouldShowRedIndicator)
          Positioned(
            top: 2,
            right: 2,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.error.withValues(alpha: 0.8),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          ),
        // Indicator for Multi-Select
        if (widget.isMultiSelected)
          Positioned(
            top: 2,
            left: 2,
            child: Icon(Icons.check, size: 10, color: AppColors.primary),
          ),
      ],
    );

    // Interactive Hover Tooltip for marked admin leave dates
    if (widget.adminLeave != null) {
      final leave = widget.adminLeave!;
      final tooltipMsg = '${leave.leaveType}: ${leave.displayTitle}\n"${leave.message}"\nDeclared by: ${leave.createdByName}\n(Click to view details)';
      tileContent = Tooltip(
        message: tooltipMsg,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E283D) : const Color(0xFF0F172A),
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(color: AppColors.error.withValues(alpha: 0.6)),
        ),
        textStyle: AppTextStyles.caption(color: Colors.white).copyWith(height: 1.35),
        child: tileContent,
      );
    } else if (widget.status == AttendanceDayStatus.forgotCheckout) {
      tileContent = Tooltip(
        message: 'Forgot Checkout — Missing/auto-closed checkout. Tap to inspect or correct.',
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : const Color(0xFF0F172A),
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.7)),
        ),
        textStyle: AppTextStyles.caption(color: Colors.white).copyWith(height: 1.35),
        child: tileContent,
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: widget.height,
          margin: EdgeInsets.symmetric(
            horizontal: ResponsiveBreakpoints.isMobile(context) ? 1.5 : 2.5,
          ),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(
              color: widget.isSelected || widget.isMultiSelected
                  ? AppColors.primary
                  : (_isHovered
                      ? ((isDeclareAdminLeaveDate || isWeekOffDate)
                          ? AppColors.error
                          : AppColors.primary.withValues(alpha: 0.6))
                      : border),
              width: (widget.isSelected || widget.isMultiSelected) ? 2 : 1,
            ),
            boxShadow: (widget.isSelected || widget.isMultiSelected || _isHovered)
                ? [
                    BoxShadow(
                      color: (isDeclareAdminLeaveDate || isWeekOffDate)
                          ? AppColors.error.withValues(alpha: widget.isSelected ? 0.35 : 0.2)
                          : AppColors.primary.withValues(alpha: widget.isSelected ? 0.3 : 0.15),
                      blurRadius: widget.isSelected ? 8 : 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: tileContent,
        ),
      ),
    );
  }
}
