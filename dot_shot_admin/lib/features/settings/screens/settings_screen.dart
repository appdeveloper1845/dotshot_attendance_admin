import 'package:flutter/material.dart';
import 'package:get/get.dart' hide ScreenType;
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../data/repositories/settings_data_repository.dart';
import '../../../widgets/common/action_button.dart';
import '../controllers/settings_controller.dart';

class SettingsScreen extends StatefulWidget {
  final SettingsController? controller;
  final ThemeController? themeProvider;

  const SettingsScreen({
    super.key,
    this.controller,
    this.themeProvider,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  SettingsController get _ctrl => widget.controller ?? SettingsController.to;
  ThemeController get _theme => widget.themeProvider ?? _ctrl.themeController;

  static String _formatTime(int hour, int minute) {
    final dt = DateTime(2026, 1, 1, hour, minute);
    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> _saveSettings() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final res = await _ctrl.saveSettings();
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: res.ok ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Row(
          children: [
            Icon(
              res.ok ? Icons.check_circle_outline : Icons.error_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                res.message,
                style: AppTextStyles.body(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _revertChanges() {
    _ctrl.revertFormToPersisted();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: _theme.isDark ? AppColors.darkCard : AppColors.lightCard,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Text(
          'Reverted unsaved changes to persisted settings.',
          style: AppTextStyles.body(
            color: _theme.isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final ctrl = _ctrl;
      final isDark = _theme.isDark;
      final screenType = ResponsiveBreakpoints.getScreenType(context);
      final isMobile = screenType == ScreenType.mobile;
      final isLoading = ctrl.isLoading.value;
      final isSaving = ctrl.isSaving.value;
      final error = ctrl.errorMessage.value;
      final canEdit = ctrl.canEditSettings;

      if (isLoading) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 28,
          vertical: isMobile ? 14 : 18,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (error != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              error,
                              style: AppTextStyles.bodySmall(
                                color: AppColors.error,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: ctrl.loadSettings,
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
                    ),
                    const SizedBox(height: 14),
                  ],
                  _buildSectionCard(
                    isDark: isDark,
                    icon: Icons.palette_outlined,
                    title: 'Appearance & UI Theme',
                    subtitle: 'Saved locally on this device.',
                    child: _buildAppearanceContent(isDark, isMobile),
                  ),
                  SizedBox(height: isMobile ? 14 : 18),
                  _buildSectionCard(
                    isDark: isDark,
                    icon: Icons.alarm_on_outlined,
                    title: 'Attendance Shift Rules (Read-Only)',
                    subtitle:
                        'Active rules sourced from verified app configuration. Schema editing is disabled until company policy changes are approved.',
                    child: _buildAttendanceContent(isDark),
                  ),
                  SizedBox(height: isMobile ? 14 : 18),
                  _buildSectionCard(
                    isDark: isDark,
                    icon: Icons.business_outlined,
                    title: 'Organization Information',
                    subtitle: canEdit
                        ? 'Persisted to Firestore (settings/organization).'
                        : 'Read-only: only administrators can modify organization settings.',
                    child: _buildCompanyContent(isDark, isMobile, canEdit),
                  ),
                  SizedBox(height: isMobile ? 16 : 20),
                  if (canEdit)
                    _buildBottomActionBar(isDark, isMobile, isSaving),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildSectionCard({
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkBackground
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.h3(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ).copyWith(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.caption(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: borderColor),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }

  Widget _buildAppearanceContent(bool isDark, bool isMobile) {
    final darkCard = _ThemeOptionCard(
      title: 'Dark Mode',
      subtitle: 'DotShot dark palette (#090A0F / #131620)',
      icon: Icons.dark_mode_rounded,
      isSelected: isDark,
      isDark: isDark,
      onTap: () => _ctrl.setThemeMode(ThemeMode.dark),
    );
    final lightCard = _ThemeOptionCard(
      title: 'Light Mode',
      subtitle: 'Clean bright modern layout',
      icon: Icons.light_mode_rounded,
      isSelected: !isDark,
      isDark: isDark,
      onTap: () => _ctrl.setThemeMode(ThemeMode.light),
    );

    if (isMobile) {
      return Column(children: [darkCard, const SizedBox(height: 12), lightCard]);
    }
    return Row(
      children: [
        Expanded(child: darkCard),
        const SizedBox(width: 12),
        Expanded(child: lightCard),
      ],
    );
  }

  Widget _buildAttendanceContent(bool isDark) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final startStr = _formatTime(
      AppConstants.officeStartHour,
      AppConstants.officeStartMinute,
    );
    final lateStr = _formatTime(
      AppConstants.lateCutoffHour,
      AppConstants.lateCutoffMinute,
    );
    final endStr = _formatTime(
      AppConstants.officeEndHour,
      AppConstants.officeEndMinute,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          _buildRuleRow('Office Shift Start', startStr, isDark, isHighlight: true),
          Divider(height: 1, color: borderColor),
          _buildRuleRow('Late Arrival Cutoff', lateStr, isDark),
          Divider(height: 1, color: borderColor),
          _buildRuleRow('Office Shift End', endStr, isDark),
          Divider(height: 1, color: borderColor),
          _buildRuleRow(
            'Full-Day / Half-Day Rule',
            '≥ 300 min Full Day • ≥ 60 min Half Day',
            isDark,
          ),
          Divider(height: 1, color: borderColor),
          _buildRuleRow('Weekly Off', 'Sunday (Auto-flagged)', isDark),
        ],
      ),
    );
  }

  Widget _buildRuleRow(
    String label,
    String value,
    bool isDark, {
    bool isHighlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: AppTextStyles.caption(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.caption(
                color: isHighlight
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary),
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompanyContent(bool isDark, bool isMobile, bool canEdit) {
    final nameField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Organization Name',
          style: AppTextStyles.caption(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _ctrl.companyNameController,
          enabled: canEdit,
          validator: (val) =>
              SettingsDataRepository.validateOrganizationSettings(
            companyName: val ?? '',
            adminAlertEmail: _ctrl.adminEmailController.text.isEmpty
                ? 'valid@example.com'
                : _ctrl.adminEmailController.text,
          )?.contains('Organization') == true
                  ? SettingsDataRepository.validateOrganizationSettings(
                      companyName: val ?? '',
                      adminAlertEmail: 'valid@example.com',
                    )
                  : null,
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          decoration: _inputDecoration(
            isDark: isDark,
            hintText: 'Company Name',
            prefixIcon: Icons.apartment_outlined,
          ),
        ),
      ],
    );

    final emailField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Admin Alert Email',
          style: AppTextStyles.caption(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _ctrl.adminEmailController,
          enabled: canEdit,
          keyboardType: TextInputType.emailAddress,
          validator: (val) =>
              SettingsDataRepository.validateOrganizationSettings(
            companyName: 'Dot Shot',
            adminAlertEmail: val ?? '',
          ),
          style: AppTextStyles.body(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          decoration: _inputDecoration(
            isDark: isDark,
            hintText: 'alerts@company.com',
            prefixIcon: Icons.mail_outline,
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(children: [nameField, const SizedBox(height: 12), emailField]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: nameField),
        const SizedBox(width: 12),
        Expanded(child: emailField),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required bool isDark,
    required String hintText,
    required IconData prefixIcon,
  }) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return InputDecoration(
      filled: true,
      fillColor: isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC),
      hintText: hintText,
      prefixIcon: Icon(
        prefixIcon,
        size: 19,
        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  Widget _buildBottomActionBar(bool isDark, bool isMobile, bool isSaving) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ActionButton(
                  icon: isSaving
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_outline_rounded,
                  text: isSaving ? 'Saving...' : 'Save Settings',
                  variant: ButtonVariant.primary,
                  onPressed: isSaving ? null : _saveSettings,
                ),
                TextButton.icon(
                  onPressed: isSaving ? null : _revertChanges,
                  icon: const Icon(Icons.undo_rounded, size: 17),
                  label: const Text('Revert Changes'),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: isSaving ? null : _revertChanges,
                  icon: const Icon(Icons.undo_rounded, size: 17),
                  label: const Text('Revert Changes'),
                ),
                ActionButton(
                  icon: isSaving
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_outline_rounded,
                  text: isSaving ? 'Saving...' : 'Save Settings',
                  variant: ButtonVariant.primary,
                  onPressed: isSaving ? null : _saveSettings,
                ),
              ],
            ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryTint
              : (isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary
                    : (isDark ? AppColors.darkCard : const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? Colors.white
                    : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyMedium(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary),
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.caption(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
