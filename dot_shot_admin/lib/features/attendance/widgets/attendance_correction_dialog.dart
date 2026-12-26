import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/attendance_calculator.dart';
import '../../../models/attendance_record.dart';
import '../../../models/employee.dart';
import '../../../widgets/common/action_button.dart';

class AttendanceCorrectionDialog extends StatefulWidget {
  final AttendanceRecord? initialRecord;
  final DateTime selectedDate;
  final List<Employee> employees;
  final ValueChanged<AttendanceRecord> onSave;

  const AttendanceCorrectionDialog({
    super.key,
    this.initialRecord,
    required this.selectedDate,
    required this.employees,
    required this.onSave,
  });

  @override
  State<AttendanceCorrectionDialog> createState() => _AttendanceCorrectionDialogState();
}

class _AttendanceCorrectionDialogState extends State<AttendanceCorrectionDialog> {
  final _formKey = GlobalKey<FormState>();

  late String _status;
  late TextEditingController _checkInController;
  late TextEditingController _checkOutController;
  late TextEditingController _workTimeController;
  late TextEditingController _breakMinutesController;
  late bool _locationVerified;
  late Employee _selectedEmployee;

  @override
  void initState() {
    super.initState();
    final rec = widget.initialRecord;

    _status = rec?.status ?? 'FULL DAY';
    final initialCheckIn = (rec != null && rec.checkIn.isNotEmpty && rec.checkIn != '--' && rec.checkIn != '-- : --')
        ? rec.checkIn
        : '10:30 AM';
    final initialCheckOut = (rec != null && rec.checkOut.isNotEmpty && rec.checkOut != '--' && rec.checkOut != '-- : --')
        ? rec.checkOut
        : '-- : --';

    _checkInController = TextEditingController(text: initialCheckIn);
    _checkOutController = TextEditingController(text: initialCheckOut);
    _workTimeController = TextEditingController(text: rec?.workTime ?? '00h 00m');
    _breakMinutesController = TextEditingController(
      text: (rec?.totalBreakMinutes ?? 0).toString(),
    );
    _locationVerified = rec?.locationVerified ?? true;

    if (rec != null) {
      _selectedEmployee = widget.employees.firstWhere(
        (e) => e.id == rec.employeeId || (rec.uid != null && e.uid == rec.uid),
        orElse: () => Employee(
          id: rec.employeeId,
          uid: rec.uid ?? '',
          name: rec.employeeName,
          email: '',
          department: 'Staff',
          faceIdStatus: 'Registered',
          initials: rec.initials,
        ),
      );
    } else {
      _selectedEmployee = widget.employees.isNotEmpty
          ? widget.employees.first
          : const Employee(
              id: 'EMP001',
              name: 'Employee',
              email: '',
              department: 'Staff',
              faceIdStatus: 'Registered',
              initials: 'EM',
            );
    }

    _breakMinutesController.addListener(_recalculateWorkHours);
    _recalculateWorkHours();
  }

  @override
  void dispose() {
    _breakMinutesController.removeListener(_recalculateWorkHours);
    _checkInController.dispose();
    _checkOutController.dispose();
    _workTimeController.dispose();
    _breakMinutesController.dispose();
    super.dispose();
  }

  DateTime? _parseTimeOnSelectedDate(String s) {
    return AttendanceCalculator.parseTimeOnDate(widget.selectedDate, s);
  }

  void _recalculateWorkHours() {
    final inDt = _parseTimeOnSelectedDate(_checkInController.text);
    final outDt = _parseTimeOnSelectedDate(_checkOutController.text);
    final breakMins = int.tryParse(_breakMinutesController.text.trim()) ?? 0;

    if (inDt != null && outDt != null) {
      final netMins = AttendanceCalculator.calculateDurationMinutes(
        checkIn: inDt,
        checkOut: outDt,
        breakMinutes: breakMins,
        allowOvernight: true,
      );
      _workTimeController.text = AttendanceCalculator.formatDuration(netMins);
    } else if (inDt != null) {
      _workTimeController.text = '00h 00m';
    }
  }

  Future<void> _pickTime({required bool isCheckIn}) async {
    final currentStr = isCheckIn ? _checkInController.text : _checkOutController.text;
    final parsedDt = _parseTimeOnSelectedDate(currentStr);
    final initialTime = parsedDt != null
        ? TimeOfDay(hour: parsedDt.hour, minute: parsedDt.minute)
        : (isCheckIn ? const TimeOfDay(hour: 10, minute: 30) : const TimeOfDay(hour: 19, minute: 0));

    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      helpText: isCheckIn ? 'SELECT CHECK-IN TIME' : 'SELECT CHECK-OUT TIME',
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
      final formatted = DateFormat('hh:mm a').format(dt);
      setState(() {
        if (isCheckIn) {
          _checkInController.text = formatted;
        } else {
          _checkOutController.text = formatted;
        }
        _recalculateWorkHours();
      });
    }
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final breakMins = int.tryParse(_breakMinutesController.text.trim()) ?? 0;
      final dateKey = widget.initialRecord?.dateKey ??
          '${widget.selectedDate.year}-${widget.selectedDate.month.toString().padLeft(2, '0')}-${widget.selectedDate.day.toString().padLeft(2, '0')}';

      final checkInStr = _checkInController.text.trim();
      final checkOutStr = _checkOutController.text.trim();
      final parsedInDt = _parseTimeOnSelectedDate(checkInStr);
      final parsedOutDt = _parseTimeOnSelectedDate(checkOutStr);

      final record = (widget.initialRecord ??
              AttendanceRecord(
                id: '${_selectedEmployee.id}_$dateKey',
                uid: _selectedEmployee.uid.isNotEmpty ? _selectedEmployee.uid : null,
                employeeId: _selectedEmployee.id,
                employeeName: _selectedEmployee.name,
                initials: _selectedEmployee.initials,
                dateKey: dateKey,
                date: widget.selectedDate,
                checkIn: checkInStr,
                checkOut: checkOutStr,
                workTime: _workTimeController.text.trim(),
                status: _status,
                faceVerified: false,
              ))
          .copyWith(
        employeeId: _selectedEmployee.id,
        uid: _selectedEmployee.uid.isNotEmpty ? _selectedEmployee.uid : widget.initialRecord?.uid,
        employeeName: _selectedEmployee.name,
        initials: _selectedEmployee.initials,
        checkIn: checkInStr,
        checkOut: checkOutStr,
        checkInTime: parsedInDt ?? widget.initialRecord?.checkInTime,
        checkOutTime: parsedOutDt ?? widget.initialRecord?.checkOutTime,
        workTime: _workTimeController.text.trim(),
        status: _status,
        locationVerified: _locationVerified,
        totalBreakMinutes: breakMins,
        breakMinutes: breakMins,
        // Never fabricate biometric verification on manual admin edits.
        faceVerified: widget.initialRecord?.faceVerified ?? false,
        updatedAt: DateTime.now(),
      );

      widget.onSave(record);
      Navigator.of(context).pop();
    }
  }

  Widget _buildClickableTimeField({
    required String label,
    required String value,
    required VoidCallback onTap,
    required IconData prefixIcon,
    required bool isDark,
  }) {
    final hasValue = value.isNotEmpty && value != '--' && value != '-- : --';

    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.roundedSmall,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
          borderRadius: AppDimensions.roundedSmall,
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(prefixIcon, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hasValue ? value : '-- : --',
                style: AppTextStyles.body(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  weight: hasValue ? FontWeight.w700 : FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              Icons.access_time_rounded,
              size: 16,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNew = widget.initialRecord == null;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    return Dialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: AppDimensions.roundedLarge,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Container(
        width: (screenWidth - 32).clamp(280.0, 440.0),
        padding: EdgeInsets.all(isMobile ? 14 : 18),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header (Responsive Zero Overflow)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isNew ? 'Add Attendance Record' : 'Manual Attendance Correction',
                            style: AppTextStyles.h2(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Audit and override attendance entry for ${widget.selectedDate.day}/${widget.selectedDate.month}/${widget.selectedDate.year}.',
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
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 2. Employee Selection / Display
                Text('Employee', style: AppTextStyles.caption(weight: FontWeight.w600)),
                const SizedBox(height: 4),
                if (isNew)
                  DropdownButtonFormField<Employee>(
                    initialValue: _selectedEmployee,
                    dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                    isExpanded: true,
                    items: widget.employees.map((e) {
                      return DropdownMenuItem(
                        value: e,
                        child: Text(
                          e.cleanName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedEmployee = val);
                    },
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF141D30) : const Color(0xFFF1F5F9),
                      borderRadius: AppDimensions.roundedSmall,
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.person_outline, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${_selectedEmployee.name} (${_selectedEmployee.id})',
                            style: AppTextStyles.body(
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              weight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 10),

                // 3. Status Dropdown
                Text('Status', style: AppTextStyles.caption(weight: FontWeight.w600)),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                  isExpanded: true,
                  items: () {
                    final baseItems = <String, String>{
                      'FULL DAY': 'Full Day / Present',
                      'HALF DAY': 'Half Day',
                      'Working': 'Working',
                      'Leave': 'Leave',
                      'Absent': 'Absent',
                      'Week Off': 'Week Off',
                      'On Break': 'On Break',
                      'Office Leave': 'Office Leave',
                      'Public Holiday': 'Public Holiday',
                      'Emergency Leave': 'Emergency Leave',
                      'Custom Leave': 'Custom Leave',
                      'Not Checked In': 'Not Checked In',
                      'Forgot Checkout': 'Forgot Checkout',
                    };
                    if (!baseItems.containsKey(_status)) {
                      baseItems[_status] = _status;
                    }
                    return baseItems.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList();
                  }(),
                  onChanged: (val) {
                    if (val != null) setState(() => _status = val);
                  },
                ),

                const SizedBox(height: 10),

                // 4. Clickable Check-In & Check-Out Times (Material TimePicker)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Check-In Time', style: AppTextStyles.caption(weight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          _buildClickableTimeField(
                            label: 'Check-In',
                            value: _checkInController.text,
                            onTap: () => _pickTime(isCheckIn: true),
                            prefixIcon: Icons.login,
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Check-Out Time', style: AppTextStyles.caption(weight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          _buildClickableTimeField(
                            label: 'Check-Out',
                            value: _checkOutController.text,
                            onTap: () => _pickTime(isCheckIn: false),
                            prefixIcon: Icons.logout,
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // 5. Work Hours & Break Minutes
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Work Hours', style: AppTextStyles.caption(weight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          TextFormField(
                            controller: _workTimeController,
                            readOnly: true,
                            decoration: const InputDecoration(
                              hintText: '08h 30m',
                              prefixIcon: Icon(Icons.timer_outlined, size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Break (mins)', style: AppTextStyles.caption(weight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          TextFormField(
                            controller: _breakMinutesController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: '0',
                              prefixIcon: Icon(Icons.coffee_outlined, size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // 6. Location Verified Toggle
                Row(
                  children: [
                    Switch(
                      value: _locationVerified,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) => setState(() => _locationVerified = val),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Location / GPS Verified',
                        style: AppTextStyles.bodySmall(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // 7. Actions
                Row(
                  children: [
                    Expanded(
                      child: ActionButton(
                        text: 'Cancel',
                        variant: ButtonVariant.ghost,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ActionButton(
                        text: 'Save Correction',
                        variant: ButtonVariant.primary,
                        onPressed: _submit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
