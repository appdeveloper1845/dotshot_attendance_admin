import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/eod_report.dart';
import '../../../repositories/eod_repository.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../widgets/eod_detail_dialog.dart';

class EodReportsScreen extends StatefulWidget {
  final EodRepository eodRepo;

  const EodReportsScreen({super.key, required this.eodRepo});

  @override
  State<EodReportsScreen> createState() => _EodReportsScreenState();
}

class _EodReportsScreenState extends State<EodReportsScreen> {
  static String _monthLabel(int month, int year) {
    const names = [
      '', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return '${names[month.clamp(1, 12)]} $year';
  }

  void _openDetailDialog(EodReport report) {
    showDialog(
      context: context,
      builder: (context) => EodDetailDialog(report: report),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final repo = widget.eodRepo;

    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        if (repo.isLoading && repo.allReports.isEmpty) {
          return const EodReportsSkeleton();
        }

        final reports = repo.reports;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 28,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search & Filter Bar
              _buildFilterBar(context, isDark, isMobile),
              
              SizedBox(height: isMobile ? 14 : 16),

              // Content: Table or Mobile Cards or Empty State
              if (reports.isEmpty)
                EmptyState(
                  icon: Icons.assignment_outlined,
                  title: 'No EOD Reports Found',
                  description: 'No daily reports found matching your search query.',
                  actionText: 'Clear Filters',
                  onAction: () => repo.setSearchQuery(''),
                )
              else if (isMobile)
                ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: reports.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final report = reports[index];
                    return _buildMobileEodCard(context, report, isDark);
                  },
                )
              else
                _buildDesktopTable(context, reports, isDark),
              SizedBox(height: 460,),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(BuildContext context, bool isDark, bool isMobile) {
    final repo = widget.eodRepo;

    final searchField = SearchInput(
      hintText: 'Search employee, report content...',
      initialValue: repo.searchQuery,
      onChanged: repo.setSearchQuery,
    );

    final monthDropdown = SizedBox(
      width: isMobile ? double.infinity : 170,
      height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: repo.selectedMonth,
            isExpanded: true,
            icon: Icon(
              Icons.keyboard_arrow_down,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
            dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            style: AppTextStyles.body(
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
            items: List.generate(6, (i) {
              final d = DateTime(DateTime.now().year, DateTime.now().month - i);
              final label = _monthLabel(d.month, d.year);
              return DropdownMenuItem(value: label, child: Text(label));
            }),
            onChanged: (val) {
              if (val != null) repo.setSelectedMonth(val);
            },
          ),
        ),
      ),
    );

    if (isMobile) {
      return Column(
        children: [
          searchField,
          const SizedBox(height: 10),
          monthDropdown,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 14),
        monthDropdown,
      ],
    );
  }

  Widget _buildDesktopTable(
    BuildContext context,
    List<EodReport> reports,
    bool isDark,
  ) {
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
                    'DATE',
                    style: AppTextStyles.caption(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      uppercase: true,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Text(
                    'DESCRIPTION / TASKS',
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

          // Table Rows
          ...reports.map((report) => _EodTableRow(
                report: report,
                onTap: () => _openDetailDialog(report),
              )),
        ],
      ),
    );
  }

  Widget _buildMobileEodCard(
    BuildContext context,
    EodReport report,
    bool isDark,
  ) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return GestureDetector(
      onTap: () => _openDetailDialog(report),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(color: border, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                EmployeeAvatar(initials: report.initials, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.employeeName,
                        style: AppTextStyles.bodyMedium(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${report.employeeId} · ${report.date}',
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                StatusBadge.fromStatus(report.status),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              report.description,
              style: AppTextStyles.bodySmall(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _EodTableRow extends StatefulWidget {
  final EodReport report;
  final VoidCallback onTap;

  const _EodTableRow({required this.report, required this.onTap});

  @override
  State<_EodTableRow> createState() => _EodTableRowState();
}

class _EodTableRowState extends State<_EodTableRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final report = widget.report;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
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
              // Employee
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    EmployeeAvatar(initials: report.initials, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            report.employeeName,
                            style: AppTextStyles.bodyMedium(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              weight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            report.employeeId,
                            style: AppTextStyles.caption(
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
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

              // Date
              Expanded(
                flex: 2,
                child: Text(
                  report.date,
                  style: AppTextStyles.bodySmall(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              // Description
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text(
                    report.description,
                    style: AppTextStyles.body(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),

              // Status
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusBadge.fromStatus(report.status),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
