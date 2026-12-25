import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/attendance_record.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/status_badge.dart';

class TeamAttendanceTable extends StatelessWidget {
  final List<AttendanceRecord> records;

  const TeamAttendanceTable({super.key, required this.records});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final todayStr = DateFormat('dd MMM yyyy').format(DateTime.now());

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Padding(
            padding: EdgeInsets.all(isMobile ? 14 : AppDimensions.space20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Team Attendance — Today',
                    style: AppTextStyles.h2(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ).copyWith(
                      fontSize: isMobile ? 16 : 18,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  todayStr,
                  style: AppTextStyles.bodySmall(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_outlined,
                      size: 36,
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No Attendance Records Logged Yet Today',
                      style: AppTextStyles.body(
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Live employee punch-in events will appear here in real-time.',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (isMobile)
            // Mobile Card View
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: records.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return _buildMobileCard(context, records[index], isDark);
              },
            )
          else
            // Desktop & Tablet Table View
            _buildDesktopTable(context, isDark),
        ],
      ),
    );
  }

  Widget _buildDesktopTable(BuildContext context, bool isDark) {
    return Column(
      children: [
        // Table Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  'EMPLOYEE',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    uppercase: true,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'CHECK IN',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    uppercase: true,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'CHECK OUT',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    uppercase: true,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'WORK TIME',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    uppercase: true,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  'STATUS',
                  style: AppTextStyles.caption(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    uppercase: true,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // Table Rows
        ...records.map((rec) => _TableRowItem(record: rec)),
      ],
    );
  }

  Widget _buildMobileCard(BuildContext context, AttendanceRecord rec, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141D30) : const Color(0xFFF8FAFC),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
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
                    EmployeeAvatar(initials: rec.initials, photoUrl: rec.photoUrl, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.employeeName,
                            style: AppTextStyles.bodyMedium(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              weight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            rec.employeeId,
                            style: AppTextStyles.caption(
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge.fromStatus(rec.status),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _MobileTimeField(label: 'Check In', value: rec.checkIn)),
              Expanded(child: _MobileTimeField(label: 'Check Out', value: rec.checkOut)),
              Expanded(child: _MobileTimeField(label: 'Work Time', value: rec.workTime)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MobileTimeField extends StatelessWidget {
  final String label;
  final String value;

  const _MobileTimeField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.bodySmall(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TableRowItem extends StatefulWidget {
  final AttendanceRecord record;

  const _TableRowItem({required this.record});

  @override
  State<_TableRowItem> createState() => _TableRowItemState();
}

class _TableRowItemState extends State<_TableRowItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        decoration: BoxDecoration(
          color: _isHovered
              ? (isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9))
              : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
          ),
        ),
        child: Row(
          children: [
            // Employee with Avatar and ID
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  EmployeeAvatar(initials: widget.record.initials, photoUrl: widget.record.photoUrl, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.record.employeeName,
                          style: AppTextStyles.bodyMedium(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          widget.record.employeeId,
                          style: AppTextStyles.caption(
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Check In
            Expanded(
              flex: 2,
              child: Text(
                widget.record.checkIn,
                style: AppTextStyles.bodySmall(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),

            // Check Out
            Expanded(
              flex: 2,
              child: Text(
                widget.record.checkOut,
                style: AppTextStyles.bodySmall(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),

            // Work Time
            Expanded(
              flex: 2,
              child: Text(
                widget.record.workTime,
                style: AppTextStyles.bodySmall(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),

            // Status
            Expanded(
              flex: 3,
              child: StatusBadge.fromStatus(widget.record.status),
            ),
          ],
        ),
      ),
    );
  }
}
