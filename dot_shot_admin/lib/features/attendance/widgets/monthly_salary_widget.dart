import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' hide ScreenType;
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../controllers/salary_controller.dart';
import '../models/salary_calculation.dart';
import '../models/salary_record.dart';

/// Theme-aware surface and text palette resolved strictly from the active
/// [ThemeData] and [ColorScheme] so Light and Dark modes both render cleanly.
class _SalaryPalette {
  final bool isDark;
  final Color card;
  final Color subSurface;
  final Color inputFill;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color warningText;
  final Color warningBg;
  final Color disabledBg;
  final Color disabledFg;
  final List<BoxShadow> cardShadow;

  const _SalaryPalette({
    required this.isDark,
    required this.card,
    required this.subSurface,
    required this.inputFill,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.warningText,
    required this.warningBg,
    required this.disabledBg,
    required this.disabledFg,
    required this.cardShadow,
  });

  factory _SalaryPalette.of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final fallbackBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fallbackInput =
        isDark ? AppColors.darkInputFill : AppColors.lightInputFill;

    return _SalaryPalette(
      isDark: isDark,
      card: scheme.surface,
      subSurface: theme.scaffoldBackgroundColor,
      inputFill: theme.inputDecorationTheme.fillColor ?? fallbackInput,
      border: theme.dividerTheme.color ?? fallbackBorder,
      textPrimary: scheme.onSurface,
      textSecondary:
          isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
      textMuted: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
      primary: AppColors.primary,
      warningText: isDark ? AppColors.warning : const Color(0xFFB45309),
      warningBg: AppColors.warning.withValues(alpha: isDark ? 0.14 : 0.10),
      disabledBg: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.06),
      disabledFg: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
      cardShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

/// Responsive Monthly Employee Salary Calculator & Payroll panel embedded in
/// the Attendance screen for a selected employee.
///
/// Adapts seamlessly to the active Light or Dark [ThemeData]/[ColorScheme]
/// while preserving DotShot orange (`#FF6508`) highlights and pure GetX
/// reactivity (`Obx` over [SalaryController]).
class MonthlySalaryWidget extends StatefulWidget {
  final SalaryController controller;

  const MonthlySalaryWidget({
    super.key,
    required this.controller,
  });

  @override
  State<MonthlySalaryWidget> createState() => _MonthlySalaryWidgetState();
}

class _MonthlySalaryWidgetState extends State<MonthlySalaryWidget> {
  final TextEditingController _salaryTextCtrl = TextEditingController();
  Worker? _inputWorker;
  bool _isEditingLocally = false;

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  @override
  void initState() {
    super.initState();
    _salaryTextCtrl.text = widget.controller.monthlySalaryInputRx.value;
    _inputWorker = ever<String>(
      widget.controller.monthlySalaryInputRx,
      (val) {
        if (_isEditingLocally) return;
        if (_salaryTextCtrl.text != val) {
          _salaryTextCtrl.value = TextEditingValue(
            text: val,
            selection: TextSelection.collapsed(offset: val.length),
          );
        }
      },
    );
  }

  @override
  void dispose() {
    _inputWorker?.dispose();
    _salaryTextCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndSave(
    BuildContext context,
    SalaryRecordStatus status,
    SalaryCalculationResult calc,
    String employeeName,
    String monthLabel,
  ) async {
    final isFinalize = status == SalaryRecordStatus.finalized;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final palette = _SalaryPalette.of(ctx);
        return AlertDialog(
          backgroundColor: palette.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: AppDimensions.roundedLarge,
            side: BorderSide(color: palette.border),
          ),
          title: Text(
            isFinalize
                ? 'Finalize Monthly Payroll?'
                : 'Save Payroll as ${status.label}?',
            style: AppTextStyles.h3(color: palette.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$employeeName • $monthLabel',
                style: AppTextStyles.body(
                  color: palette.textSecondary,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Base Salary: ${_currency.format(calc.monthlySalary)}\n'
                'Payable Units: ${_formatUnits(calc.payableDayEquivalents)} / ${calc.totalWorkingDays} days\n'
                'Total Deductions: ${_currency.format(calc.totalDeductions)}\n'
                'Final Payable: ${_currency.format(calc.finalSalary)}',
                style: AppTextStyles.bodySmall(color: palette.textPrimary),
              ),
              if (isFinalize) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.warningBg,
                    borderRadius: AppDimensions.roundedSmall,
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    'Finalized payroll snapshots are locked against silent overwrites. Future changes will require a controlled revision with an audit reason.',
                    style: AppTextStyles.caption(color: palette.warningText),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: palette.textSecondary,
              ),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isFinalize ? AppColors.success : palette.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isFinalize ? 'Confirm Finalize' : 'Confirm Save'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final res = await widget.controller.saveRecord(status);
    messenger?.showSnackBar(
      SnackBar(
        backgroundColor: res.ok ? AppColors.success : AppColors.error,
        content: Text(
          res.message,
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _openRevisionDialog(
    BuildContext context,
    SalaryCalculationResult calc,
    String employeeName,
    String monthLabel,
  ) async {
    final reasonCtrl = TextEditingController();
    String? localError;

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          final palette = _SalaryPalette.of(ctx);
          return AlertDialog(
            backgroundColor: palette.card,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedLarge,
              side: BorderSide(color: palette.border),
            ),
            title: Text(
              'Revise Finalized Payroll',
              style: AppTextStyles.h3(color: palette.textPrimary),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$employeeName • $monthLabel',
                  style: AppTextStyles.bodySmall(
                    color: palette.textSecondary,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'New Final Payable: ${_currency.format(calc.finalSalary)}',
                  style: AppTextStyles.body(
                    color: palette.primary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  style: AppTextStyles.body(color: palette.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Revision Reason (Required)',
                    labelStyle:
                        AppTextStyles.bodySmall(color: palette.textSecondary),
                    hintText:
                        'e.g. Updated after late checkout verification on 18 Dec',
                    hintStyle: AppTextStyles.caption(color: palette.textMuted),
                    errorText: localError,
                    filled: true,
                    fillColor: palette.inputFill,
                    border: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      borderSide: BorderSide(color: palette.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      borderSide: BorderSide(color: palette.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppDimensions.roundedMedium,
                      borderSide:
                          BorderSide(color: palette.primary, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: palette.textSecondary,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (reasonCtrl.text.trim().length < 5) {
                    setStateDialog(() {
                      localError = 'Please enter at least 5 characters.';
                    });
                    return;
                  }
                  Navigator.pop(ctx, reasonCtrl.text.trim());
                },
                child: const Text('Save Revision'),
              ),
            ],
          );
        },
      ),
    );
    reasonCtrl.dispose();

    if (reason == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final res = await widget.controller.reviseFinalized(reason: reason);
    messenger?.showSnackBar(
      SnackBar(
        backgroundColor: res.ok ? AppColors.success : AppColors.error,
        content: Text(
          res.message,
          style: AppTextStyles.body(color: Colors.white),
        ),
      ),
    );
  }

  static String _formatUnits(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final palette = _SalaryPalette.of(context);
    final ctrl = widget.controller;

    return Obx(() {
      final emp = ctrl.selectedEmployeeRx.value;
      if (!ctrl.isAuthorizedAdmin) {
        return _buildRestrictedCard(palette);
      }
      if (emp == null) {
        return const SizedBox.shrink();
      }

      final monthLabel = ctrl.selectedMonthLabelRx.value;
      final saved = ctrl.savedRecordRx.value;
      final calc = ctrl.calculationRx.value;
      final isLoading = ctrl.isLoadingRecord.value;
      final isSaving = ctrl.isSaving.value;
      final error = ctrl.errorMessageRx.value;
      final success = ctrl.successMessageRx.value;
      final inputError = ctrl.inputErrorRx.value;

      return Container(
        key: const Key('monthly_salary_widget'),
        width: double.infinity,
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: AppDimensions.roundedLarge,
          border: Border.all(color: palette.border),
          boxShadow: palette.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              palette,
              emp.cleanName,
              emp.id,
              monthLabel,
              saved,
              isMobile,
            ),
            const SizedBox(height: 12),

            // Loading / Error / Success feedback banners
            if (isLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(
                  color: palette.primary,
                  backgroundColor: palette.subSurface,
                ),
              ),

            if (error != null) ...[
              _Banner(
                icon: Icons.error_outline,
                color: AppColors.error,
                textColor: palette.textPrimary,
                text: error,
                actionLabel: 'Retry',
                onAction: ctrl.retryLoadSavedRecord,
              ),
              const SizedBox(height: 12),
            ],

            if (success != null) ...[
              _Banner(
                icon: Icons.check_circle_outline,
                color: AppColors.success,
                textColor: palette.textPrimary,
                text: success,
              ),
              const SizedBox(height: 12),
            ],

            // Base salary input row
            _buildSalaryInputSection(
              palette: palette,
              ctrl: ctrl,
              inputError: inputError,
              isMobile: isMobile,
              saved: saved,
              joiningDate: emp.joiningDate,
            ),

            const SizedBox(height: 12),

            if (calc == null)
              Container(
                key: const Key('salary_empty_prompt_card'),
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.subSurface,
                  borderRadius: AppDimensions.roundedMedium,
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calculate_outlined,
                      color: palette.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Enter the employee\'s monthly base salary above to calculate payable salary from actual attendance, leaves, and holidays.',
                        style: AppTextStyles.bodySmall(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              if (calc.hasZeroWorkingDays) ...[
                _Banner(
                  icon: Icons.info_outline,
                  color: AppColors.info,
                  textColor: palette.textPrimary,
                  text:
                      'Zero scheduled working days in $monthLabel (after excluding weekly offs, holidays, and dates outside employment). Final payable salary is safely ₹0.00.',
                ),
                const SizedBox(height: 12),
              ],

              // Forgot Checkout review block
              if (calc.unresolvedForgotCheckoutDates.isNotEmpty ||
                  calc.appliedForgotCheckoutResolutions.isNotEmpty) ...[
                _buildForgotCheckoutReviewPanel(palette, ctrl, calc, isMobile),
                const SizedBox(height: 12),
              ],

              // Final Salary Highlight Card
              _buildPayableSummaryCard(palette, calc, isMobile),
              const SizedBox(height: 12),

              // Complete Breakdown Grid
              _buildBreakdownGrid(palette, calc, isMobile),
              const SizedBox(height: 12),

              // Audit & Saved Snapshot Metadata
              if (saved != null) ...[
                _buildAuditMeta(palette, saved),
                const SizedBox(height: 12),
              ],

              // Action buttons
              _buildActionButtons(
                context: context,
                palette: palette,
                calc: calc,
                saved: saved,
                isSaving: isSaving,
                isMobile: isMobile,
                employeeName: emp.cleanName,
                monthLabel: monthLabel,
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildRestrictedCard(_SalaryPalette palette) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(color: palette.border),
        boxShadow: palette.cardShadow,
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, color: palette.warningText, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly Salary Calculator (Admin Only)',
                  style: AppTextStyles.body(
                    color: palette.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Only authorized administrators can view, calculate, or save employee salary records.',
                  style: AppTextStyles.caption(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    _SalaryPalette palette,
    String employeeName,
    String employeeId,
    String monthLabel,
    SalaryRecord? saved,
    bool isMobile,
  ) {
    final statusLabel = saved?.status.label ?? 'Not Saved';
    final statusColor = saved == null
        ? palette.textMuted
        : saved.status == SalaryRecordStatus.finalized
            ? AppColors.success
            : saved.status == SalaryRecordStatus.calculated
                ? AppColors.info
                : palette.warningText;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: palette.isDark ? 0.14 : 0.10),
        borderRadius: AppDimensions.roundedFull,
        border: Border.all(color: statusColor.withValues(alpha: 0.45)),
      ),
      child: Text(
        saved != null && saved.revisionNumber > 1
            ? '$statusLabel • Rev #${saved.revisionNumber}'
            : statusLabel,
        style: AppTextStyles.caption(
          color: statusColor,
          weight: FontWeight.w700,
        ),
      ),
    );

    final titleBlock = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primaryTint,
            borderRadius: AppDimensions.roundedSmall,
          ),
          child: Icon(
            Icons.payments_outlined,
            color: palette.primary,
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Monthly Salary Calculator',
                style: AppTextStyles.h3(color: palette.textPrimary),
              ),
              Text(
                '$employeeName ($employeeId) • $monthLabel',
                style: AppTextStyles.caption(
                  color: palette.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 8),
          badge,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        badge,
      ],
    );
  }

  Widget _buildSalaryInputSection({
    required _SalaryPalette palette,
    required SalaryController ctrl,
    required String? inputError,
    required bool isMobile,
    required SalaryRecord? saved,
    required String joiningDate,
  }) {
    final field = TextField(
      key: const Key('monthly_salary_input'),
      controller: _salaryTextCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
      ],
      style: AppTextStyles.body(
        color: palette.textPrimary,
        weight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        labelText: 'Monthly Base Salary (₹)',
        labelStyle: AppTextStyles.bodySmall(color: palette.textSecondary),
        hintText: 'e.g. 30000',
        hintStyle: AppTextStyles.bodySmall(color: palette.textMuted),
        prefixText: '₹ ',
        prefixStyle: AppTextStyles.body(
          color: palette.primary,
          weight: FontWeight.w700,
        ),
        errorText: inputError,
        filled: true,
        fillColor: palette.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: AppDimensions.roundedMedium,
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppDimensions.roundedMedium,
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppDimensions.roundedMedium,
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
      ),
      onChanged: (val) {
        _isEditingLocally = true;
        ctrl.setMonthlySalaryInput(val);
        _isEditingLocally = false;
      },
    );

    final info = Container(
      key: const Key('salary_policy_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.subSurface,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Schedule & Joining Policy',
            style: AppTextStyles.caption(
              color: palette.textPrimary,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Joining: ${joiningDate.isNotEmpty ? joiningDate : 'N/A'} • Approved leaves are unpaid • Pending leaves are not deducted.',
            style: AppTextStyles.caption(color: palette.textSecondary),
          ),
          if (saved != null) ...[
            const SizedBox(height: 2),
            Text(
              'Saved base: ${_currency.format(saved.monthlySalary)}',
              style: AppTextStyles.caption(
                color: palette.primary,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          const SizedBox(height: 8),
          info,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 4, child: field),
        const SizedBox(width: 12),
        Expanded(flex: 6, child: info),
      ],
    );
  }

  Widget _buildForgotCheckoutReviewPanel(
    _SalaryPalette palette,
    SalaryController ctrl,
    SalaryCalculationResult calc,
    bool isMobile,
  ) {
    final allDates = <String>{
      ...calc.unresolvedForgotCheckoutDates,
      ...calc.appliedForgotCheckoutResolutions.keys,
    }.toList()
      ..sort();

    return Container(
      key: const Key('forgot_checkout_review_panel'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.warningBg,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: palette.warningText,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  calc.hasUnresolvedForgotCheckouts
                      ? 'Admin Review Required: ${calc.unresolvedForgotCheckoutDays} Forgot Checkout day(s)'
                      : 'Forgot Checkout Resolutions Applied (${allDates.length})',
                  style: AppTextStyles.bodySmall(
                    color: palette.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Unresolved Forgot Checkout records are NOT automatically marked absent and block Finalize until reviewed. Select a payroll resolution below or correct the check-out time in Attendance.',
            style: AppTextStyles.caption(color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          ...allDates.map((dateKey) {
            final current = ctrl.forgotCheckoutResolutions[dateKey];
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: AppDimensions.roundedSmall,
                  border: Border.all(color: palette.border),
                ),
                child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dateKey,
                            style: AppTextStyles.caption(
                              color: palette.textPrimary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _resolutionDropdown(palette, ctrl, dateKey, current),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Text(
                              dateKey,
                              style: AppTextStyles.bodySmall(
                                color: palette.textPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 190,
                            child: _resolutionDropdown(
                              palette,
                              ctrl,
                              dateKey,
                              current,
                            ),
                          ),
                        ],
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _resolutionDropdown(
    _SalaryPalette palette,
    SalaryController ctrl,
    String dateKey,
    SalaryDayResolution? current,
  ) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<SalaryDayResolution?>(
        key: Key('forgot_resolution_$dateKey'),
        value: current,
        isExpanded: true,
        isDense: true,
        dropdownColor: palette.card,
        iconEnabledColor: palette.textSecondary,
        style: AppTextStyles.caption(color: palette.textPrimary),
        hint: Text(
          'Select resolution...',
          style: AppTextStyles.caption(color: palette.warningText),
        ),
        items: [
          DropdownMenuItem<SalaryDayResolution?>(
            value: null,
            child: Text(
              'Unresolved (Hold)',
              style: AppTextStyles.caption(color: palette.textPrimary),
            ),
          ),
          ...SalaryDayResolution.values.map(
            (r) => DropdownMenuItem<SalaryDayResolution?>(
              value: r,
              child: Text(
                r.label,
                style: AppTextStyles.caption(color: palette.textPrimary),
              ),
            ),
          ),
        ],
        onChanged: (val) => ctrl.setForgotCheckoutResolution(dateKey, val),
      ),
    );
  }

  Widget _buildPayableSummaryCard(
    _SalaryPalette palette,
    SalaryCalculationResult calc,
    bool isMobile,
  ) {
    final items = [
      _SummaryMetric(
        palette: palette,
        label: 'Final Payable Salary',
        value: _currency.format(calc.finalSalary),
        accent: palette.primary,
        valueKey: const Key('final_payable_salary_value'),
      ),
      _SummaryMetric(
        palette: palette,
        label: 'Per-Day Salary',
        value: _currency.format(calc.perDaySalary),
        accent: AppColors.info,
      ),
      _SummaryMetric(
        palette: palette,
        label: 'Total Deductions',
        value: _currency.format(calc.totalDeductions),
        accent: AppColors.error,
      ),
      _SummaryMetric(
        palette: palette,
        label: 'Payable Days',
        value:
            '${_formatUnits(calc.payableDayEquivalents)} / ${calc.totalWorkingDays}',
        accent: AppColors.success,
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: items[0]),
              const SizedBox(width: 8),
              Expanded(child: items[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: items[2]),
              const SizedBox(width: 8),
              Expanded(child: items[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: items[i]),
        ],
      ],
    );
  }

  Widget _buildBreakdownGrid(
    _SalaryPalette palette,
    SalaryCalculationResult calc,
    bool isMobile,
  ) {
    final rows = <(String, String, Color)>[
      ('Monthly Base Salary', _currency.format(calc.monthlySalary), palette.textPrimary),
      ('Scheduled Working Days', '${calc.totalWorkingDays}', palette.textPrimary),
      ('Full Days (× 1.0)', '${calc.fullDays}', AppColors.present),
      ('Half Days (× 0.5)', '${calc.halfDays}', palette.warningText),
      ('Absent Days (× 0.0)', '${calc.absentDays}', AppColors.absent),
      ('Approved Unpaid Leave (× 0.0)', '${calc.approvedUnpaidLeaveDays}', AppColors.leave),
      ('Pending Leave (Not Deducted)', '${calc.pendingLeaveDays}', AppColors.info),
      ('Weekly Offs (Excluded)', '${calc.weeklyOffDays}', palette.textSecondary),
      ('Holidays (Excluded)', '${calc.holidayDays}', AppColors.publicHoliday),
      if (calc.excludedFutureDays > 0)
        ('Future Dates (Excluded)', '${calc.excludedFutureDays}', palette.textMuted),
      (
        'Forgot Checkout (Pending Review)',
        '${calc.unresolvedForgotCheckoutDays}',
        calc.hasUnresolvedForgotCheckouts
            ? palette.warningText
            : palette.textMuted,
      ),
      (
        'Payable Day Equivalents',
        _formatUnits(calc.payableDayEquivalents),
        AppColors.success,
      ),
      (
        'Reconciliation Check',
        calc.isReconciled ? 'Balanced' : 'Check Mismatch',
        calc.isReconciled ? AppColors.success : AppColors.error,
      ),
    ];

    return Container(
      key: const Key('salary_breakdown_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.subSurface,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Attendance & Deduction Breakdown',
            style: AppTextStyles.bodySmall(
              color: palette.textPrimary,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: rows.map((entry) {
              return SizedBox(
                width: isMobile ? double.infinity : 260,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        entry.$1,
                        style: AppTextStyles.caption(
                          color: palette.textSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      entry.$2,
                      style: AppTextStyles.caption(
                        color: entry.$3,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAuditMeta(_SalaryPalette palette, SalaryRecord saved) {
    final df = DateFormat('dd MMM yyyy, hh:mm a');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.subSurface,
        borderRadius: AppDimensions.roundedSmall,
        border: Border.all(color: palette.border),
      ),
      child: Text(
        'Saved ${saved.status.label} • Doc: ${saved.id} • v${saved.calculationVersion} • Rev #${saved.revisionNumber}'
        '${saved.updatedAt != null ? ' • Updated ${df.format(saved.updatedAt!)}' : ''}'
        '${saved.revisionReason != null && saved.revisionReason!.isNotEmpty ? '\nLast Revision Reason: ${saved.revisionReason}' : ''}',
        style: AppTextStyles.caption(color: palette.textMuted),
      ),
    );
  }

  Widget _buildActionButtons({
    required BuildContext context,
    required _SalaryPalette palette,
    required SalaryCalculationResult calc,
    required SalaryRecord? saved,
    required bool isSaving,
    required bool isMobile,
    required String employeeName,
    required String monthLabel,
  }) {
    final isFinalized = saved?.isFinalized == true;

    if (isFinalized) {
      return SizedBox(
        width: isMobile ? double.infinity : null,
        child: ElevatedButton.icon(
          key: const Key('revise_finalized_payroll_btn'),
          style: ElevatedButton.styleFrom(
            backgroundColor: palette.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: palette.disabledBg,
            disabledForegroundColor: palette.disabledFg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          onPressed: isSaving || !calc.canFinalize
              ? null
              : () => _openRevisionDialog(
                    context,
                    calc,
                    employeeName,
                    monthLabel,
                  ),
          icon: const Icon(Icons.history_edu_outlined, size: 18),
          label: Text(
            calc.canFinalize
                ? 'Revise Finalized Payroll'
                : 'Resolve Forgot Checkout to Revise',
          ),
        ),
      );
    }

    final draftBtn = OutlinedButton.icon(
      key: const Key('save_draft_payroll_btn'),
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.textPrimary,
        disabledForegroundColor: palette.disabledFg,
        side: BorderSide(color: palette.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      ),
      onPressed: isSaving
          ? null
          : () => _confirmAndSave(
                context,
                SalaryRecordStatus.draft,
                calc,
                employeeName,
                monthLabel,
              ),
      icon: const Icon(Icons.save_outlined, size: 16),
      label: const Text('Save Draft'),
    );

    final calcBtn = OutlinedButton.icon(
      key: const Key('save_calculated_payroll_btn'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.info,
        disabledForegroundColor: palette.disabledFg,
        side: BorderSide(color: AppColors.info.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      ),
      onPressed: isSaving
          ? null
          : () => _confirmAndSave(
                context,
                SalaryRecordStatus.calculated,
                calc,
                employeeName,
                monthLabel,
              ),
      icon: const Icon(Icons.calculate_outlined, size: 16),
      label: const Text('Save Calculated'),
    );

    final finalizeBtn = ElevatedButton.icon(
      key: const Key('finalize_payroll_btn'),
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: palette.disabledBg,
        disabledForegroundColor: palette.disabledFg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onPressed: isSaving || !calc.canFinalize
          ? null
          : () => _confirmAndSave(
                context,
                SalaryRecordStatus.finalized,
                calc,
                employeeName,
                monthLabel,
              ),
      icon: const Icon(Icons.verified_outlined, size: 16),
      label: Text(
        calc.hasUnresolvedForgotCheckouts
            ? 'Review Forgot Checkout First'
            : 'Finalize Payroll',
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          finalizeBtn,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: draftBtn),
              const SizedBox(width: 8),
              Expanded(child: calcBtn),
            ],
          ),
        ],
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [draftBtn, calcBtn, finalizeBtn],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final _SalaryPalette palette;
  final String label;
  final String value;
  final Color accent;
  final Key? valueKey;

  const _SummaryMetric({
    required this.palette,
    required this.label,
    required this.value,
    required this.accent,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.subSurface,
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(
          color: accent.withValues(alpha: palette.isDark ? 0.35 : 0.40),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.caption(color: palette.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: valueKey,
              style: AppTextStyles.h3(color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color textColor;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Banner({
    required this.icon,
    required this.color,
    required this.textColor,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppDimensions.roundedMedium,
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.caption(
                color: textColor,
                weight: FontWeight.w500,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: color,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}
