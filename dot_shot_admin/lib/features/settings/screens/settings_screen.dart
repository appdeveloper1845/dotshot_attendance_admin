import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/theme_provider.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../widgets/common/action_button.dart';

class SettingsScreen extends StatefulWidget {
  final ThemeProvider themeProvider;
  const SettingsScreen({
    super.key,
    required this.themeProvider,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _companyNameController;
  late final TextEditingController _adminEmailController;
  late final TextEditingController _geofenceRadiusController;
  late final TextEditingController _gracePeriodController;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _companyNameController = TextEditingController(
      text: 'Dot Shot Digital',
    );
    _adminEmailController = TextEditingController(
      text: 'admin@dotshot.com',
    );
    _geofenceRadiusController = TextEditingController(
      text: '50',
    );
    _gracePeriodController = TextEditingController(
      text: '15',
    );
  }

  @override
  void dispose() {
    _companyNameController.dispose();
    _adminEmailController.dispose();
    _geofenceRadiusController.dispose();
    _gracePeriodController.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    setState(() {
      _isSaving = true;
    });
    await Future.delayed(
      const Duration(milliseconds: 300),
    );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        margin:  EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'System settings and rules saved successfully.',
                style: AppTextStyles.body(
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resetToDefaults() {
    setState(() {
      _companyNameController.text = 'Dot Shot Digital';
      _adminEmailController.text = 'admin@dotshot.com';
      _geofenceRadiusController.text = '50';
      _gracePeriodController.text = '15';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: widget.themeProvider.isDark ? AppColors.darkCard : AppColors.lightCard,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        content: Text(
          'Settings reset to system defaults.',
          style: AppTextStyles.body(
            color: widget.themeProvider.isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.themeProvider,
      builder: (context, _) {
        final isDark = widget.themeProvider.isDark;
        final screenType = ResponsiveBreakpoints.getScreenType(context);
        final isMobile = screenType == ScreenType.mobile;
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 30,
            vertical: isMobile ? 16 : 18,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 1530,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPageHeader(isDark, isMobile),
                  SizedBox(height: isMobile ? 20 : 0),

                  // Appearance & UI Theme Card
                  _buildSectionCard(
                    isDark: isDark,
                    icon: Icons.palette_outlined,
                    title: 'Appearance & UI Theme',
                    subtitle: 'Select your preferred visual style and interface theme.',
                    child: _buildAppearanceContent(
                      context,
                      isDark,
                      isMobile,
                    ),
                  ),

                  SizedBox(height: isMobile ? 16 : 18),

                  // Attendance Shift Rules & Geofence Card
                  _buildSectionCard(
                    isDark: isDark,
                    icon: Icons.alarm_on_outlined,
                    title: 'Attendance Shift Rules & Geofence',
                    subtitle: 'Overview of office shift timings, arrival cutoffs, and standard working hours.',
                    child: _buildAttendanceContent(
                      context,
                      isDark,
                      isMobile,
                    ),
                  ),

                  SizedBox(height: isMobile ? 16 : 18),

                  // Organization Information Card
                  _buildSectionCard(
                    isDark: isDark,
                    icon: Icons.business_outlined,
                    title: 'Organization Information',
                    subtitle: 'General company profile and super admin contact email.',
                    child: _buildCompanyContent(
                      context,
                      isDark,
                      isMobile,
                    ),
                  ),

                  SizedBox(height: isMobile ? 18 : 20),

                  // Bottom Action Bar
                  _buildBottomActionBar(
                    isDark,
                    isMobile,
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPageHeader(
    bool isDark,
    bool isMobile,
  ) {
    return const SizedBox.shrink();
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
        border: Border.all(
          color: borderColor,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: borderColor,
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: AppColors.primary,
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
                        style: AppTextStyles.h3(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ).copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: borderColor,
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceContent(
    BuildContext context,
    bool isDark,
    bool isMobile,
  ) {
    if (isMobile) {
      return Column(
        children: [
          _ThemeOptionCard(
            title: 'Dark Mode',
            subtitle: 'Sleek dark palette with high-contrast text',
            icon: Icons.dark_mode_rounded,
            isSelected: isDark,
            isDark: isDark,
            onTap: () {
              widget.themeProvider.setThemeMode(ThemeMode.dark);
            },
          ),
          const SizedBox(height: 12),
          _ThemeOptionCard(
            title: 'Light Mode',
            subtitle: 'Clean, bright, and crisp modern layout',
            icon: Icons.light_mode_rounded,
            isSelected: !isDark,
            isDark: isDark,
            onTap: () {
              widget.themeProvider.setThemeMode(ThemeMode.light);
            },
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _ThemeOptionCard(
            title: 'Dark Mode',
            subtitle: 'Sleek dark palette with high-contrast text',
            icon: Icons.dark_mode_rounded,
            isSelected: isDark,
            isDark: isDark,
            onTap: () {
              widget.themeProvider.setThemeMode(ThemeMode.dark);
            },
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _ThemeOptionCard(
            title: 'Light Mode',
            subtitle: 'Clean, bright, and crisp modern layout',
            icon: Icons.light_mode_rounded,
            isSelected: !isDark,
            isDark: isDark,
            onTap: () {
              widget.themeProvider.setThemeMode(ThemeMode.light);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAttendanceContent(
    BuildContext context,
    bool isDark,
    bool isMobile,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Standard Shift Guidelines',
          style: AppTextStyles.bodyMedium(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: borderColor,
            ),
          ),
          child: Column(
            children: [
              _buildRuleRow(
                'Office Shift Start',
                '10:30 AM',
                isDark,
                isHighlight: true,
              ),
              _buildRuleDivider(borderColor),
              _buildRuleRow(
                'Full-Day Arrival Cutoff',
                '10:45 AM (Arrival > 10:45 AM flags Half Day)',
                isDark,
              ),
              _buildRuleDivider(borderColor),
              _buildRuleRow(
                'Office Shift End',
                '07:00 PM (Departure < 07:00 PM flags Half Day)',
                isDark,
              ),
              _buildRuleDivider(borderColor),
              _buildRuleRow(
                'Standard Working Time',
                '8 hours (480 minutes)',
                isDark,
              ),
              _buildRuleDivider(borderColor),
              _buildRuleRow(
                'Allowed Break Allowance',
                '45 minutes / day',
                isDark,
              ),
              _buildRuleDivider(borderColor),
              _buildRuleRow(
                'Overtime Calculation',
                'Productive work logged strictly after 07:00 PM',
                isDark,
              ),
              _buildRuleDivider(borderColor),
              _buildRuleRow(
                'Weekly Off',
                'Sunday (Auto-flagged holiday)',
                isDark,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRuleRow(
    String label,
    String value,
    bool isDark, {
    bool isHighlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: AppTextStyles.caption(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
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
                    : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleDivider(Color color) {
    return Divider(
      height: 1,
      thickness: 1,
      color: color,
    );
  }

  Widget _buildCompanyContent(
    BuildContext context,
    bool isDark,
    bool isMobile,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile) ...[
          _buildOrgNameInput(isDark),
          const SizedBox(height: 12),
          _buildAdminEmailInput(isDark),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: _buildOrgNameInput(isDark),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildAdminEmailInput(isDark),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildOrgNameInput(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Organization Name',
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _companyNameController,
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
          decoration: _inputDecoration(
            isDark: isDark,
            hintText: 'Company Name',
            prefixIcon: Icons.apartment_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildAdminEmailInput(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Super Admin Alert Email',
          style: AppTextStyles.caption(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _adminEmailController,
          keyboardType: TextInputType.emailAddress,
          style: AppTextStyles.body(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
          decoration: _inputDecoration(
            isDark: isDark,
            hintText: 'admin@company.com',
            prefixIcon: Icons.mail_outline,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required bool isDark,
    String? hintText,
    String? suffixText,
    IconData? prefixIcon,
  }) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return InputDecoration(
      filled: true,
      fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      hintText: hintText,
      hintStyle: AppTextStyles.body(
        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
      ),
      suffixText: suffixText,
      suffixStyle: AppTextStyles.caption(
        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
      ),
      prefixIcon: prefixIcon != null
          ? Icon(
              prefixIcon,
              size: 20,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            )
          : null,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: borderColor,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: borderColor,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),
    );
  }

  Widget _buildBottomActionBar(
    bool isDark,
    bool isMobile,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 14,
      ),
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
                  icon: _isSaving
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_outline_rounded,
                  text: _isSaving ? 'Saving...' : 'Save Settings',
                  variant: ButtonVariant.primary,
                  onPressed: _isSaving ? null : _saveSettings,
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _resetToDefaults,
                  icon: const Icon(
                    Icons.restart_alt_rounded,
                    size: 18,
                  ),
                  label: const Text(
                    'Reset Defaults',
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _resetToDefaults,
                  icon: const Icon(
                    Icons.restart_alt_rounded,
                    size: 18,
                  ),
                  label: const Text(
                    'Reset Defaults',
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
                ActionButton(
                  icon: _isSaving
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_outline_rounded,
                  text: _isSaving ? 'Saving...' : 'Save Settings',
                  variant: ButtonVariant.primary,
                  onPressed: _isSaving ? null : _saveSettings,
                ),
              ],
            ),
    );
  }
}

class _ThemeOptionCard extends StatefulWidget {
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
  State<_ThemeOptionCard> createState() => _ThemeOptionCardState();
}

class _ThemeOptionCardState extends State<_ThemeOptionCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: widget.isSelected
                  ? AppColors.primaryTint
                  : (_isHovered
                      ? (isDark ? const Color(0xFF162035) : const Color(0xFFF1F5F9))
                      : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC))),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isSelected
                    ? AppColors.primary
                    : (_isHovered
                        ? AppColors.primary.withValues(alpha: 0.4)
                        : (isDark ? AppColors.darkBorder : AppColors.lightBorder)),
                width: widget.isSelected ? 2 : 1,
              ),
              boxShadow: widget.isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.16),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: widget.isSelected
                        ? AppColors.primary
                        : (isDark ? const Color(0xFF1E283D) : const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    widget.icon,
                    color: widget.isSelected
                        ? Colors.white
                        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                    size: 21,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: AppTextStyles.bodyMedium(
                          color: widget.isSelected
                              ? AppColors.primary
                              : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        style: AppTextStyles.caption(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.isSelected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    size: 22,
                  )
                else
                  Icon(
                    Icons.radio_button_unchecked_rounded,
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
