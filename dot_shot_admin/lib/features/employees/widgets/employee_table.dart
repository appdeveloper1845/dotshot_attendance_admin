import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../models/employee.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/status_badge.dart';

class EmployeeTable extends StatelessWidget {
  final List<Employee> employees;
  final ValueChanged<Employee>? onEmployeeTap;

  const EmployeeTable({
    super.key,
    required this.employees,
    this.onEmployeeTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        children: [
          // Table Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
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
                  flex: 3,
                  child: Text(
                    'EMPLOYEE ID',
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
                    'DEPARTMENT',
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
                    'FACE ID',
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

          // Virtualized Table Rows
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: employees.length,
            itemBuilder: (context, index) {
              final emp = employees[index];
              return _EmployeeTableRow(
                employee: emp,
                onTap: onEmployeeTap != null ? () => onEmployeeTap!(emp) : null,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EmployeeTableRow extends StatefulWidget {
  final Employee employee;
  final VoidCallback? onTap;

  const _EmployeeTableRow({required this.employee, this.onTap});

  @override
  State<_EmployeeTableRow> createState() => _EmployeeTableRowState();
}

class _EmployeeTableRowState extends State<_EmployeeTableRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emp = widget.employee;

    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: _isHovered
                ? (isDark ? AppColors.darkCardHover : const Color(0xFFF1F5F9))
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
            // Employee (Avatar, Name, Email)
            Expanded(
              flex: 5,
              child: Row(
                children: [
                  EmployeeAvatar(
                    initials: emp.initials,
                    photoUrl: emp.photoUrl,
                    size: 38,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          emp.cleanName.isNotEmpty && emp.cleanName.toLowerCase() != 'employee'
                              ? emp.cleanName
                              : (emp.name.isNotEmpty && emp.name.toLowerCase() != 'employee'
                                  ? emp.name
                                  : (emp.id.isNotEmpty ? emp.id : emp.email)),
                          style: AppTextStyles.bodyMedium(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          emp.email,
                          style: AppTextStyles.bodySmall(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Employee ID
            Expanded(
              flex: 3,
              child: Text(
                emp.id,
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  weight: FontWeight.w500,
                ),
              ),
            ),

            // Department
            Expanded(
              flex: 3,
              child: Text(
                emp.department,
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
            ),

            // Face ID Pill Badge
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.centerLeft,
                child: StatusBadge.faceId(emp.faceIdStatus),
              ),
            ),

            // Status Dot
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: StatusBadge.fromStatus(emp.status),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
}
