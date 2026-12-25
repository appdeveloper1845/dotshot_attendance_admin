import 'dart:core';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../core/services/attendance_export_service.dart';
import '../../../core/services/firestore_service.dart';
import '../../../models/attendance_record.dart';
import '../../../models/employee.dart';
import '../../../repositories/attendance_repository.dart';
import '../../../repositories/employee_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../../../widgets/common/employee_avatar.dart';
import '../../../widgets/common/shimmer_loading.dart';
import '../../../widgets/common/stat_card.dart';
import '../../../widgets/common/status_badge.dart';
import '../widgets/attendance_calendar.dart';
import '../widgets/attendance_correction_dialog.dart';
import '../widgets/attendance_detail_card.dart';
import '../widgets/daily_attendance_record_dialog.dart';
import '../widgets/day_summary_card.dart';
import '../../../models/user_model.dart';
import '../../../repositories/admin_leave_repository.dart';
import '../widgets/admin_leave_detail_dialog.dart';
import '../widgets/admin_leave_dialog.dart';

class AttendanceScreen extends StatefulWidget {
  final AttendanceRepository attendanceRepo;
  final EmployeeRepository employeeRepo;
  final AdminLeaveRepository? adminLeaveRepo;
  final UserModel? currentUser;

  const AttendanceScreen({
    super.key,
    required this.attendanceRepo,
    required this.employeeRepo,
    this.adminLeaveRepo,
    this.currentUser,
  });

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final TextEditingController _searchController = TextEditingController();
  AdminLeaveRepository? _internalAdminLeaveRepo;

  AdminLeaveRepository get _effectiveAdminLeaveRepo =>
      widget.adminLeaveRepo ?? (_internalAdminLeaveRepo ??= AdminLeaveRepository());

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.attendanceRepo.searchQuery;
    if (widget.adminLeaveRepo == null) {
      _internalAdminLeaveRepo = AdminLeaveRepository();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _internalAdminLeaveRepo?.dispose();
    super.dispose();
  }

  void _openCorrectionDialog([AttendanceRecord? record]) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (context) => AttendanceCorrectionDialog(
        initialRecord: record,
        selectedDate: widget.attendanceRepo.selectedDate,
        employees: widget.employeeRepo.employees,
        onSave: (corrected) async {
          try {
            await widget.attendanceRepo.saveAttendanceCorrection(corrected);
            messenger.showSnackBar(
              SnackBar(
                backgroundColor: AppColors.primary,
                content: Text(
                  'Attendance record for ${corrected.employeeName} updated successfully!',
                  style: AppTextStyles.body(color: Colors.white),
                ),
              ),
            );
          } catch (e) {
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
        },
      ),
    );
  }

  void _openEmployeeDetailModal(AttendanceRecord record) {
    DailyAttendanceRecordDialog.show(
      context,
      record: record,
      selectedDate: widget.attendanceRepo.selectedDate,
      repository: widget.attendanceRepo,
      onFullCorrectionPressed: () => _openCorrectionDialog(record),
    );
  }

  Future<void> _pickCustomDate(BuildContext context) async {
    final repo = widget.attendanceRepo;
    final picked = await showDatePicker(
      context: context,
      initialDate: repo.selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Theme(
          data: isDark
              ? ThemeData.dark().copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: AppColors.primary,
                    surface: AppColors.darkCard,
                  ),
                )
              : ThemeData.light().copyWith(
                  colorScheme: const ColorScheme.light(
                    primary: AppColors.primary,
                    surface: AppColors.lightCard,
                  ),
                ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      repo.selectDate(picked);
    }
  }

  Future<void> _exportCsv(BuildContext context) async {
    final repo = widget.attendanceRepo;
    final messenger = ScaffoldMessenger.of(context);
    final records = repo.filteredTodayRecords.isNotEmpty
        ? repo.filteredTodayRecords
        : repo.todayRecords;
    final dateStr = DateFormat('yyyy-MM-dd').format(repo.selectedDate);

    if (records.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No attendance records available to export.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    try {
      debugPrint(
        '[AttendanceScreen] Initiating CSV export for $dateStr (${records.length} records)',
      );
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text('Exporting ${records.length} records to CSV...'),
            ],
          ),
          duration: const Duration(seconds: 1),
        ),
      );

      final savedPath = await AttendanceExportService.exportToCsv(
        records: records,
        selectedDate: repo.selectedDate,
      );

      debugPrint('========================================================');
      debugPrint('[AttendanceScreen] CSV Export Finished:');
      debugPrint('[AttendanceScreen] Location: $savedPath');
      debugPrint('========================================================');

      messenger.showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CSV Downloaded (${records.length} records)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Location: $savedPath',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
          backgroundColor: AppColors.present,
          duration: const Duration(seconds: 4),
        ),
      );

      if (context.mounted) {
        _showDownloadSuccessDialog(
          context,
          fileType: 'CSV File',
          fileName: 'attendance_$dateStr.csv',
          savedPath: savedPath,
          recordCount: records.length,
        );
      }
    } catch (e) {
      debugPrint('[AttendanceScreen] CSV Export Error: $e');
      messenger.showSnackBar(
        SnackBar(
          content: Text('CSV export failed: $e. You can try PDF export.'),
          backgroundColor: AppColors.error,
          action: SnackBarAction(
            label: 'Export PDF',
            textColor: Colors.white,
            onPressed: () => _exportPdf(context),
          ),
        ),
      );
    }
  }

  Future<void> _exportPdf(
    BuildContext context, {
    bool directDownload = false,
  }) async {
    final repo = widget.attendanceRepo;
    final messenger = ScaffoldMessenger.of(context);
    final records = repo.filteredTodayRecords.isNotEmpty
        ? repo.filteredTodayRecords
        : repo.todayRecords;
    final dateStr = DateFormat('yyyy-MM-dd').format(repo.selectedDate);

    if (records.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No attendance records available to export.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    try {
      debugPrint(
        '[AttendanceScreen] Initiating PDF generation for $dateStr (directDownload=$directDownload)',
      );
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text('Generating PDF report for ${records.length} records...'),
            ],
          ),
          duration: const Duration(seconds: 1),
        ),
      );

      String? filterName;
      if (repo.selectedEmployeeId != null && repo.selectedEmployeeId != 'all') {
        filterName =
            repo.selectedEmployeeRecord?.employeeName ?? repo.selectedEmployee;
      }

      if (directDownload) {
        final savedPath = await AttendanceExportService.downloadPdf(
          records: records,
          selectedDate: repo.selectedDate,
          stats: repo.selectedDayStats,
          employeeFilterName: filterName,
        );

        debugPrint('========================================================');
        debugPrint('[AttendanceScreen] PDF Download Finished:');
        debugPrint('[AttendanceScreen] Location: $savedPath');
        debugPrint('========================================================');

        messenger.showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PDF Report Downloaded',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Location: $savedPath',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
            backgroundColor: AppColors.present,
            duration: const Duration(seconds: 4),
          ),
        );

        if (context.mounted) {
          _showDownloadSuccessDialog(
            context,
            fileType: 'PDF Report',
            fileName: 'attendance_report_$dateStr.pdf',
            savedPath: savedPath,
            recordCount: records.length,
          );
        }
      } else {
        await AttendanceExportService.previewOrPrintPdf(
          context: context,
          records: records,
          selectedDate: repo.selectedDate,
          stats: repo.selectedDayStats,
          employeeFilterName: filterName,
        );
      }
    } catch (e) {
      debugPrint('[AttendanceScreen] PDF Export Error: $e');
      messenger.showSnackBar(
        SnackBar(
          content: Text('PDF export failed: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _exportMonthlyCsv(
    BuildContext context, {
    required String monthYear,
  }) async {
    final repo = widget.attendanceRepo;
    final messenger = ScaffoldMessenger.of(context);

    try {
      debugPrint(
        '[AttendanceScreen] Fetching monthly records for CSV ($monthYear)...',
      );
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text('Fetching attendance records for $monthYear...'),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      var records = await repo.getRecordsForMonth(monthYear);

      // Apply employee filter if an individual employee is selected
      if (repo.selectedEmployeeId != null && repo.selectedEmployeeId != 'all') {
        records = records.where((r) {
          return r.uid == repo.selectedEmployeeId ||
              r.employeeId == repo.selectedEmployeeId ||
              r.id == repo.selectedEmployeeId;
        }).toList();
      }

      if (records.isEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('No attendance records found for $monthYear.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      String? filterName;
      if (repo.selectedEmployeeId != null && repo.selectedEmployeeId != 'all') {
        filterName =
            repo.selectedEmployeeRecord?.employeeName ?? repo.selectedEmployee;
      }

      final savedPath = await AttendanceExportService.exportMonthlyToCsv(
        records: records,
        monthYear: monthYear,
        employeeFilterName: filterName,
      );

      debugPrint('========================================================');
      debugPrint('[AttendanceScreen] Monthly CSV Export Finished:');
      debugPrint('[AttendanceScreen] Month   : $monthYear');
      debugPrint('[AttendanceScreen] Records : ${records.length}');
      debugPrint('[AttendanceScreen] Location: $savedPath');
      debugPrint('========================================================');

      messenger.showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Monthly CSV Downloaded ($monthYear, ${records.length} records)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                'Location: $savedPath',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
          backgroundColor: AppColors.present,
          duration: const Duration(seconds: 4),
        ),
      );

      if (context.mounted) {
        final monthSlug = monthYear.toLowerCase().replaceAll(' ', '_');
        _showDownloadSuccessDialog(
          context,
          fileType: 'Monthly CSV ($monthYear)',
          fileName: 'attendance_monthly_$monthSlug.csv',
          savedPath: savedPath,
          recordCount: records.length,
        );
      }
    } catch (e) {
      debugPrint('[AttendanceScreen] Monthly CSV Export Error: $e');
      messenger.showSnackBar(
        SnackBar(
          content: Text('Monthly CSV export failed: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _exportMonthlyPdf(
    BuildContext context, {
    required String monthYear,
    bool directDownload = false,
  }) async {
    final repo = widget.attendanceRepo;
    final messenger = ScaffoldMessenger.of(context);

    try {
      debugPrint(
        '[AttendanceScreen] Fetching monthly records for PDF ($monthYear, direct=$directDownload)...',
      );
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text('Generating monthly PDF report for $monthYear...'),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      var records = await repo.getRecordsForMonth(monthYear);

      // Apply employee filter if an individual employee is selected
      if (repo.selectedEmployeeId != null && repo.selectedEmployeeId != 'all') {
        records = records.where((r) {
          return r.uid == repo.selectedEmployeeId ||
              r.employeeId == repo.selectedEmployeeId ||
              r.id == repo.selectedEmployeeId;
        }).toList();
      }

      if (records.isEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('No attendance records found for $monthYear.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      String? filterName;
      if (repo.selectedEmployeeId != null && repo.selectedEmployeeId != 'all') {
        filterName =
            repo.selectedEmployeeRecord?.employeeName ?? repo.selectedEmployee;
      }

      if (directDownload) {
        final savedPath = await AttendanceExportService.downloadMonthlyPdf(
          records: records,
          monthYear: monthYear,
          stats: repo.monthStats,
          employeeFilterName: filterName,
        );

        debugPrint('========================================================');
        debugPrint('[AttendanceScreen] Monthly PDF Download Finished:');
        debugPrint('[AttendanceScreen] Month   : $monthYear');
        debugPrint('[AttendanceScreen] Records : ${records.length}');
        debugPrint('[AttendanceScreen] Location: $savedPath');
        debugPrint('========================================================');

        messenger.showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly PDF Downloaded ($monthYear)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Location: $savedPath',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
            backgroundColor: AppColors.present,
            duration: const Duration(seconds: 4),
          ),
        );

        if (context.mounted) {
          final monthSlug = monthYear.toLowerCase().replaceAll(' ', '_');
          _showDownloadSuccessDialog(
            context,
            fileType: 'Monthly PDF Report ($monthYear)',
            fileName: 'attendance_monthly_report_$monthSlug.pdf',
            savedPath: savedPath,
            recordCount: records.length,
          );
        }
      } else {
        if (context.mounted) {
          await AttendanceExportService.previewOrPrintMonthlyPdf(
            context: context,
            records: records,
            monthYear: monthYear,
            stats: repo.monthStats,
            employeeFilterName: filterName,
          );
        }
      }
    } catch (e) {
      debugPrint('[AttendanceScreen] Monthly PDF Export Error: $e');
      messenger.showSnackBar(
        SnackBar(
          content: Text('Monthly PDF export failed: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _showDownloadSuccessDialog(
    BuildContext context, {
    required String fileType,
    required String fileName,
    required String savedPath,
    required int recordCount,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.present.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.check_circle_outline,
                color: AppColors.present,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$fileType Downloaded',
                style: AppTextStyles.h3(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Successfully exported $recordCount attendance records.',
              style: AppTextStyles.body(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Saved Location Details:',
              style: AppTextStyles.body(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ).copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF111927)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF1F2D42)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: SelectableText(
                savedPath,
                style: AppTextStyles.caption(
                  color: AppColors.primary,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '📁 Check your device "Downloads" folder or browser downloads manager.',
              style: AppTextStyles.caption(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
  }

  void _showExportOptionsDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final repo = widget.attendanceRepo;
    final currentMonth = DateFormat('MMMM yyyy').format(DateTime.now());

    // Generate list of available months (last 12 months)
    final availableMonths = List.generate(12, (i) {
      final d = DateTime(DateTime.now().year, DateTime.now().month - i, 1);
      return DateFormat('MMMM yyyy').format(d);
    });

    String selectedMonthToExport = repo.selectedMonth;
    bool isMonthly = false; // false = Daily, true = Monthly

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            final records = repo.filteredTodayRecords.isNotEmpty
                ? repo.filteredTodayRecords
                : repo.todayRecords;
            final dateStr = DateFormat('d MMM yyyy').format(repo.selectedDate);

            return Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Export Attendance Report',
                            style: AppTextStyles.h3(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isMonthly
                                ? 'Exporting: Month of $selectedMonthToExport'
                                : 'Exporting Date: $dateStr (${records.length} records)',
                            style: AppTextStyles.caption(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Scope Segmented Switch: Daily vs Monthly
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF111927)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF1F2D42)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setModalState(() => isMonthly = false),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: !isMonthly
                                    ? AppColors.primary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.today_outlined,
                                    size: 15,
                                    color: !isMonthly
                                        ? Colors.white
                                        : (isDark
                                              ? AppColors.darkTextMuted
                                              : AppColors.lightTextMuted),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Daily ($dateStr)',
                                    style:
                                        AppTextStyles.caption(
                                          color: !isMonthly
                                              ? Colors.white
                                              : (isDark
                                                    ? AppColors.darkTextPrimary
                                                    : AppColors
                                                          .lightTextPrimary),
                                        ).copyWith(
                                          fontWeight: !isMonthly
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => setModalState(() => isMonthly = true),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isMonthly
                                    ? AppColors.primary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.calendar_month_outlined,
                                    size: 15,
                                    color: isMonthly
                                        ? Colors.white
                                        : (isDark
                                              ? AppColors.darkTextMuted
                                              : AppColors.lightTextMuted),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Monthly (Full Month)',
                                    style:
                                        AppTextStyles.caption(
                                          color: isMonthly
                                              ? Colors.white
                                              : (isDark
                                                    ? AppColors.darkTextPrimary
                                                    : AppColors
                                                          .lightTextPrimary),
                                        ).copyWith(
                                          fontWeight: isMonthly
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Month Selector Dropdown (When Monthly is selected)
                  if (isMonthly) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Select Month to Download:',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ).copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF111927)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.5),
                          width: 1.2,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedMonthToExport,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down,
                            color: AppColors.primary,
                          ),
                          dropdownColor: isDark
                              ? AppColors.darkCard
                              : AppColors.lightCard,
                          style: AppTextStyles.body(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                          items: availableMonths.map((m) {
                            final isCur = m == currentMonth;
                            return DropdownMenuItem(
                              value: m,
                              child: Row(
                                children: [
                                  Text(m),
                                  if (isCur) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'Current Month',
                                        style: AppTextStyles.caption(
                                          color: AppColors.primary,
                                        ).copyWith(fontSize: 10),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => selectedMonthToExport = val);
                            }
                          },
                        ),
                      ),
                    ),
                  ],

                  if (repo.selectedEmployeeId != null &&
                      repo.selectedEmployeeId != 'all') ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Active Filter: ${repo.selectedEmployeeRecord?.employeeName ?? repo.selectedEmployee} only',
                              style: AppTextStyles.caption(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Option 1: CSV Export
                  _buildExportOptionTile(
                    icon: Icons.table_chart_outlined,
                    iconColor: const Color(0xFF10B981),
                    title: isMonthly
                        ? 'Export $selectedMonthToExport CSV (.csv)'
                        : 'Export Daily CSV / Excel (.csv)',
                    subtitle: isMonthly
                        ? 'Download all attendance entries for $selectedMonthToExport in a spreadsheet'
                        : 'Download spreadsheet data for $dateStr with UTF-8 encoding',
                    onTap: () {
                      Navigator.pop(ctx);
                      if (isMonthly) {
                        _exportMonthlyCsv(
                          context,
                          monthYear: selectedMonthToExport,
                        );
                      } else {
                        _exportCsv(context);
                      }
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),

                  // Option 2: PDF Preview & Print
                  _buildExportOptionTile(
                    icon: Icons.picture_as_pdf_outlined,
                    iconColor: const Color(0xFFEF4444),
                    title: isMonthly
                        ? 'Print / Save $selectedMonthToExport PDF (.pdf)'
                        : 'Print / Save Daily PDF Report (.pdf)',
                    subtitle: isMonthly
                        ? 'Formatted corporate PDF report for the full month of $selectedMonthToExport'
                        : 'Formatted corporate PDF layout with KPIs, summary & status badges',
                    onTap: () {
                      Navigator.pop(ctx);
                      if (isMonthly) {
                        _exportMonthlyPdf(
                          context,
                          monthYear: selectedMonthToExport,
                          directDownload: false,
                        );
                      } else {
                        _exportPdf(context, directDownload: false);
                      }
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),

                  // Option 3: Direct Download PDF
                  _buildExportOptionTile(
                    icon: Icons.download_for_offline_outlined,
                    iconColor: const Color(0xFF2563EB),
                    title: isMonthly
                        ? 'Direct Download $selectedMonthToExport PDF'
                        : 'Direct Download Daily PDF (.pdf)',
                    subtitle: isMonthly
                        ? 'Save full monthly attendance PDF report directly to downloads'
                        : 'Save attendance PDF file directly to device storage',
                    onTap: () {
                      Navigator.pop(ctx);
                      if (isMonthly) {
                        _exportMonthlyPdf(
                          context,
                          monthYear: selectedMonthToExport,
                          directDownload: true,
                        );
                      } else {
                        _exportPdf(context, directDownload: true);
                      }
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildExportOptionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF111927) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF1F2D42) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.body(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
            ),
          ],
        ),
      ),
    );
  }

  static String _monthName(int month) {
    const names = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[month.clamp(1, 12)];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;
    final repo = widget.attendanceRepo;

    return ListenableBuilder(
      listenable: Listenable.merge([repo, _effectiveAdminLeaveRepo]),
      builder: (context, _) {
        if (repo.isLoading && repo.allRecords.isEmpty) {
          return const AttendanceSkeleton();
        }

        final dayStats = repo.selectedDayStats;
        final daySummary = repo.daySummary;
        final records = repo.filteredTodayRecords;
        final selectedRecord = repo.selectedEmployeeRecord;
        final dateStr = DateFormat('d MMM yyyy').format(repo.selectedDate);
        final dayName = DateFormat('EEEE').format(repo.selectedDate);

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 14 : 22,
            vertical: 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Controls Bar: [ All Users ] [ Select User ] [ Select Date ] [ Today ]
              _buildTopControls(context, isDark, isMobile),

              SizedBox(height: isMobile ? 10 : 12),

              // 2. Stat Cards for Selected Date (Present, Half Day, Leave, Absent)
              _buildStatCards(context, dayStats, isMobile, isTablet),

              SizedBox(height: isMobile ? 12 : 14),

              // 3. Calendar + Day Summary Section
              if (isMobile || isTablet) ...[
                AttendanceCalendar(
                  selectedDate: repo.selectedDate,
                  onDateSelected: repo.selectDate,
                  repository: repo,
                  adminLeaveRepo: _effectiveAdminLeaveRepo,
                  currentUser: widget.currentUser,
                  onManageLeavesPressed: () {
                    AdminLeaveDialog.show(
                      context,
                      adminLeaveRepo: _effectiveAdminLeaveRepo,
                      initialDates: [repo.selectedDate],
                      currentUser: widget.currentUser,
                    );
                  },
                ),
                SizedBox(height: isMobile ? 10 : 12),
                DaySummaryCard(
                  selectedDate: repo.selectedDate,
                  summary: daySummary,
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: AttendanceCalendar(
                        selectedDate: repo.selectedDate,
                        onDateSelected: repo.selectDate,
                        repository: repo,
                        adminLeaveRepo: _effectiveAdminLeaveRepo,
                        currentUser: widget.currentUser,
                        onManageLeavesPressed: () {
                          AdminLeaveDialog.show(
                            context,
                            adminLeaveRepo: _effectiveAdminLeaveRepo,
                            initialDates: [repo.selectedDate],
                            currentUser: widget.currentUser,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 3,
                      child: DaySummaryCard(
                        selectedDate: repo.selectedDate,
                        summary: daySummary,
                      ),
                    ),
                  ],
                ),

              SizedBox(height: isMobile ? 12 : 14),

              // Active Admin Leave Announcement Banner (if any for selected date)
              _buildActiveAdminLeaveBanner(context, repo, isDark, isMobile),

              SizedBox(height: isMobile ? 12 : 14),

              // 4. Main Attendance Records + Interactive Selection Pane
              _buildMainRecordsSection(
                context,
                records,
                selectedRecord,
                dateStr,
                dayName,
                isDark,
                isMobile,
                isTablet,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActiveAdminLeaveBanner(
    BuildContext context,
    AttendanceRepository repo,
    bool isDark,
    bool isMobile,
  ) {
    final dateKey = DateFormat('yyyy-MM-dd').format(repo.selectedDate);
    final activeLeave = _effectiveAdminLeaveRepo.getLeaveForDate(dateKey) ??
        repo.findAdminLeaveForDate(dateKey);

    if (activeLeave == null) return const SizedBox.shrink();

    final color = activeLeave.color;

    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 10 : 12),
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.15 : 0.08),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: AppDimensions.roundedSmall,
                ),
                child: Icon(activeLeave.icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.2),
                            borderRadius: AppDimensions.roundedSmall,
                          ),
                          child: Text(
                            activeLeave.leaveType.toUpperCase(),
                            style: AppTextStyles.caption(
                              color: color,
                              weight: FontWeight.w700,
                            ).copyWith(fontSize: 10),
                          ),
                        ),
                        Text(
                          activeLeave.displayTitle,
                          style: AppTextStyles.h3(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                          softWrap: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Declared by: ${activeLeave.createdByName} • Applicable: ${activeLeave.formattedDateRange}',
                      style: AppTextStyles.caption(
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                      softWrap: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: color,
                  side: BorderSide(color: color.withValues(alpha: 0.5)),
                  padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 12, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.info_outline, size: 14),
                label: const Text('View'),
                onPressed: () {
                  final resolvedLeave = _effectiveAdminLeaveRepo.getLeaveForDate(dateKey) ?? activeLeave;
                  AdminLeaveDetailDialog.show(
                    context,
                    leave: resolvedLeave,
                    adminLeaveRepo: _effectiveAdminLeaveRepo,
                    currentUser: widget.currentUser,
                  );
                },
              ),
            ],
          ),
          if (activeLeave.message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF131A29) : Colors.white,
                borderRadius: AppDimensions.roundedSmall,
                border: Border.all(color: color.withValues(alpha: 0.2)),
              ),
              child: Text(
                '"${activeLeave.message}"',
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ).copyWith(fontSize: 12.5, fontStyle: FontStyle.italic),
                softWrap: true,
              ),
            ),
          ],
          if (activeLeave.doesNotCountAsAbsence) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.check_circle_rounded, size: 13, color: AppColors.success),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Absence Exemption Active: Employees not checked in are not counted as absent.',
                    style: AppTextStyles.caption(
                      color: AppColors.success,
                      weight: FontWeight.w600,
                    ).copyWith(fontSize: 11),
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopControls(BuildContext context, bool isDark, bool isMobile) {
    final repo = widget.attendanceRepo;
    final now = FirestoreService.nowIst;
    final isTodaySelected =
        repo.selectedDate.year == now.year &&
        repo.selectedDate.month == now.month &&
        repo.selectedDate.day == now.day;
    final isAllUsers =
        repo.selectedEmployeeId == null || repo.selectedEmployeeId == 'all';

    final eligibleEmployees = widget.employeeRepo.employees
        .where((e) => !e.isAdmin && e.isEmployee)
        .toList();

    // 1. All Users Button
    final allUsersBtn = ActionButton(
      icon: Icons.people_alt_outlined,
      text: 'All Users',
      variant: isAllUsers ? ButtonVariant.primary : ButtonVariant.secondary,
      onPressed: () => repo.selectEmployeeId('all'),
    );

    // 2. Select User Dropdown
    final userDropdown = SizedBox(
      width: isMobile ? null : 200,
      height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: AppDimensions.roundedMedium,
          border: Border.all(
            color: !isAllUsers
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            width: !isAllUsers ? 1.5 : 1,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: isAllUsers ? 'all' : (repo.selectedEmployeeId ?? 'all'),
            isExpanded: true,
            icon: Icon(
              Icons.keyboard_arrow_down,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            style: AppTextStyles.body(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text(
                  'Employees',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ...eligibleEmployees.map((emp) {
                final val = emp.uid.isNotEmpty ? emp.uid : emp.id;
                final label = emp.cleanName;
                return DropdownMenuItem(
                  value: val,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }),
            ],
            onChanged: (val) {
              if (val != null) {
                repo.selectEmployeeId(val);
              }
            },
          ),
        ),
      ),
    );

    // 3. Month Dropdown
    final monthDropdown = SizedBox(
      width: isMobile ? null : 170,
      height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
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
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
            style: AppTextStyles.body(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            items: List.generate(24, (i) {
              final d = DateTime(
                now.year,
                now.month - 12 + i,
                1,
              );
              final label = '${_monthName(d.month)} ${d.year}';
              return DropdownMenuItem(value: label, child: Text(label));
            }),
            onChanged: (val) {
              if (val != null) repo.selectMonth(val);
            },
          ),
        ),
      ),
    );

    // 4. Date Buttons
    final todayBtn = ActionButton(
      icon: Icons.today_outlined,
      text: 'Today',
      variant: isTodaySelected
          ? ButtonVariant.primary
          : ButtonVariant.secondary,
      onPressed: () => repo.selectDate(FirestoreService.nowIst),
    );

    final pickDateBtn = ActionButton(
      icon: Icons.calendar_today_outlined,
      text: 'Pick Date',
      variant: ButtonVariant.secondary,
      onPressed: () => _pickCustomDate(context),
    );

    final exportBtn = ActionButton(
      icon: Icons.file_download_outlined,
      text: 'Export (CSV / PDF)',
      variant: ButtonVariant.secondary,
      onPressed: () => _showExportOptionsDialog(context),
    );

    final addCorrectionBtn = ActionButton(
      icon: Icons.edit_calendar_outlined,
      text: isMobile ? 'Manual Add' : 'Manual Correction / Add',
      variant: ButtonVariant.primary,
      onPressed: () => _openCorrectionDialog(),
    );

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: allUsersBtn),
              const SizedBox(width: 8),
              Expanded(child: userDropdown),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: monthDropdown),
              const SizedBox(width: 8),
              todayBtn,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: pickDateBtn),
              const SizedBox(width: 8),
              Expanded(child: exportBtn),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: addCorrectionBtn),
        ],
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        allUsersBtn,
        userDropdown,
        monthDropdown,
        todayBtn,
        pickDateBtn,
        exportBtn,
        addCorrectionBtn,
      ],
    );
  }

  Widget _buildStatCards(
    BuildContext context,
    Map<String, dynamic> stats,
    bool isMobile,
    bool isTablet,
  ) {
    final cards = [
      StatCard(
        title: 'Present',
        value: '${stats['present'] ?? 0}',
        subtext: '${stats['presentRate'] ?? "0%"}',
        subtextColor: AppColors.present,
        icon: Icons.check_circle_outline,
      ),
      StatCard(
        title: 'Half Day',
        value: '${stats['halfDay'] ?? 0}',
        subtext: '${stats['halfDayRate'] ?? "0%"}',
        subtextColor: AppColors.halfDay,
        icon: Icons.access_time_rounded,
      ),
      StatCard(
        title: 'Leave',
        value: '${stats['leave'] ?? 0}',
        subtext: '${stats['leaveRate'] ?? "0 approved"}',
        subtextColor: AppColors.leave,
        icon: Icons.flight_takeoff_outlined,
      ),
      StatCard(
        title: 'Absent',
        value: '${stats['absent'] ?? 0}',
        subtext: '${stats['absentRate'] ?? "0 logged"}',
        subtextColor: AppColors.absent,
        icon: Icons.person_off_outlined,
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 6),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 6),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    } else if (isTablet) {
      return GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.2,
        children: cards,
      );
    } else {
      return Row(
        children: cards
            .map(
              (card) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: card,
                ),
              ),
            )
            .toList(),
      );
    }
  }

  Widget _buildMainRecordsSection(
    BuildContext context,
    List<AttendanceRecord> records,
    AttendanceRecord? selectedRecord,
    String dateStr,
    String dayName,
    bool isDark,
    bool isMobile,
    bool isTablet,
  ) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final repo = widget.attendanceRepo;

    // Filters and Search Bar
    final filterBar = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Input
        Row(
          children: [
            Expanded(
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF111927)
                      : const Color(0xFFF8FAFC),
                  borderRadius: AppDimensions.roundedMedium,
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF1F2D42)
                        : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: repo.setSearchQuery,
                  style: AppTextStyles.body(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search employee by name, ID or status...',
                    hintStyle: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 17,
                      color: AppColors.primary,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 15),
                            onPressed: () {
                              _searchController.clear();
                              repo.setSearchQuery('');
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        // Status Tabs (All, Present, Half Day, Leave, Absent)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _statusFilterChip('All', repo.todayRecords.length, isDark),
              const SizedBox(width: 6),
              _statusFilterChip(
                'Present',
                repo.todayRecords.where((r) => r.isPresent).length,
                isDark,
              ),
              const SizedBox(width: 6),
              _statusFilterChip(
                'Half Day',
                repo.todayRecords.where((r) => r.isHalfDay).length,
                isDark,
              ),
              const SizedBox(width: 6),
              _statusFilterChip(
                'Leave',
                repo.todayRecords.where((r) => r.isOnLeave).length,
                isDark,
              ),
              const SizedBox(width: 6),
              _statusFilterChip(
                'Absent',
                repo.todayRecords.where((r) => r.isAbsent).length,
                isDark,
              ),
            ],
          ),
        ),

        if (repo.selectedEmployeeId != null &&
            repo.selectedEmployeeId != 'all') ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.filter_alt,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Viewing User: ${Employee.cleanNameOf(selectedRecord?.employeeName ?? repo.selectedEmployee)}',
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      weight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                InkWell(
                  onTap: () => repo.selectEmployeeId('all'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.close,
                          size: 13,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          'Show All Users',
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
          ),
        ],
      ],
    );

    // If Desktop / Large Screen: Dual Pane Master-Detail Layout
    if (!isMobile && !isTablet) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: Searchable Employee Table
          Expanded(
            flex: 65,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: AppDimensions.roundedLarge,
                border: Border.all(color: border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Daily Attendance Records',
                                style: AppTextStyles.h2(
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1E293B)
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: AppDimensions.roundedSmall,
                                  border: Border.all(
                                    color: isDark
                                        ? AppColors.darkBorder
                                        : AppColors.lightBorder,
                                  ),
                                ),
                                child: Text(
                                  dateStr,
                                  style: AppTextStyles.caption(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Showing ${records.length} active employee records for $dayName.',
                            style: AppTextStyles.caption(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  filterBar,
                  const SizedBox(height: 10),
                  if (records.isEmpty)
                    _buildEmptyState(dateStr, isDark)
                  else
                    _buildDesktopTable(records, selectedRecord, isDark),
                ],
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Right: Sticky Selected Employee Detail Card
          Expanded(
            flex: 35,
            child: AttendanceDetailCard(
              record: selectedRecord,
              selectedDate: repo.selectedDate,
              repository: repo,
              onCorrectPressed: selectedRecord != null
                  ? () => _openCorrectionDialog(selectedRecord)
                  : null,
            ),
          ),
        ],
      );
    }

    // Tablet or Mobile Layout
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Daily Attendance Records',
                            style: AppTextStyles.h2(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFF1F5F9),
                            borderRadius: AppDimensions.roundedSmall,
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                            ),
                          ),
                          child: Text(
                            dateStr,
                            style: AppTextStyles.caption(
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${records.length} employee records for $dayName.',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          filterBar,
          const SizedBox(height: 10),
          if (records.isEmpty)
            _buildEmptyState(dateStr, isDark)
          else if (isMobile)
            _buildMobileCardsList(records, isDark)
          else ...[
            _buildDesktopTable(records, selectedRecord, isDark),
            if (isTablet) ...[
              const SizedBox(height: 12),
              AttendanceDetailCard(
                record: selectedRecord,
                selectedDate: repo.selectedDate,
                repository: repo,
                onCorrectPressed: selectedRecord != null
                    ? () => _openCorrectionDialog(selectedRecord)
                    : null,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _statusFilterChip(String label, int count, bool isDark) {
    final repo = widget.attendanceRepo;
    final isSelected =
        repo.selectedStatusFilter.toLowerCase() == label.toLowerCase();

    Color accentColor;
    switch (label.toLowerCase()) {
      case 'present':
        accentColor = AppColors.present;
        break;
      case 'half day':
        accentColor = AppColors.halfDay;
        break;
      case 'leave':
        accentColor = AppColors.leave;
        break;
      case 'absent':
        accentColor = AppColors.absent;
        break;
      case 'week off':
        accentColor = AppColors.weekOff;
        break;
      default:
        accentColor = AppColors.primary;
    }

    return InkWell(
      onTap: () => repo.setStatusFilter(label),
      borderRadius: AppDimensions.roundedFull,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: isDark ? 0.22 : 0.14)
              : (isDark ? const Color(0xFF111927) : const Color(0xFFF1F5F9)),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isSelected
                ? accentColor
                : (isDark ? const Color(0xFF1F2D42) : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTextStyles.caption(
                color: isSelected
                    ? (isDark ? Colors.white : accentColor)
                    : (isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary),
                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected
                    ? accentColor
                    : (isDark
                          ? const Color(0xFF1A2638)
                          : const Color(0xFFE2E8F0)),
                borderRadius: AppDimensions.roundedFull,
              ),
              child: Text(
                '$count',
                style: AppTextStyles.caption(
                  color: isSelected
                      ? Colors.white
                      : (isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted),
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String dateStr, bool isDark) {
    final repo = widget.attendanceRepo;
    final nowIst = FirestoreService.nowIst;
    final todayMidnight = DateTime(nowIst.year, nowIst.month, nowIst.day);
    final selMidnight = DateTime(repo.selectedDate.year, repo.selectedDate.month, repo.selectedDate.day);
    final isFuture = selMidnight.isAfter(todayMidnight);
    final isSunday = repo.selectedDate.weekday == DateTime.sunday;

    String title;
    String message;
    IconData icon;
    Color iconColor;

    if (isSunday) {
      title = 'Sunday (Weekly Off)';
      message = 'No employee attendance data is recorded on Sundays ($dateStr).';
      icon = Icons.event_busy_outlined;
      iconColor = AppColors.error;
    } else if (isFuture) {
      title = 'Future Date Selected';
      message = 'No attendance data available for future dates ($dateStr).';
      icon = Icons.update_outlined;
      iconColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    } else {
      title = 'No attendance data available for this date';
      message = 'There are no matching employee check-in or leave records for $dateStr.';
      icon = Icons.event_note_outlined;
      iconColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSunday
                  ? AppColors.error.withValues(alpha: 0.12)
                  : (isDark ? const Color(0xFF162032) : const Color(0xFFF1F5F9)),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 38,
              color: iconColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: AppTextStyles.h3(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          if (!isFuture && !isSunday) ...[
            const SizedBox(height: 14),
            ActionButton(
              icon: Icons.add,
              text: 'Manual Correction / Add',
              variant: ButtonVariant.secondary,
              onPressed: () => _openCorrectionDialog(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopTable(
    List<AttendanceRecord> records,
    AttendanceRecord? selectedRecord,
    bool isDark,
  ) {
    final border = isDark ? const Color(0xFF1F2D42) : const Color(0xFFE2E8F0);
    final repo = widget.attendanceRepo;

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(3.4),
        1: FlexColumnWidth(1.4),
        2: FlexColumnWidth(1.0),
        3: FlexColumnWidth(1.0),
        4: FlexColumnWidth(1.0),
        5: FlexColumnWidth(1.1),
        6: FlexColumnWidth(0.5),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: border, width: 1)),
          ),
          children: [
            _tableHeader('Employee', isDark),
            _tableHeader('Status', isDark),
            _tableHeader('Check-In', isDark),
            _tableHeader('Check-Out', isDark),
            _tableHeader('Work Duration', isDark),
            _tableHeader('Location', isDark),
            _tableHeader('Action', isDark),
          ],
        ),
        ...records.map((r) {
          final isSelected =
              selectedRecord != null &&
              (selectedRecord.uid == r.uid ||
                  selectedRecord.employeeId == r.employeeId);

          final hasCheckIn =
              r.checkIn.isNotEmpty &&
              r.checkIn != '--' &&
              r.checkIn != '-- : --';
          final hasCheckOut =
              r.checkOut.isNotEmpty &&
              r.checkOut != '--' &&
              r.checkOut != '-- : --';
          final hasWorkTime =
              r.workTime.isNotEmpty &&
              r.workTime != '--' &&
              r.workTime != '00h 00m';

          return TableRow(
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.08)
                  : null,
              border: Border(
                bottom: BorderSide(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.4)
                      : border.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
            ),
            children: [
              // 1. Employee
              InkWell(
                onTap: () {
                  repo.selectEmployeeId(r.uid ?? r.employeeId);
                },
                borderRadius: AppDimensions.roundedSmall,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  child: Row(
                    children: [
                      EmployeeAvatar(
                        initials: r.initials,
                        photoUrl: r.photoUrl,
                        size: 36,
                        isCircle: true,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              r.employeeName.isNotEmpty && r.employeeName.toLowerCase() != 'employee'
                                  ? r.employeeName
                                  : (r.employeeId.isNotEmpty ? r.employeeId : 'Employee'),
                              style: AppTextStyles.body(
                                color: isSelected
                                    ? AppColors.primary
                                    : (isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.lightTextPrimary),
                                weight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              r.employeeId,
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
              ),

              // 2. Status
              InkWell(
                onTap: () => repo.selectEmployeeId(r.uid ?? r.employeeId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge.fromStatus(
                      r.status,
                      style: BadgeStyle.pill,
                    ),
                  ),
                ),
              ),

              // 3. Check-In
              InkWell(
                onTap: () => repo.selectEmployeeId(r.uid ?? r.employeeId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  child: Text(
                    hasCheckIn ? r.checkIn : '—',
                    style: AppTextStyles.bodySmall(
                      color: hasCheckIn
                          ? (isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary)
                          : (isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted),
                      weight: hasCheckIn ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),

              // 4. Check-Out
              InkWell(
                onTap: () => repo.selectEmployeeId(r.uid ?? r.employeeId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  child: Text(
                    hasCheckOut ? r.checkOut : '—',
                    style: AppTextStyles.bodySmall(
                      color: hasCheckOut
                          ? (isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary)
                          : (isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted),
                      weight: hasCheckOut ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),

              // 5. Work Duration
              InkWell(
                onTap: () => repo.selectEmployeeId(r.uid ?? r.employeeId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  child: Text(
                    hasWorkTime ? r.workTime : '—',
                    style: AppTextStyles.bodySmall(
                      color: hasWorkTime
                          ? (isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary)
                          : (isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted),
                      weight: hasWorkTime ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),

              // 6. Location
              InkWell(
                onTap: () => repo.selectEmployeeId(r.uid ?? r.employeeId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        r.locationVerified
                            ? Icons.verified_outlined
                            : Icons.warning_amber_rounded,
                        size: 15,
                        color: r.locationVerified
                            ? AppColors.present
                            : AppColors.error,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          r.locationVerified ? 'Verified' : 'Unverified',
                          style: AppTextStyles.caption(
                            color: r.locationVerified
                                ? AppColors.present
                                : AppColors.error,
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

              // 7. Action
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 2,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                    hoverColor: AppColors.primary.withValues(alpha: 0.15),
                    splashRadius: 16,
                    tooltip: 'Edit / Manual Correction',
                    onPressed: () => _openEmployeeDetailModal(r),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildMobileCardsList(List<AttendanceRecord> records, bool isDark) {
    final border = isDark ? const Color(0xFF1F2D42) : const Color(0xFFE2E8F0);

    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final r = records[index];
        final hasCheckIn =
            r.checkIn.isNotEmpty && r.checkIn != '--' && r.checkIn != '-- : --';
        final hasCheckOut =
            r.checkOut.isNotEmpty &&
            r.checkOut != '--' &&
            r.checkOut != '-- : --';
        final hasWorkTime =
            r.workTime.isNotEmpty &&
            r.workTime != '--' &&
            r.workTime != '00h 00m';

        return InkWell(
          onTap: () => _openEmployeeDetailModal(r),
          borderRadius: AppDimensions.roundedMedium,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111927) : const Color(0xFFF8FAFC),
              borderRadius: AppDimensions.roundedMedium,
              border: Border.all(color: border),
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
                          EmployeeAvatar(
                            initials: r.initials,
                            photoUrl: r.photoUrl,
                            size: 36,
                            isCircle: true,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.employeeName.isNotEmpty && r.employeeName.toLowerCase() != 'employee'
                                      ? r.employeeName
                                      : (r.employeeId.isNotEmpty ? r.employeeId : 'Employee'),
                                  style: AppTextStyles.body(
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                    weight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  r.employeeId,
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
                    const SizedBox(width: 8),
                    StatusBadge.fromStatus(r.status, style: BadgeStyle.pill),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'In: ${hasCheckIn ? r.checkIn : "--"} | Out: ${hasCheckOut ? r.checkOut : "--"}',
                        style: AppTextStyles.caption(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Work: ${hasWorkTime ? r.workTime : "--"}',
                      style: AppTextStyles.caption(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          r.locationVerified
                              ? Icons.location_on
                              : Icons.location_off,
                          size: 14,
                          color: r.locationVerified
                              ? AppColors.present
                              : AppColors.error,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          r.locationVerified ? 'Location OK' : 'GPS Warning',
                          style: AppTextStyles.caption(
                            color: r.locationVerified
                                ? AppColors.present
                                : AppColors.error,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 14),
                      label: const Text('Correct'),
                      onPressed: () => _openCorrectionDialog(r),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tableHeader(String label, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Text(
        label,
        style: AppTextStyles.caption(
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          weight: FontWeight.w600,
        ),
      ),
    );
  }
}
