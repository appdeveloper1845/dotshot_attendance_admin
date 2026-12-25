import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../repositories/attendance_repository.dart';
import '../../../repositories/employee_repository.dart';
import '../../../repositories/leave_repository.dart';
import '../../../widgets/common/shimmer_loading.dart';

class AttendanceChart extends StatefulWidget {
  final List<Map<String, dynamic>>? data;
  final AttendanceRepository? attendanceRepo;
  final EmployeeRepository? employeeRepo;
  final LeaveRepository? leaveRepo;
  final double? height;

  const AttendanceChart({
    super.key,
    this.data,
    this.attendanceRepo,
    this.employeeRepo,
    this.leaveRepo,
    this.height,
  });

  @override
  State<AttendanceChart> createState() => _AttendanceChartState();
}

class _AttendanceChartState extends State<AttendanceChart>
    with TickerProviderStateMixin {
  int? _hoveredDayIndex;
  String? _highlightedSeries;

  late AnimationController _entryAnimationController;
  late AnimationController _chartDrawAnimationController;
  late AnimationController _morphAnimationController;

  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _chartDrawAnimation;
  late Animation<double> _morphAnimation;

  List<Map<String, dynamic>> _previousWeekData = [];
  List<Map<String, dynamic>> _currentWeekData = [];
  String? _lastMonth;

  @override
  void initState() {
    super.initState();
    _lastMonth = widget.attendanceRepo?.selectedMonth;

    _entryAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _entryAnimationController,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entryAnimationController,
      curve: Curves.easeOutCubic,
    ));

    _chartDrawAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _chartDrawAnimation = CurvedAnimation(
      parent: _chartDrawAnimationController,
      curve: Curves.easeOutCubic,
    );

    _morphAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    _morphAnimation = CurvedAnimation(
      parent: _morphAnimationController,
      curve: Curves.easeInOutCubic,
    );

    _morphAnimationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _previousWeekData = List.from(_currentWeekData);
      }
    });

    _currentWeekData = _fetchWeekData();
    _previousWeekData = List.from(_currentWeekData);

    _attachListeners();

    _entryAnimationController.forward();
    _chartDrawAnimationController.forward();
  }

  void _attachListeners() {
    widget.attendanceRepo?.addListener(_onRepoUpdated);
    widget.employeeRepo?.addListener(_onRepoUpdated);
    widget.leaveRepo?.addListener(_onRepoUpdated);
  }

  void _detachListeners([AttendanceChart? old]) {
    final oldW = old ?? widget;
    oldW.attendanceRepo?.removeListener(_onRepoUpdated);
    oldW.employeeRepo?.removeListener(_onRepoUpdated);
    oldW.leaveRepo?.removeListener(_onRepoUpdated);
  }

  void _onRepoUpdated() {
    if (!mounted) return;
    _handleDataUpdate();
  }

  bool _hasMeaningfulData(List<Map<String, dynamic>> data) {
    if (data.isEmpty) return false;
    for (final item in data) {
      final pres = item['present'] as num? ?? 0;
      final work = item['working'] as num? ?? 0;
      final leav = item['leave'] as num? ?? 0;
      final abse = item['absent'] as num? ?? 0;
      if (pres > 0 || work > 0 || leav > 0 || abse > 0) return true;
    }
    return false;
  }

  bool _areDatasetsEqual(List<Map<String, dynamic>> a, List<Map<String, dynamic>> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if ((a[i]['present'] ?? 0) != (b[i]['present'] ?? 0) ||
          (a[i]['working'] ?? 0) != (b[i]['working'] ?? 0) ||
          (a[i]['leave'] ?? 0) != (b[i]['leave'] ?? 0) ||
          (a[i]['absent'] ?? 0) != (b[i]['absent'] ?? 0)) {
        return false;
      }
    }
    return true;
  }

  void _handleDataUpdate() {
    final currentMonth = widget.attendanceRepo?.selectedMonth;
    final newData = _fetchWeekData();

    final hadZeroData = !_hasMeaningfulData(_currentWeekData);
    final hasNewData = _hasMeaningfulData(newData);

    if (currentMonth != _lastMonth) {
      _lastMonth = currentMonth;
      _previousWeekData = List.from(_currentWeekData);
      _currentWeekData = newData;
      _morphAnimationController.forward(from: 0.0);
    } else if (hadZeroData && hasNewData) {
      // First async load from Firestore stream on fresh launch!
      _previousWeekData = List.from(newData);
      _currentWeekData = newData;
      _chartDrawAnimationController.forward(from: 0.0);
    } else if (!_areDatasetsEqual(_currentWeekData, newData)) {
      // Dynamic real-time update (e.g. employee check-in or leave approval)
      _previousWeekData = List.from(_currentWeekData);
      _currentWeekData = newData;
      _morphAnimationController.forward(from: 0.0);
    } else {
      _currentWeekData = newData;
    }

    if (mounted) {
      setState(() {});
    }
  }

  List<Map<String, dynamic>> _fetchWeekData() {
    final repo = widget.attendanceRepo;
    final selectedMonth = repo?.selectedMonth ?? DateFormat('MMMM yyyy').format(DateTime.now());
    if (repo != null) {
      return repo.getWeekOverviewData(selectedMonth);
    }
    return widget.data ?? _generateFallbackData();
  }

  @override
  void didUpdateWidget(covariant AttendanceChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attendanceRepo != widget.attendanceRepo ||
        oldWidget.employeeRepo != widget.employeeRepo ||
        oldWidget.leaveRepo != widget.leaveRepo) {
      _detachListeners(oldWidget);
      _attachListeners();
    }
    _handleDataUpdate();
  }

  @override
  void dispose() {
    _detachListeners();
    _entryAnimationController.dispose();
    _chartDrawAnimationController.dispose();
    _morphAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final isTablet = ResponsiveBreakpoints.isTablet(context);

    final repo = widget.attendanceRepo;
    final bool isLoading = (repo?.isLoading ?? false) && !_hasMeaningfulData(_currentWeekData);
    if (isLoading && widget.data == null) {
      return _buildSkeleton(isDark, isMobile, isTablet);
    }
    final cardBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final border = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

    final selectedMonth =
        repo?.selectedMonth ?? DateFormat('MMMM yyyy').format(DateTime.now());

    // Summary counts calculated from real attendance data
    final summary = repo?.daySummary ?? {};
    final totalActive = widget.employeeRepo?.totalEmployeesCount ??
        ((summary['Present'] ?? 0) +
            (summary['Leave'] ?? 0) +
            (summary['Absent'] ?? 0));

    final int presentCount = summary['Present'] ?? 0;
    final int workingCount = summary['Working'] ?? 0;
    final int leaveCount = summary['Leave'] ?? 0;
    final int absentCount = summary['Absent'] ??
        (totalActive > presentCount + leaveCount
            ? totalActive - presentCount - leaveCount
            : 0);

    final double presentPct =
        totalActive > 0 ? (presentCount / totalActive) * 100 : 0.0;
    final double workingPct =
        totalActive > 0 ? (workingCount / totalActive) * 100 : 0.0;
    final double leavePct =
        totalActive > 0 ? (leaveCount / totalActive) * 100 : 0.0;
    final double absentPct =
        totalActive > 0 ? (absentCount / totalActive) * 100 : 0.0;

    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          height: widget.height,
          padding: EdgeInsets.all(isMobile ? 12 : 20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: isMobile
                ? BorderRadius.circular(12)
                : AppDimensions.roundedLarge,
            border: Border.all(color: border, width: 1),
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header: Title, Subtitle + Month Selector
              _buildHeader(
                repo: repo,
                selectedMonth: selectedMonth,
                isDark: isDark,
                isMobile: isMobile,
              ),

              SizedBox(height: isMobile ? 12 : 16),

              // 2. Exact Reference 4 Statistic Cards (Present, Working, Leave, Absent)
              _buildReferenceSummaryCards(
                isDark: isDark,
                isMobile: isMobile,
                isTablet: isTablet,
                presentCount: presentCount,
                presentPct: presentPct,
                workingCount: workingCount,
                workingPct: workingPct,
                leaveCount: leaveCount,
                leavePct: leavePct,
                absentCount: absentCount,
                absentPct: absentPct,
              ),

              SizedBox(height: isMobile ? 14 : 16),

              // 3. Smooth Curved Line Chart (Responsive Layout & Padding)
              SizedBox(
                height: isMobile ? 180 : 220,
                child: _buildChartContent(isDark, isMobile),
              ),

              SizedBox(height: isMobile ? 10 : 14),

              // 4. Interactive Bottom Legend
              _buildInteractiveLegend(isDark, isMobile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChartContent(bool isDark, bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double horizontalPadding = isMobile ? 14.0 : 20.0;
        final int count = _currentWeekData.length;

        void handleInteraction(double localDx) {
          final usableWidth = constraints.maxWidth - (horizontalPadding * 2);
          final step = usableWidth / (count > 1 ? (count - 1) : 1);
          final relativeX = (localDx - horizontalPadding).clamp(0.0, usableWidth);
          final idx = (relativeX / step).round().clamp(0, count - 1);
          if (_hoveredDayIndex != idx) {
            setState(() => _hoveredDayIndex = idx);
          }
        }

        return GestureDetector(
          onTapDown: (details) => handleInteraction(details.localPosition.dx),
          onPanUpdate: (details) => handleInteraction(details.localPosition.dx),
          onTapCancel: () => setState(() => _hoveredDayIndex = null),
          child: MouseRegion(
            onHover: (event) => handleInteraction(event.localPosition.dx),
            onExit: (_) => setState(() => _hoveredDayIndex = null),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([
                    _chartDrawAnimation,
                    _morphAnimation,
                  ]),
                  builder: (context, _) {
                    final dataToDraw = _morphAnimationController.isAnimating
                        ? _getInterpolatedData(
                            _previousWeekData,
                            _currentWeekData,
                            _morphAnimation.value,
                          )
                        : _currentWeekData;

                    return CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                      painter: _SmoothAttendanceLineChartPainter(
                        data: dataToDraw,
                        isDark: isDark,
                        hoveredIndex: _hoveredDayIndex,
                        highlightedSeries: _highlightedSeries,
                        drawProgress: _chartDrawAnimation.value,
                        horizontalPadding: horizontalPadding,
                        isMobile: isMobile,
                      ),
                    );
                  },
                ),

                // Floating Interactive Tooltip
                if (_hoveredDayIndex != null &&
                    _hoveredDayIndex! >= 0 &&
                    _hoveredDayIndex! < _currentWeekData.length)
                  _buildHoverTooltip(
                    constraints: constraints,
                    dayIndex: _hoveredDayIndex!,
                    count: count,
                    horizontalPadding: horizontalPadding,
                    item: _currentWeekData[_hoveredDayIndex!],
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({
    required AttendanceRepository? repo,
    required String selectedMonth,
    required bool isDark,
    required bool isMobile,
  }) {
    final monthSelector = Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131D31) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1),
          width: 1,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 2 : 4,
        vertical: isMobile ? 1 : 2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AnimatedMonthArrowButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Previous Month',
            isDark: isDark,
            isMobile: isMobile,
            onPressed: () {
              if (repo != null) repo.previousMonth();
            },
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: Padding(
              key: ValueKey<String>(selectedMonth),
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 5 : 8),
              child: Text(
                selectedMonth,
                style: AppTextStyles.bodySmall(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  weight: FontWeight.w600,
                ).copyWith(
                  fontSize: isMobile ? 11.5 : 13,
                ),
              ),
            ),
          ),
          _AnimatedMonthArrowButton(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Next Month',
            isDark: isDark,
            isMobile: isMobile,
            onPressed: () {
              if (repo != null) repo.nextMonth();
            },
          ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Attendance Overview',
                  style: AppTextStyles.h2(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ).copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              monthSelector,
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Monthly attendance performance',
            style: AppTextStyles.caption(
              color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
            ).copyWith(fontSize: 11),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Attendance Overview',
              style: AppTextStyles.h2(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ).copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Monthly attendance performance',
              style: AppTextStyles.caption(
                color: isDark
                    ? const Color(0xFF64748B)
                    : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
        monthSelector,
      ],
    );
  }

  List<Map<String, dynamic>> _getInterpolatedData(
    List<Map<String, dynamic>> prev,
    List<Map<String, dynamic>> curr,
    double t,
  ) {
    if (prev.isEmpty || prev.length != curr.length || t >= 1.0) {
      return curr;
    }
    if (t <= 0.0) {
      return _morphAnimationController.isAnimating && prev.isNotEmpty ? prev : curr;
    }

    final result = <Map<String, dynamic>>[];
    for (int i = 0; i < curr.length; i++) {
      final p = prev[i];
      final c = curr[i];

      final double pres = (p['present'] as num? ?? 0) +
          ((c['present'] as num? ?? 0) - (p['present'] as num? ?? 0)) * t;
      final double work = (p['working'] as num? ?? 0) +
          ((c['working'] as num? ?? 0) - (p['working'] as num? ?? 0)) * t;
      final double leav = (p['leave'] as num? ?? 0) +
          ((c['leave'] as num? ?? 0) - (p['leave'] as num? ?? 0)) * t;
      final double abse = (p['absent'] as num? ?? 0) +
          ((c['absent'] as num? ?? 0) - (p['absent'] as num? ?? 0)) * t;

      result.add({
        'day': c['day'],
        'date': c['date'],
        'dateKey': c['dateKey'],
        'present': pres,
        'working': work,
        'leave': leav,
        'absent': abse,
      });
    }
    return result;
  }

  Widget _buildReferenceSummaryCards({
    required bool isDark,
    required bool isMobile,
    required bool isTablet,
    required int presentCount,
    required double presentPct,
    required int workingCount,
    required double workingPct,
    required int leaveCount,
    required double leavePct,
    required int absentCount,
    required double absentPct,
  }) {
    final items = [
      _SummaryCardConfig(
        label: 'Present',
        count: presentCount,
        percentage: presentPct,
        color: const Color(0xFF10B981), // Green
      ),
      _SummaryCardConfig(
        label: 'Working',
        count: workingCount,
        percentage: workingPct,
        color: const Color(0xFF3B82F6), // Blue
      ),
      _SummaryCardConfig(
        label: 'Leave',
        count: leaveCount,
        percentage: leavePct,
        color: const Color(0xFFF59E0B), // Yellow / Amber
      ),
      _SummaryCardConfig(
        label: 'Absent',
        count: absentCount,
        percentage: absentPct,
        color: const Color(0xFFEF4444), // Red
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _ReferenceStatisticCard(
                  config: items[0],
                  isDark: isDark,
                  isMobile: true,
                  index: 0,
                  totalController: _entryAnimationController,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ReferenceStatisticCard(
                  config: items[1],
                  isDark: isDark,
                  isMobile: true,
                  index: 1,
                  totalController: _entryAnimationController,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ReferenceStatisticCard(
                  config: items[2],
                  isDark: isDark,
                  isMobile: true,
                  index: 2,
                  totalController: _entryAnimationController,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ReferenceStatisticCard(
                  config: items[3],
                  isDark: isDark,
                  isMobile: true,
                  index: 3,
                  totalController: _entryAnimationController,
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          Expanded(
            child: _ReferenceStatisticCard(
              config: items[i],
              isDark: isDark,
              isMobile: false,
              index: i,
              totalController: _entryAnimationController,
            ),
          ),
          if (i < items.length - 1) const SizedBox(width: 12),
        ],
      ],
    );
  }

  Widget _buildHoverTooltip({
    required BoxConstraints constraints,
    required int dayIndex,
    required int count,
    required double horizontalPadding,
    required Map<String, dynamic> item,
    required bool isDark,
    required bool isMobile,
  }) {
    final usableWidth = constraints.maxWidth - (horizontalPadding * 2);
    final step = usableWidth / (count > 1 ? (count - 1) : 1);
    final x = horizontalPadding + (dayIndex * step);
    final leftPos = (x - (isMobile ? 55 : 70)).clamp(4.0, constraints.maxWidth - (isMobile ? 120.0 : 146.0));

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      top: 4,
      left: leftPos,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 12,
          vertical: isMobile ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xEE0B132B)
              : Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${item['day']}',
              style: AppTextStyles.caption(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                weight: FontWeight.w700,
              ).copyWith(fontSize: isMobile ? 11 : 12),
            ),
            const SizedBox(height: 3),
            _buildTooltipRow(
              color: const Color(0xFF10B981),
              label: 'Present',
              val: (item['present'] as num? ?? 0).toInt(),
              isMobile: isMobile,
            ),
            const SizedBox(height: 1.5),
            _buildTooltipRow(
              color: const Color(0xFF3B82F6),
              label: 'Working',
              val: (item['working'] as num? ?? 0).toInt(),
              isMobile: isMobile,
            ),
            const SizedBox(height: 1.5),
            _buildTooltipRow(
              color: const Color(0xFFF59E0B),
              label: 'Leave',
              val: (item['leave'] as num? ?? 0).toInt(),
              isMobile: isMobile,
            ),
            const SizedBox(height: 1.5),
            _buildTooltipRow(
              color: const Color(0xFFEF4444),
              label: 'Absent',
              val: (item['absent'] as num? ?? 0).toInt(),
              isMobile: isMobile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTooltipRow({
    required Color color,
    required String label,
    required int val,
    required bool isMobile,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isMobile ? 5 : 6,
          height: isMobile ? 5 : 6,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.6),
                blurRadius: 3,
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: isMobile ? 9.5 : 11,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF94A3B8),
          ),
        ),
        Text(
          '$val',
          style: TextStyle(
            fontSize: isMobile ? 9.5 : 11,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildInteractiveLegend(bool isDark, bool isMobile) {
    final legends = [
      _LegendItem(label: 'Present', color: const Color(0xFF10B981)),
      _LegendItem(label: 'Working', color: const Color(0xFF3B82F6)),
      _LegendItem(label: 'Leave', color: const Color(0xFFF59E0B)),
      _LegendItem(label: 'Absent', color: const Color(0xFFEF4444)),
    ];

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: isMobile ? 12 : 22,
      runSpacing: 6,
      children: legends.map((item) {
        final isSelected = _highlightedSeries == item.label;

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () {
              setState(() {
                if (_highlightedSeries == item.label) {
                  _highlightedSeries = null;
                } else {
                  _highlightedSeries = item.label;
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 6 : 10,
                vertical: isMobile ? 3 : 5,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? item.color.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isSelected
                      ? item.color.withValues(alpha: 0.4)
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: isMobile ? 7 : 8,
                    height: isMobile ? 7 : 8,
                    decoration: BoxDecoration(
                      color: item.color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: item.color.withValues(alpha: 0.6),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    item.label,
                    style: AppTextStyles.caption(
                      color: isDark
                          ? (isSelected ? Colors.white : AppColors.darkTextSecondary)
                          : (isSelected ? Colors.black : AppColors.lightTextSecondary),
                      weight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    ).copyWith(
                      fontSize: isMobile ? 11 : 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSkeleton(bool isDark, bool isMobile, bool isTablet) {
    return ShimmerLoading(
      child: ShimmerCard(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header skeleton
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(
                      width: isMobile ? 140 : 180,
                      height: isMobile ? 16 : 20,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 4),
                    ShimmerBox(
                      width: isMobile ? 120 : 150,
                      height: isMobile ? 10 : 12,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
                ShimmerBox(
                  width: isMobile ? 90 : 120,
                  height: isMobile ? 26 : 32,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 14 : 18),
            // Stat Cards skeleton (4 cards)
            if (isMobile || isTablet)
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: ShimmerBox(height: 72, borderRadius: BorderRadius.circular(10))),
                      const SizedBox(width: 8),
                      Expanded(child: ShimmerBox(height: 72, borderRadius: BorderRadius.circular(10))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: ShimmerBox(height: 72, borderRadius: BorderRadius.circular(10))),
                      const SizedBox(width: 8),
                      Expanded(child: ShimmerBox(height: 72, borderRadius: BorderRadius.circular(10))),
                    ],
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(child: ShimmerBox(height: 76, borderRadius: BorderRadius.circular(12))),
                  const SizedBox(width: 10),
                  Expanded(child: ShimmerBox(height: 76, borderRadius: BorderRadius.circular(12))),
                  const SizedBox(width: 10),
                  Expanded(child: ShimmerBox(height: 76, borderRadius: BorderRadius.circular(12))),
                  const SizedBox(width: 10),
                  Expanded(child: ShimmerBox(height: 76, borderRadius: BorderRadius.circular(12))),
                ],
              ),
            SizedBox(height: isMobile ? 16 : 22),
            // Chart area skeleton
            ShimmerBox(
              height: isMobile ? 180 : 220,
              borderRadius: BorderRadius.circular(8),
            ),
            SizedBox(height: isMobile ? 12 : 16),
            // Legend skeleton
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ShimmerBox(width: 60, height: 12, borderRadius: BorderRadius.circular(4)),
                const SizedBox(width: 16),
                ShimmerBox(width: 60, height: 12, borderRadius: BorderRadius.circular(4)),
                const SizedBox(width: 16),
                ShimmerBox(width: 60, height: 12, borderRadius: BorderRadius.circular(4)),
                const SizedBox(width: 16),
                ShimmerBox(width: 60, height: 12, borderRadius: BorderRadius.circular(4)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _generateFallbackData() {
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return days
        .map((d) => {
              'day': d,
              'present': d == 'Sun' ? 0 : 22,
              'working': d == 'Sun' ? 0 : 18,
              'leave': d == 'Sun' ? 0 : 2,
              'absent': d == 'Sun' ? 0 : 4,
            })
        .toList();
  }
}

class _LegendItem {
  final String label;
  final Color color;

  _LegendItem({required this.label, required this.color});
}

/// CustomPainter for smooth cubic Bezier lines with soft glow, gradient fills & left-to-right drawing animation
class _SmoothAttendanceLineChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final bool isDark;
  final int? hoveredIndex;
  final String? highlightedSeries;
  final double drawProgress; // 0.0 to 1.0
  final double horizontalPadding;
  final bool isMobile;

  _SmoothAttendanceLineChartPainter({
    required this.data,
    required this.isDark,
    this.hoveredIndex,
    this.highlightedSeries,
    required this.drawProgress,
    required this.horizontalPadding,
    required this.isMobile,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final double bottomPadding = isMobile ? 22.0 : 26.0;
    final double topPadding = isMobile ? 12.0 : 16.0;
    final chartHeight = size.height - bottomPadding - topPadding;
    final chartWidth = size.width;
    final count = data.length;
    final usableWidth = chartWidth - (horizontalPadding * 2);
    final stepX = usableWidth / (count > 1 ? (count - 1) : 1);

    // Calculate maximum value for Y-axis scaling
    double maxVal = 1.0;
    for (final item in data) {
      final p = (item['present'] as num? ?? 0).toDouble();
      final w = (item['working'] as num? ?? 0).toDouble();
      final l = (item['leave'] as num? ?? 0).toDouble();
      final a = (item['absent'] as num? ?? 0).toDouble();
      maxVal = math.max(maxVal, math.max(p, math.max(w, math.max(l, a))));
    }
    maxVal = math.max(maxVal * 1.25, 5.0);

    // 1. Subtle horizontal gridlines
    final gridPaint = Paint()
      ..color = (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
          .withValues(alpha: 0.6)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (int i = 0; i <= 3; i++) {
      final y = topPadding + chartHeight * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
    }

    // 2. Vertical guide line on hover / active index
    if (hoveredIndex != null && hoveredIndex! >= 0 && hoveredIndex! < count) {
      final hx = horizontalPadding + (hoveredIndex! * stepX);
      final hoverLinePaint = Paint()
        ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.16)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
          Offset(hx, topPadding), Offset(hx, topPadding + chartHeight), hoverLinePaint);
    }

    // Clip rect to support left-to-right progressive drawing animation
    canvas.save();
    canvas.clipRect(
        Rect.fromLTWH(0, 0, chartWidth * drawProgress.clamp(0.001, 1.0), size.height));

    // 3. Helper to draw smooth curves with gradient area fill and soft glow
    void drawSmoothCurve(
      List<double> values,
      Color color,
      String seriesName,
    ) {
      if (values.isEmpty) return;

      final bool isDimmed =
          highlightedSeries != null && highlightedSeries != seriesName;
      final double seriesOpacity = isDimmed ? 0.25 : 1.0;

      final points = <Offset>[];
      for (int i = 0; i < values.length; i++) {
        final x = horizontalPadding + (i * stepX);
        final normalized = (values[i] / maxVal).clamp(0.0, 1.0);
        final y = topPadding + chartHeight * (1.0 - normalized);
        points.add(Offset(x, y));
      }

      final strokePath = Path();
      strokePath.moveTo(points[0].dx, points[0].dy);

      for (int i = 1; i < points.length; i++) {
        final prev = points[i - 1];
        final curr = points[i];
        final cp1 = Offset(prev.dx + (curr.dx - prev.dx) / 2, prev.dy);
        final cp2 = Offset(prev.dx + (curr.dx - prev.dx) / 2, curr.dy);
        strokePath.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, curr.dx, curr.dy);
      }

      // Subtle translucent gradient area fill below each curve
      if (points.isNotEmpty) {
        final fillPath = Path.from(strokePath);
        fillPath.lineTo(points.last.dx, topPadding + chartHeight);
        fillPath.lineTo(points.first.dx, topPadding + chartHeight);
        fillPath.close();

        final fillPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.22 * seriesOpacity),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, topPadding, chartWidth, chartHeight))
          ..style = PaintingStyle.fill;

        canvas.drawPath(fillPath, fillPaint);
      }

      // Soft glow stroke layer
      final glowPaint = Paint()
        ..color = color.withValues(alpha: 0.35 * seriesOpacity)
        ..strokeWidth = isMobile ? 3.5 : 5.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, isMobile ? 3.0 : 4.0);

      canvas.drawPath(strokePath, glowPaint);

      // Crisp main line stroke
      final linePaint = Paint()
        ..color = color.withValues(alpha: seriesOpacity)
        ..strokeWidth = isMobile ? 2.2 : 2.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(strokePath, linePaint);

      // 4. Circular data points
      for (int i = 0; i < points.length; i++) {
        final pt = points[i];
        final bool isPointHovered = hoveredIndex == i;

        // Outer glowing halo on hover
        if (isPointHovered) {
          final haloPaint = Paint()
            ..color = color.withValues(alpha: 0.45 * seriesOpacity)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(pt, isMobile ? 7.0 : 9.0, haloPaint);
        }

        // Point border fill
        final outerPaint = Paint()
          ..color = isDark ? const Color(0xFF0F172A) : Colors.white
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pt, isMobile ? (isPointHovered ? 4.5 : 3.5) : (isPointHovered ? 5.5 : 4.0), outerPaint);

        // Point inner dot
        final innerPaint = Paint()
          ..color = color.withValues(alpha: seriesOpacity)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pt, isMobile ? (isPointHovered ? 3.0 : 2.2) : (isPointHovered ? 3.5 : 2.5), innerPaint);
      }
    }

    // Draw all 4 curves with proper z-ordering
    final presentList = data.map((e) => (e['present'] as num? ?? 0).toDouble()).toList();
    final workingList = data.map((e) => (e['working'] as num? ?? 0).toDouble()).toList();
    final leaveList = data.map((e) => (e['leave'] as num? ?? 0).toDouble()).toList();
    final absentList = data.map((e) => (e['absent'] as num? ?? 0).toDouble()).toList();

    drawSmoothCurve(absentList, const Color(0xFFEF4444), 'Absent');
    drawSmoothCurve(leaveList, const Color(0xFFF59E0B), 'Leave');
    drawSmoothCurve(workingList, const Color(0xFF3B82F6), 'Working');
    drawSmoothCurve(presentList, const Color(0xFF10B981), 'Present');

    canvas.restore();

    // 5. Draw X-Axis Day Labels (Sun - Sat)
    for (int i = 0; i < count; i++) {
      final dayStr = data[i]['day']?.toString() ?? '';
      final bool isHovered = hoveredIndex == i;

      final span = TextSpan(
        text: dayStr,
        style: TextStyle(
          fontSize: isMobile ? 10.0 : 11.5,
          color: isHovered
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
          fontWeight: isHovered ? FontWeight.w800 : FontWeight.w600,
        ),
      );
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr);
      tp.layout();

      final x = horizontalPadding + (i * stepX) - (tp.width / 2);
      final y = size.height - bottomPadding + (isMobile ? 4 : 6);
      tp.paint(canvas, Offset(x.clamp(0.0, chartWidth - tp.width), y));
    }
  }

  @override
  bool shouldRepaint(covariant _SmoothAttendanceLineChartPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.isDark != isDark ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.highlightedSeries != highlightedSeries ||
        oldDelegate.drawProgress != drawProgress ||
        oldDelegate.horizontalPadding != horizontalPadding ||
        oldDelegate.isMobile != isMobile;
  }
}

class _AnimatedMonthArrowButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool isDark;
  final bool isMobile;
  final VoidCallback onPressed;

  const _AnimatedMonthArrowButton({
    required this.icon,
    required this.tooltip,
    required this.isDark,
    required this.isMobile,
    required this.onPressed,
  });

  @override
  State<_AnimatedMonthArrowButton> createState() =>
      _AnimatedMonthArrowButtonState();
}

class _AnimatedMonthArrowButtonState extends State<_AnimatedMonthArrowButton> {
  bool _isPressed = false;
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final btnSize = widget.isMobile ? 24.0 : 28.0;
    final iconSize = widget.isMobile ? 16.0 : 20.0;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          widget.onPressed();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: _isPressed ? 0.88 : (_isHovered ? 1.08 : 1.0),
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: Container(
            width: btnSize,
            height: btnSize,
            decoration: BoxDecoration(
              color: _isHovered
                  ? (widget.isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFE2E8F0))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              widget.icon,
              size: iconSize,
              color: _isHovered
                  ? (widget.isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary)
                  : (widget.isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryCardConfig {
  final String label;
  final int count;
  final double percentage;
  final Color color;

  _SummaryCardConfig({
    required this.label,
    required this.count,
    required this.percentage,
    required this.color,
  });
}

/// Exact reference statistic card with glowing dot, large count, and circular animated percentage
class _ReferenceStatisticCard extends StatefulWidget {
  final _SummaryCardConfig config;
  final bool isDark;
  final bool isMobile;
  final int index;
  final AnimationController totalController;

  const _ReferenceStatisticCard({
    required this.config,
    required this.isDark,
    required this.isMobile,
    required this.index,
    required this.totalController,
  });

  @override
  State<_ReferenceStatisticCard> createState() =>
      _ReferenceStatisticCardState();
}

class _ReferenceStatisticCardState extends State<_ReferenceStatisticCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final start = (0.10 * widget.index).clamp(0.0, 0.6);
    final end = (start + 0.45).clamp(0.0, 1.0);

    final cardAnimation = CurvedAnimation(
      parent: widget.totalController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    final cardBg = widget.isDark
        ? const Color(0xFF131D31)
        : const Color(0xFFF8FAFC);
    final border = widget.isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFE2E8F0);

    final isMobile = widget.isMobile;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedBuilder(
        animation: cardAnimation,
        builder: (context, child) {
          return Opacity(
            opacity: cardAnimation.value,
            child: Transform.translate(
              offset: Offset(0, 12 * (1.0 - cardAnimation.value)),
              child: child,
            ),
          );
        },
        child: AnimatedScale(
          scale: _isHovered ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 10 : 16,
              vertical: isMobile ? 10 : 14,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(isMobile ? 10 : 14),
              border: Border.all(
                color: _isHovered
                    ? widget.config.color.withValues(alpha: 0.55)
                    : border,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: _isHovered
                      ? widget.config.color.withValues(alpha: 0.18)
                      : Colors.black.withValues(alpha: widget.isDark ? 0.25 : 0.04),
                  blurRadius: _isHovered ? 12 : 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Left Column: Dot + Title & Large Count
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Status Dot + Label
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: isMobile ? 6 : 7,
                            height: isMobile ? 6 : 7,
                            decoration: BoxDecoration(
                              color: widget.config.color,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: widget.config.color.withValues(alpha: 0.6),
                                  blurRadius: 5,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: isMobile ? 6 : 8),
                          Flexible(
                            child: Text(
                              widget.config.label,
                              style: AppTextStyles.bodySmall(
                                color: widget.isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B),
                                weight: FontWeight.w600,
                              ).copyWith(
                                fontSize: isMobile ? 11 : 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: isMobile ? 4 : 8),

                      // Large Animated Count
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0,
                          end: widget.config.count.toDouble(),
                        ),
                        duration: const Duration(milliseconds: 850),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) {
                          return Text(
                            value.toInt().toString(),
                            style: AppTextStyles.h1(
                              color: widget.isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ).copyWith(
                              fontSize: isMobile ? 18 : 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 4),

                // Right: Circular Animated Percentage Badge
                _CircularPercentageBadge(
                  percentage: widget.config.percentage,
                  color: widget.config.color,
                  isDark: widget.isDark,
                  isMobile: isMobile,
                  entryAnimation: cardAnimation,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircularPercentageBadge extends StatelessWidget {
  final double percentage;
  final Color color;
  final bool isDark;
  final bool isMobile;
  final Animation<double> entryAnimation;

  const _CircularPercentageBadge({
    required this.percentage,
    required this.color,
    required this.isDark,
    required this.isMobile,
    required this.entryAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final badgeSize = isMobile ? 32.0 : 38.0;

    return AnimatedBuilder(
      animation: entryAnimation,
      builder: (context, _) {
        final animatedPct = percentage * entryAnimation.value;

        return SizedBox(
          width: badgeSize,
          height: badgeSize,
          child: CustomPaint(
            painter: _CircularProgressPainter(
              progress: (animatedPct / 100).clamp(0.0, 1.0),
              color: color,
              trackColor: isDark
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFE2E8F0),
              strokeWidth: isMobile ? 2.8 : 3.5,
            ),
            child: Center(
              child: Text(
                '${animatedPct.toInt()}%',
                style: TextStyle(
                  fontSize: isMobile ? 9.0 : 10.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CircularProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  _CircularProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Track circle
    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius, trackPaint);

    // Progress arc
    if (progress > 0) {
      final progressPaint = Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final sweepAngle = 2 * math.pi * progress;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircularProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
