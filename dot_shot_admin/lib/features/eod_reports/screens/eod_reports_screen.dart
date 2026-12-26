import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/eod_report.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/empty_state.dart';
import '../../../widgets/common/search_input.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/status_badge.dart';
import '../controllers/eod_report_controller.dart';
import '../widgets/eod_detail_dialog.dart';

class EodReportsScreen extends StatelessWidget {
  final EodReportController? controller;

  const EodReportsScreen({super.key, this.controller});

  EodReportController get _ctrl => controller ?? EodReportController.to;

  Future<void> _openDetailDialog(BuildContext context, EodReport report) async {
    final ctrl = _ctrl;
    final result = await showDialog<({bool ok, String message})>(
      context: context,
      builder: (_) => EodDetailDialog(
        report: report,
        canReview: ctrl.canReviewReports,
        onReview: () => ctrl.reviewReport(report),
      ),
    );
    if (result != null && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: result.ok ? AppColors.primary : AppColors.error,
          content: Text(
            result.message,
            style: AppTextStyles.body(color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _pickDailyDate(BuildContext context) async {
    final ctrl = _ctrl;
    final currentMonth = ctrl.selectedMonth.value;
    final initial = ctrl.selectedDateFilter.value != null
        ? (DateTime.tryParse(ctrl.selectedDateFilter.value!) ?? currentMonth)
        : currentMonth;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
    );
    if (picked != null) {
      ctrl.setDailyDateFilter(DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final ctrl = _ctrl;

    return Obx(() {
      if (ctrl.isLoading.value && ctrl.allReports.isEmpty) {
        return const EodReportsSkeleton();
      }

      final reports = ctrl.filteredReports;
      final error = ctrl.errorMessage.value;

      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: ctrl.refreshReports,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 24,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (error != null) ...[
                _ErrorBanner(
                  message: error,
                  onRetry: ctrl.refreshReports,
                ),
                const SizedBox(height: 12),
              ],
              _buildFilterBar(context, isDark, isMobile),
              SizedBox(height: isMobile ? 12 : 16),
              if (reports.isEmpty)
                EmptyState(
                  icon: Icons.assignment_outlined,
                  title: 'No EOD Reports Found',
                  description:
                      'No daily reports found for ${ctrl.selectedMonthLabel}${ctrl.selectedDateFilter.value != null ? " (${ctrl.selectedDateFilter.value})" : ""}.',
                  actionText: 'Clear Filters',
                  onAction: ctrl.clearFilters,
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
              const SizedBox(height: 24),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildFilterBar(BuildContext context, bool isDark, bool isMobile) {
    final ctrl = _ctrl;
    final months = ctrl.availableMonths;
    final activeKey = ctrl.selectedMonthKey;
    final activeDay = ctrl.selectedDateFilter.value;

    final searchField = SearchInput(
      hintText: 'Search employee, report content...',
      initialValue: ctrl.searchQuery.value,
      onChanged: ctrl.setSearchQuery,
    );

    final monthSelector = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous Month',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
            icon: Icon(
              Icons.chevron_left_rounded,
              size: 18,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            onPressed: ctrl.previousMonth,
          ),
          Flexible(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: activeKey,
                isExpanded: isMobile,
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
                dropdownColor:
                    isDark ? AppColors.darkCard : AppColors.lightCard,
                style: AppTextStyles.bodySmall(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  weight: FontWeight.w600,
                ),
                items: months.map((m) {
                  final key = DateFormat('yyyy-MM').format(m);
                  final label = DateFormat('MMMM yyyy').format(m);
                  return DropdownMenuItem<String>(
                    value: key,
                    child: Text(label, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (key) {
                  if (key == null) return;
                  final picked = months.firstWhere(
                    (m) => DateFormat('yyyy-MM').format(m) == key,
                  );
                  ctrl.selectMonth(picked);
                },
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next Month',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
            icon: Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            onPressed: ctrl.nextMonth,
          ),
        ],
      ),
    );

    final dayFilterBtn = Container(
      height: 40,
      decoration: BoxDecoration(
        color: activeDay != null
            ? AppColors.primary.withValues(alpha: 0.14)
            : (isDark ? AppColors.darkCard : AppColors.lightCard),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: activeDay != null
              ? AppColors.primary
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _pickDailyDate(context),
            borderRadius: AppDimensions.roundedMedium,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.today_rounded,
                    size: 16,
                    color: activeDay != null
                        ? AppColors.primary
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    activeDay ?? 'Date',
                    style: AppTextStyles.bodySmall(
                      color: activeDay != null
                          ? AppColors.primary
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary),
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (activeDay != null)
            IconButton(
              tooltip: 'Clear date filter',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 32),
              icon: const Icon(
                Icons.close_rounded,
                size: 15,
                color: AppColors.primary,
              ),
              onPressed: () => ctrl.setDailyDateFilter(null),
            ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: monthSelector),
              const SizedBox(width: 8),
              dayFilterBtn,
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        const SizedBox(width: 12),
        monthSelector,
        const SizedBox(width: 12),
        dayFilterBtn,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    'EMPLOYEE',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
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
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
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
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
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
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      uppercase: true,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: reports.length,
            itemBuilder: (context, index) {
              final report = reports[index];
              return _EodTableRow(
                report: report,
                onTap: () => _openDetailDialog(context, report),
              );
            },
          ),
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
      onTap: () => _openDetailDialog(context, report),
      child: Container(
        padding: const EdgeInsets.all(14),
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
                EmployeeAvatar(
                  initials: report.initials,
                  photoUrl: report.photoUrl,
                  size: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.employeeName,
                        style: AppTextStyles.bodyMedium(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${report.employeeId} · ${report.date}',
                        style: AppTextStyles.caption(
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (report.isReviewed)
                  const StatusBadge(
                    label: 'Reviewed',
                    color: AppColors.info,
                    style: BadgeStyle.pill,
                  )
                else
                  StatusBadge.fromStatus(report.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              report.description,
              style: AppTextStyles.bodySmall(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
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

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBanner({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.12),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall(
                color: AppColors.error,
                weight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              'Retry',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: _isHovered
                ? (isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9))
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
              Expanded(
                flex: 4,
                child: Row(
                  children: [
                    EmployeeAvatar(
                      initials: report.initials,
                      photoUrl: report.photoUrl,
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            report.employeeName,
                            style: AppTextStyles.bodyMedium(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                              weight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            report.employeeId,
                            style: AppTextStyles.caption(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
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
              Expanded(
                flex: 2,
                child: Text(
                  report.date,
                  style: AppTextStyles.bodySmall(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text(
                    report.description,
                    style: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: report.isReviewed
                      ? const StatusBadge(
                          label: 'Reviewed',
                          color: AppColors.info,
                          style: BadgeStyle.pill,
                        )
                      : StatusBadge.fromStatus(report.status),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
