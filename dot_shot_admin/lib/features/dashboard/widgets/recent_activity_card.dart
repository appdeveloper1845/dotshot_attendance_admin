import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/responsive/screen_type.dart';
import '../../../models/app_notification.dart';
import '../../../models/attendance_record.dart';
import '../../../models/employee.dart';
import '../../../models/eod_report.dart';
import '../../../models/leave_request.dart';
import '../../../models/task_item.dart';
import '../../../repositories/notification_repository.dart';
import '../../../widgets/common/employee_avatar.dart';

class RecentActivityCard extends StatelessWidget {
  final List<AttendanceRecord>? attendanceRecords;
  final List<LeaveRequest>? leaveRequests;
  final List<TaskItem>? tasks;
  final List<EodReport>? eodReports;
  final List<Employee>? employees;
  final List<AppNotification>? notifications;
  final NotificationRepository? notificationRepo;
  final Map<String, String>? employeePhotoMap;
  final Map<String, String>? employeeNameMap;
  final void Function(int sectionIndex)? onNavigateToSection;
  final double? maxHeight;
  final double? height;

  const RecentActivityCard({
    super.key,
    this.attendanceRecords,
    this.leaveRequests,
    this.tasks,
    this.eodReports,
    this.employees,
    this.notifications,
    this.notificationRepo,
    this.employeePhotoMap,
    this.employeeNameMap,
    this.onNavigateToSection,
    this.maxHeight,
    this.height,
  });

  /// Current DateTime in Indian Standard Time (IST, UTC+5:30)
  static DateTime get _nowIst =>
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  /// Convert any DateTime to IST
  static DateTime _toIst(DateTime dt) {
    final utc = dt.isUtc ? dt : dt.toUtc();
    return utc.add(const Duration(hours: 5, minutes: 30));
  }

  /// Safe date parsing from Timestamp, String, DateTime, or int
  static DateTime? _parseDateSafe(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String && value.trim().isNotEmpty) {
      final str = value.trim();
      final parsed = DateTime.tryParse(str);
      if (parsed != null) return parsed;
      final parts = str.split(RegExp(r'[-/]'));
      if (parts.length == 3) {
        if (parts[0].length == 4) {
          final y = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          final d = int.tryParse(parts[2]);
          if (y != null && m != null && d != null) return DateTime(y, m, d);
        } else if (parts[2].length == 4) {
          final d = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          final y = int.tryParse(parts[2]);
          if (y != null && m != null && d != null) return DateTime(y, m, d);
        }
      }
    }
    return null;
  }

  /// Check whether given DateTime belongs to Today in Indian Standard Time (IST)
  static bool _isTodayIst(DateTime dt) {
    final nowIst = _nowIst;
    if (dt.year == nowIst.year && dt.month == nowIst.month && dt.day == nowIst.day) {
      return true;
    }
    final istDt = _toIst(dt);
    return istDt.year == nowIst.year &&
        istDt.month == nowIst.month &&
        istDt.day == nowIst.day;
  }

  /// Check whether given DateTime belongs to Yesterday in Indian Standard Time (IST)
  static bool _isYesterdayIst(DateTime dt) {
    final yestIst = _nowIst.subtract(const Duration(days: 1));
    if (dt.year == yestIst.year && dt.month == yestIst.month && dt.day == yestIst.day) {
      return true;
    }
    final istDt = _toIst(dt);
    return istDt.year == yestIst.year &&
        istDt.month == yestIst.month &&
        istDt.day == yestIst.day;
  }

  /// Today's YYYY-MM-DD date key in Indian Standard Time
  static String get _todayIstKey {
    final nowIst = _nowIst;
    final y = nowIst.year.toString().padLeft(4, '0');
    final m = nowIst.month.toString().padLeft(2, '0');
    final d = nowIst.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String? _resolvePhoto({
    String? directPhoto,
    String? id,
    String? uid,
    String? name,
  }) {
    if (directPhoto != null && directPhoto.trim().isNotEmpty) {
      return directPhoto.trim();
    }
    if (employeePhotoMap == null || employeePhotoMap!.isEmpty) {
      return null;
    }
    final possibleKeys = <String?>[id, uid, name];
    for (final key in possibleKeys) {
      if (key == null || key.trim().isEmpty) continue;
      final photo = employeePhotoMap![key.trim()];
      if (photo != null && photo.trim().isNotEmpty) {
        return photo.trim();
      }
    }
    return null;
  }

  static bool _isGenericOrId(String name) {
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty ||
        lower == 'employee' ||
        lower == 'team member' ||
        lower == 'developer' ||
        lower == 'staff' ||
        lower == 'user' ||
        lower == 'new user' ||
        lower == 'admin' ||
        lower == 'super admin' ||
        lower == 'administrator') {
      return true;
    }
    return false;
  }

  String _resolveName({
    String? directName,
    String? id,
    String? uid,
  }) {
    // 1. Check if employeeNameMap has an exact match for id, uid, or directName
    if (employeeNameMap != null && employeeNameMap!.isNotEmpty) {
      final candidates = <String?>[
        id,
        uid,
        directName,
        if (id != null && id.contains('_')) id.split('_').last,
        if (uid != null && uid.contains('_')) uid.split('_').last,
        if (id != null && id.contains('_')) id.split('_').first,
        if (uid != null && uid.contains('_')) uid.split('_').first,
      ];
      for (final key in candidates) {
        if (key == null || key.trim().isEmpty) continue;
        final k = key.trim();
        if (employeeNameMap!.containsKey(k) && employeeNameMap![k]!.isNotEmpty) {
          return employeeNameMap![k]!;
        }
        final lower = k.toLowerCase();
        if (employeeNameMap!.containsKey(lower) && employeeNameMap![lower]!.isNotEmpty) {
          return employeeNameMap![lower]!;
        }
      }
    }

    // 2. If directName is valid and not generic, clean and return it
    if (directName != null && directName.trim().isNotEmpty && !_isGenericOrId(directName)) {
      return Employee.cleanNameOf(directName.trim());
    }

    // 3. Fallback to directName or 'Employee'
    if (directName != null && directName.trim().isNotEmpty) {
      return directName.trim();
    }
    return 'Employee';
  }

  String _canonicalUserKey({String? id, String? uid, String? name}) {
    // 1. Try to correlate with employees list if available
    if (employees != null && employees!.isNotEmpty) {
      for (final emp in employees!) {
        final matchesUid = uid != null && uid.isNotEmpty && (emp.uid == uid || emp.id == uid);
        final matchesId = id != null && id.isNotEmpty && (emp.id == id || emp.uid == id);
        final matchesName = name != null && name.isNotEmpty &&
            Employee.cleanNameOf(name).toLowerCase() == Employee.cleanNameOf(emp.name).toLowerCase();

        if (matchesUid || matchesId || matchesName) {
          if (emp.uid.isNotEmpty) return emp.uid.toLowerCase();
          if (emp.id.isNotEmpty) return emp.id.toLowerCase();
          return emp.name.trim().toLowerCase();
        }
      }
    }

    // 2. Direct fallback
    if (uid != null && uid.trim().isNotEmpty) {
      return uid.trim().toLowerCase();
    }
    if (id != null && id.trim().isNotEmpty) {
      return id.trim().toLowerCase();
    }
    if (name != null && name.trim().isNotEmpty) {
      final cleaned = Employee.cleanNameOf(name.trim()).toLowerCase();
      if (!_isGenericOrId(cleaned)) {
        return cleaned;
      }
    }
    return 'unknown_user';
  }

  String _formatActivityTime(DateTime dt) {
    final istDt = _toIst(dt);
    final timeStr = DateFormat('hh:mm a').format(istDt);
    if (_isTodayIst(dt)) {
      return 'Today, $timeStr';
    } else if (_isYesterdayIst(dt)) {
      return 'Yesterday, $timeStr';
    } else {
      final dateStr = DateFormat('dd MMM').format(istDt);
      return '$dateStr, $timeStr';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryText = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryText = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final rawActivities = <_RecentActivity>[];

    final effectiveNotifications = notifications ??
        notificationRepo?.validNotifications ??
        notificationRepo?.allNotifications.where((n) => !n.isExcluded).toList();

    // =========================================================================
    // Primary Source: Universal Admin Notifications Stream (Same as Notifications Page)
    // =========================================================================
    if (effectiveNotifications != null && effectiveNotifications.isNotEmpty) {
      for (final notif in effectiveNotifications) {
        if (notif.isExcluded) continue;

        final time = notif.createdAt ?? DateTime.now();

        // Show only activities performed today in Indian Standard Time (IST)
        if (!notif.isToday && !_isTodayIst(time)) continue;

        final empName = _resolveName(
          directName: notif.cleanEmployeeName,
          id: notif.employeeId,
          uid: notif.userId,
        );
        final photo = _resolvePhoto(
          directPhoto: notif.profileImageUrl,
          id: notif.employeeId,
          uid: notif.userId,
          name: empName,
        );
        final initials = Employee.generateInitials(empName);

        IconData icon = Icons.notifications_rounded;
        Color badgeColor = AppColors.primary;
        int targetSec = notif.targetNavIndex;
        String cat = notif.type.toLowerCase();
        final eventType = notif.eventType.toLowerCase();
        final titleLower = notif.title.toLowerCase();

        // 1. Login / Logout
        if (cat == 'login' ||
            eventType == 'login' ||
            cat.contains('login') ||
            titleLower.contains('logged in') ||
            titleLower.contains('sign in')) {
          cat = 'login';
          icon = Icons.login_rounded;
          badgeColor = const Color(0xFF10B981);
          targetSec = 1; // Employees
        } else if (cat == 'logout' ||
            eventType == 'logout' ||
            cat.contains('logout') ||
            titleLower.contains('logged out') ||
            titleLower.contains('sign out')) {
          cat = 'logout';
          icon = Icons.logout_rounded;
          badgeColor = const Color(0xFFF97316);
          targetSec = 1; // Employees
        }
        // 2. Attendance (Check-in, Check-out, Breaks)
        else if (eventType.contains('check_in') ||
            cat.contains('check_in') ||
            cat.contains('checkin') ||
            titleLower.contains('check-in') ||
            titleLower.contains('checked in')) {
          cat = 'check_in';
          icon = Icons.login_rounded;
          badgeColor = const Color(0xFF10B981);
          targetSec = 2; // Attendance
        } else if (eventType.contains('check_out') ||
            cat.contains('check_out') ||
            cat.contains('checkout') ||
            titleLower.contains('check-out') ||
            titleLower.contains('checked out')) {
          cat = 'check_out';
          icon = Icons.logout_rounded;
          badgeColor = const Color(0xFF3B82F6);
          targetSec = 2; // Attendance
        } else if (eventType.contains('break') ||
            cat.contains('break') ||
            titleLower.contains('break')) {
          if (eventType.contains('start') ||
              titleLower.contains('start') ||
              titleLower.contains('on break')) {
            cat = 'break_in';
            icon = Icons.free_breakfast_rounded;
            badgeColor = const Color(0xFFF59E0B);
          } else {
            cat = 'break_out';
            icon = Icons.play_arrow_rounded;
            badgeColor = const Color(0xFF06B6D4);
          }
          targetSec = 2; // Attendance
        }
        // 3. Leave Requests & Approvals/Rejections
        else if (cat.contains('leave') ||
            eventType.contains('leave') ||
            titleLower.contains('leave')) {
          if (eventType.contains('approved') || titleLower.contains('approved')) {
            cat = 'leave_approved';
            icon = Icons.check_circle_rounded;
            badgeColor = const Color(0xFF10B981);
          } else if (eventType.contains('rejected') || titleLower.contains('rejected')) {
            cat = 'leave_rejected';
            icon = Icons.cancel_rounded;
            badgeColor = const Color(0xFFEF4444);
          } else {
            cat = 'leave_applied';
            icon = Icons.event_note_rounded;
            badgeColor = const Color(0xFFF59E0B);
          }
          targetSec = 3; // Leave Requests
        }
        // 4. EOD Reports
        else if (cat.contains('eod') ||
            eventType.contains('eod') ||
            titleLower.contains('eod')) {
          cat = 'eod_submitted';
          icon = Icons.assignment_turned_in_rounded;
          badgeColor = const Color(0xFF8B5CF6);
          targetSec = 5; // EOD Reports
        }
        // 5. Tasks
        else if (cat.contains('task') ||
            eventType.contains('task') ||
            titleLower.contains('task')) {
          if (eventType.contains('completed') ||
              titleLower.contains('completed') ||
              (notif.metadata?['status']?.toString().toLowerCase() == 'completed')) {
            cat = 'task_completed';
            icon = Icons.task_alt_rounded;
            badgeColor = const Color(0xFF10B981);
          } else {
            cat = 'task_assigned';
            icon = Icons.assignment_outlined;
            badgeColor = const Color(0xFF3B82F6);
          }
          targetSec = 4; // Tasks
        }
        // 6. Profile Updates (Included for all users today, preserving separate updates)
        else if (cat.contains('profile') ||
            eventType.contains('profile') ||
            titleLower.contains('profile')) {
          cat = 'profile_updated';
          icon = Icons.manage_accounts_rounded;
          badgeColor = const Color(0xFFF59E0B);
          targetSec = 1; // Employees
        } else if (cat.contains('user')) {
          cat = 'user';
          icon = Icons.person_rounded;
          badgeColor = const Color(0xFFF59E0B);
          targetSec = 1; // Employees
        } else if (cat.contains('attend')) {
          cat = 'attendance';
          icon = Icons.access_time_filled_rounded;
          badgeColor = const Color(0xFF10B981);
          targetSec = 2; // Attendance
        }

        String actTitle = notif.title.trim();
        final lowerTitle = actTitle.toLowerCase();
        final isGenericTitle = lowerTitle == 'employee check-in' ||
            lowerTitle == 'check-in' ||
            lowerTitle == 'check in' ||
            lowerTitle == 'employee check-out' ||
            lowerTitle == 'check-out' ||
            lowerTitle == 'check out' ||
            lowerTitle == 'late check-in alert' ||
            lowerTitle == 'profile updated' ||
            lowerTitle == 'eod report submitted' ||
            lowerTitle == 'eod submitted' ||
            lowerTitle == 'task update' ||
            lowerTitle == 'task completed' ||
            lowerTitle == 'task assigned' ||
            lowerTitle == 'break started' ||
            lowerTitle == 'break ended' ||
            lowerTitle == 'employee login' ||
            lowerTitle == 'login' ||
            lowerTitle == 'employee logout' ||
            lowerTitle == 'logout';

        if (isGenericTitle && empName != 'Employee') {
          if (cat == 'login') {
            actTitle = '$empName logged in';
          } else if (cat == 'logout') {
            actTitle = '$empName logged out';
          } else if (cat == 'check_in') {
            actTitle = '$empName checked in';
          } else if (cat == 'check_out') {
            actTitle = '$empName checked out';
          } else if (cat == 'break_in') {
            actTitle = '$empName started break';
          } else if (cat == 'break_out') {
            actTitle = '$empName resumed work';
          } else if (cat == 'leave_applied') {
            actTitle = '$empName requested leave';
          } else if (cat == 'leave_approved') {
            actTitle = 'Leave approved for $empName';
          } else if (cat == 'leave_rejected') {
            actTitle = 'Leave rejected for $empName';
          } else if (cat == 'eod_submitted') {
            actTitle = '$empName submitted EOD report';
          } else if (cat == 'profile_updated') {
            actTitle = '$empName updated profile';
          } else if (cat == 'task_assigned') {
            actTitle = 'Task assigned to $empName';
          } else if (cat == 'task_completed') {
            actTitle = '$empName completed task';
          }
        }

        final actId = notif.id.isNotEmpty
            ? notif.id
            : 'notif_${cat}_${time.millisecondsSinceEpoch}';

        rawActivities.add(
          _RecentActivity(
            activityId: actId,
            notificationId: notif.id.isNotEmpty ? notif.id : null,
            isRead: notif.isRead,
            category: cat,
            employeeId: notif.employeeId ?? notif.userId ?? '',
            employeeName: empName,
            title: actTitle,
            subtitle: notif.description.trim(),
            timestamp: time,
            icon: icon,
            badgeColor: badgeColor,
            initials: initials,
            photoUrl: photo,
            targetSection: targetSec,
          ),
        );
      }
    } else {
      // Fallback: Build activities from local collections if notifications stream is empty/unavailable
      // =========================================================================
      // 1. Profile Updated (From Employees Collection)
      // Note: New Account Created activities are excluded per user requirements.
      // =========================================================================
      if (employees != null) {
        for (final emp in employees!) {
          final photo = _resolvePhoto(
            directPhoto: emp.photoUrl,
            id: emp.id,
            uid: emp.uid,
            name: emp.name,
          );
          final initials = emp.initials.trim().isNotEmpty
              ? emp.initials.trim()
              : AttendanceRecord.generateInitials(emp.name);

          // Profile Updated (Today in IST)
          // Show profile updates for all users from today
          if (emp.updatedAt != null && _isTodayIst(emp.updatedAt!)) {
            final isDistinctUpdate = emp.createdAt == null ||
                emp.updatedAt!.difference(emp.createdAt!).inSeconds.abs() > 120;
            if (isDistinctUpdate) {
              final userKey = _canonicalUserKey(id: emp.id, uid: emp.uid, name: emp.name);
              rawActivities.add(
                _RecentActivity(
                  activityId: 'profile_updated_${userKey}_${emp.updatedAt!.millisecondsSinceEpoch}',
                  category: 'profile_updated',
                  employeeId: emp.id,
                  employeeName: emp.name,
                  title: '${emp.name} updated profile',
                  subtitle: 'Profile details updated • ${emp.department}',
                  timestamp: emp.updatedAt!,
                  icon: Icons.manage_accounts_rounded,
                  badgeColor: const Color(0xFFF59E0B),
                  initials: initials,
                  photoUrl: photo,
                  targetSection: 1, // Employees Screen
                ),
              );
            }
          }
        }
      }

    // =========================================================================
    // 2. Check-In, Check-Out, Break-In, Break-Out, Attendance Marked (TODAY ONLY)
    // =========================================================================
    if (attendanceRecords != null) {
      for (final record in attendanceRecords!) {
        final isRecordToday = record.dateKey == _todayIstKey || _isTodayIst(record.date);

        final photo = _resolvePhoto(
          directPhoto: record.photoUrl,
          id: record.employeeId,
          uid: record.uid,
          name: record.employeeName,
        );
        final name = _resolveName(
          directName: record.employeeName,
          id: record.employeeId,
          uid: record.uid,
        );
        final initials = record.initials.trim().isNotEmpty
            ? record.initials.trim()
            : AttendanceRecord.generateInitials(name);
        final userKey = _canonicalUserKey(id: record.employeeId, uid: record.uid, name: name);

        // A. Check-In (Today in IST)
        if (record.checkInTime != null && _isTodayIst(record.checkInTime!)) {
          final inIst = _toIst(record.checkInTime!);
          final isLate = record.status.toUpperCase() == 'HALF DAY' ||
              (inIst.hour > 10 || (inIst.hour == 10 && inIst.minute > 30));
          final inFormatted = record.checkIn.isNotEmpty
              ? record.checkIn
              : DateFormat('hh:mm a').format(inIst);
          final sub = isLate
              ? 'Attendance • Late Check-In ($inFormatted)'
              : 'Attendance • Check-In ($inFormatted)';
          rawActivities.add(
            _RecentActivity(
              activityId: 'check_in_${userKey}_${record.checkInTime!.millisecondsSinceEpoch}',
              category: 'check_in',
              employeeId: record.employeeId,
              employeeName: name,
              title: '$name checked in',
              subtitle: sub,
              timestamp: record.checkInTime!,
              icon: Icons.login_rounded,
              badgeColor: isLate ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
              initials: initials,
              photoUrl: photo,
              targetSection: 2, // Attendance Screen
            ),
          );
        }

        // B. Break Sessions / Break In & Out (Today in IST)
        if (record.breakSessions.isNotEmpty) {
          for (final session in record.breakSessions) {
            if (session.startTime != null && _isTodayIst(session.startTime!)) {
              rawActivities.add(
                _RecentActivity(
                  activityId: 'break_in_${userKey}_${session.startTime!.millisecondsSinceEpoch}',
                  category: 'break_in',
                  employeeId: record.employeeId,
                  employeeName: name,
                  title: '$name started break',
                  subtitle: 'Break • Started',
                  timestamp: session.startTime!,
                  icon: Icons.free_breakfast_rounded,
                  badgeColor: const Color(0xFFF59E0B),
                  initials: initials,
                  photoUrl: photo,
                  targetSection: 2,
                ),
              );
            }
            if (session.endTime != null && _isTodayIst(session.endTime!)) {
              final durationSub = session.durationMinutes > 0
                  ? 'Break • Resumed (${session.durationMinutes}m break)'
                  : 'Break • Resumed';
              rawActivities.add(
                _RecentActivity(
                  activityId: 'break_out_${userKey}_${session.endTime!.millisecondsSinceEpoch}',
                  category: 'break_out',
                  employeeId: record.employeeId,
                  employeeName: name,
                  title: '$name resumed work',
                  subtitle: durationSub,
                  timestamp: session.endTime!,
                  icon: Icons.play_arrow_rounded,
                  badgeColor: const Color(0xFF06B6D4),
                  initials: initials,
                  photoUrl: photo,
                  targetSection: 2,
                ),
              );
            }
          }
        } else if (isRecordToday) {
          // Document level break fields for today's record
          if (record.isOnBreak) {
            final breakStart = record.breakStartTime ??
                record.updatedAt ??
                record.checkInTime ??
                record.date;
            rawActivities.add(
              _RecentActivity(
                activityId: 'break_in_${userKey}_${breakStart.millisecondsSinceEpoch}',
                category: 'break_in',
                employeeId: record.employeeId,
                employeeName: name,
                title: '$name started break',
                subtitle: 'Break • In Progress',
                timestamp: breakStart,
                icon: Icons.free_breakfast_rounded,
                badgeColor: const Color(0xFFF59E0B),
                initials: initials,
                photoUrl: photo,
                targetSection: 2,
              ),
            );
          } else if (record.breakEndTime != null && _isTodayIst(record.breakEndTime!)) {
            final totalMins = record.totalBreakMinutes > 0
                ? record.totalBreakMinutes
                : record.breakMinutes;
            final durationSub = totalMins > 0
                ? 'Break • Resumed (${totalMins}m break)'
                : 'Break • Resumed';
            rawActivities.add(
              _RecentActivity(
                activityId: 'break_out_${userKey}_${record.breakEndTime!.millisecondsSinceEpoch}',
                category: 'break_out',
                employeeId: record.employeeId,
                employeeName: name,
                title: '$name resumed work',
                subtitle: durationSub,
                timestamp: record.breakEndTime!,
                icon: Icons.play_arrow_rounded,
                badgeColor: const Color(0xFF06B6D4),
                initials: initials,
                photoUrl: photo,
                targetSection: 2,
              ),
            );
          }
        }

        // C. Check-Out (Today in IST)
        if (record.checkOutTime != null && _isTodayIst(record.checkOutTime!)) {
          final outIst = _toIst(record.checkOutTime!);
          final outFormatted = record.checkOut.isNotEmpty && record.checkOut != '--:--'
              ? record.checkOut
              : DateFormat('hh:mm a').format(outIst);
          rawActivities.add(
            _RecentActivity(
              activityId: 'check_out_${userKey}_${record.checkOutTime!.millisecondsSinceEpoch}',
              category: 'check_out',
              employeeId: record.employeeId,
              employeeName: name,
              title: '$name checked out',
              subtitle: 'Attendance • Out at $outFormatted • ${record.status}',
              timestamp: record.checkOutTime!,
              icon: Icons.logout_rounded,
              badgeColor: const Color(0xFF3B82F6),
              initials: initials,
              photoUrl: photo,
              targetSection: 2,
            ),
          );
        }

        // D. Attendance Marked / Updated manually without direct check-in (Today)
        if (isRecordToday &&
            record.checkInTime == null &&
            record.status.isNotEmpty &&
            record.status.toUpperCase() != 'PENDING' &&
            record.status.toUpperCase() != 'ABSENT') {
          final markTime = record.updatedAt ?? record.createdAt ?? record.date;
          rawActivities.add(
            _RecentActivity(
              activityId: 'attendance_marked_${userKey}_${markTime.millisecondsSinceEpoch}',
              category: 'attendance_marked',
              employeeId: record.employeeId,
              employeeName: name,
              title: 'Attendance marked for $name',
              subtitle: 'Status: ${record.status} • ${record.dateKey}',
              timestamp: markTime,
              icon: Icons.fact_check_rounded,
              badgeColor: const Color(0xFF14B8A6),
              initials: initials,
              photoUrl: photo,
              targetSection: 2,
            ),
          );
        }
      }
    }

    // =========================================================================
    // 3. EOD Reports Submitted (TODAY ONLY)
    // =========================================================================
    if (eodReports != null) {
      for (final report in eodReports!) {
        final parsedDate = report.createdAt ??
            _parseDateSafe(report.submittedTime) ??
            _parseDateSafe(report.date) ??
            DateTime.now();

        final isEodToday = report.date == _todayIstKey || _isTodayIst(parsedDate);
        if (!isEodToday) continue;

        final photo = _resolvePhoto(
          directPhoto: report.photoUrl,
          id: report.employeeId,
          uid: report.userId,
          name: report.employeeName,
        );
        final name = _resolveName(
          directName: report.employeeName,
          id: report.employeeId,
          uid: report.userId,
        );
        final initials = report.initials.trim().isNotEmpty
            ? report.initials.trim()
            : AttendanceRecord.generateInitials(name);
        final userKey = _canonicalUserKey(id: report.employeeId, uid: report.userId, name: name);

        final tasksCount = report.tasksCompleted.length;
        final sub = tasksCount > 0
            ? 'EOD Report • ${report.project} • $tasksCount tasks completed'
            : 'EOD Report • ${report.project} • ${report.hoursWorked} worked';

        rawActivities.add(
          _RecentActivity(
            activityId: 'eod_${userKey}_${parsedDate.millisecondsSinceEpoch}',
            category: 'eod_submitted',
            employeeId: report.employeeId,
            employeeName: name,
            title: '$name submitted EOD report',
            subtitle: sub,
            timestamp: parsedDate,
            icon: Icons.assignment_turned_in_rounded,
            badgeColor: const Color(0xFF8B5CF6),
            initials: initials,
            photoUrl: photo,
            targetSection: 5, // EOD Reports Screen
          ),
        );
      }
    }

    // =========================================================================
    // 4. Leave Requests (Applied, Approved, Rejected - TODAY ONLY)
    // =========================================================================
    if (leaveRequests != null) {
      for (final req in leaveRequests!) {
        final photo = _resolvePhoto(
          directPhoto: req.photoUrl,
          id: req.employeeId,
          uid: req.userId,
          name: req.employeeName,
        );
        final name = _resolveName(
          directName: req.employeeName,
          id: req.employeeId,
          uid: req.userId,
        );
        final initials = req.initials.trim().isNotEmpty
            ? req.initials.trim()
            : AttendanceRecord.generateInitials(name);

        // A. Applied Today
        if (_isTodayIst(req.appliedAt)) {
          rawActivities.add(
            _RecentActivity(
              activityId: 'leave_applied_${req.id.toLowerCase()}_${req.appliedAt.millisecondsSinceEpoch}',
              category: 'leave_applied',
              employeeId: req.employeeId,
              employeeName: name,
              title: '$name requested leave',
              subtitle: 'Leave Request • ${req.leaveType} (${req.totalDays}d) • ${req.status}',
              timestamp: req.appliedAt,
              icon: Icons.event_note_rounded,
              badgeColor: const Color(0xFFF59E0B),
              initials: initials,
              photoUrl: photo,
              targetSection: 3, // Leave Requests Screen
            ),
          );
        }

        // B. Reviewed / Approved / Rejected Today
        final statusLower = req.status.toLowerCase().trim();
        if (req.updatedAt != null && _isTodayIst(req.updatedAt!)) {
          if (statusLower == 'approved') {
            rawActivities.add(
              _RecentActivity(
                activityId: 'leave_approved_${req.id.toLowerCase()}_${req.updatedAt!.millisecondsSinceEpoch}',
                category: 'leave_approved',
                employeeId: req.employeeId,
                employeeName: name,
                title: 'Leave approved for $name',
                subtitle: 'Leave Approved • ${req.leaveType} • ${req.dateRange}',
                timestamp: req.updatedAt!,
                icon: Icons.check_circle_rounded,
                badgeColor: const Color(0xFF10B981),
                initials: initials,
                photoUrl: photo,
                targetSection: 3,
              ),
            );
          } else if (statusLower == 'rejected') {
            rawActivities.add(
              _RecentActivity(
                activityId: 'leave_rejected_${req.id.toLowerCase()}_${req.updatedAt!.millisecondsSinceEpoch}',
                category: 'leave_rejected',
                employeeId: req.employeeId,
                employeeName: name,
                title: 'Leave rejected for $name',
                subtitle: 'Leave Rejected • ${req.leaveType}',
                timestamp: req.updatedAt!,
                icon: Icons.cancel_rounded,
                badgeColor: const Color(0xFFEF4444),
                initials: initials,
                photoUrl: photo,
                targetSection: 3,
              ),
            );
          }
        }
      }
    }

    // =========================================================================
    // 5. Tasks (Assigned, Completed - TODAY ONLY)
    // =========================================================================
    if (tasks != null) {
      for (final task in tasks!) {
        final photo = _resolvePhoto(
          directPhoto: task.photoUrl,
          id: task.assignedEmployeeId,
          name: task.assignedEmployeeName,
        );
        final name = _resolveName(
          directName: task.assignedEmployeeName,
          id: task.assignedEmployeeId,
        );
        final initials = task.initials.trim().isNotEmpty
            ? task.initials.trim()
            : AttendanceRecord.generateInitials(name);

        if (task.createdAt != null && _isTodayIst(task.createdAt!)) {
          rawActivities.add(
            _RecentActivity(
              activityId: 'task_assigned_${task.id.toLowerCase()}_${task.createdAt!.millisecondsSinceEpoch}',
              category: 'task_assigned',
              employeeId: task.assignedEmployeeId,
              employeeName: name,
              title: 'Task assigned to $name',
              subtitle: 'Task • "${task.title}" • ${task.status}',
              timestamp: task.createdAt!,
              icon: Icons.assignment_outlined,
              badgeColor: const Color(0xFF3B82F6),
              initials: initials,
              photoUrl: photo,
              targetSection: 4, // Tasks Screen
            ),
          );
        }

        if (task.status.toLowerCase() == 'completed' &&
            task.updatedAt != null &&
            _isTodayIst(task.updatedAt!)) {
          rawActivities.add(
            _RecentActivity(
              activityId: 'task_completed_${task.id.toLowerCase()}_${task.updatedAt!.millisecondsSinceEpoch}',
              category: 'task_completed',
              employeeId: task.assignedEmployeeId,
              employeeName: name,
              title: '$name completed task',
              subtitle: 'Task Completed • "${task.title}"',
              timestamp: task.updatedAt!,
              icon: Icons.task_alt_rounded,
              badgeColor: const Color(0xFF10B981),
              initials: initials,
              photoUrl: photo,
              targetSection: 4,
            ),
          );
        }
      }
    }
  }

    // =========================================================================
    // Deduplicate using Unique Activity ID and Sort Latest Activities First
    // =========================================================================
    final seenActivityIds = <String>{};
    final uniqueActivities = <_RecentActivity>[];

    for (final act in rawActivities) {
      if (act.category == 'account_created') continue;
      // Deduplicate using unique activity ID or document ID
      if (seenActivityIds.add(act.activityId)) {
        uniqueActivities.add(act);
      }
    }

    // Sort strictly in descending order (latest activity first)
    uniqueActivities.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Display all available notification/activity records (no .take(10) limitation)
    final latestActivities = uniqueActivities;

    return Container(
      height: height,
      padding: EdgeInsets.all(isMobile ? 14 : AppDimensions.space20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: isMobile ? AppDimensions.roundedMedium : AppDimensions.roundedLarge,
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Recent Activity',
                        style: AppTextStyles.h2(color: primaryText).copyWith(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Activity Count Badge
                    if (uniqueActivities.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${uniqueActivities.length} today',
                          style: AppTextStyles.caption(
                            color: AppColors.primary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 8),
              // Live Indicator Badge
              Container(        
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: AppDimensions.roundedFull,
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Live (Today)',
                      style: AppTextStyles.caption(
                        color: AppColors.success,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          if (latestActivities.isEmpty)
            height != null
                ? Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.04),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.notifications_none_rounded,
                              size: 32,
                              color: secondaryText.withValues(alpha: 0.6),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No activity recorded today',
                            style: AppTextStyles.bodyMedium(
                              color: primaryText,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(
                              'Employee check-ins, breaks, leaves, EOD and updates for today will appear here in real time.',
                              style: AppTextStyles.bodySmall(color: secondaryText),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : maxHeight != null
                    ? SizedBox(
                        height: maxHeight,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.04),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.notifications_none_rounded,
                                  size: 32,
                                  color: secondaryText.withValues(alpha: 0.6),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'No activity recorded today',
                                style: AppTextStyles.bodyMedium(
                                  color: primaryText,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                child: Text(
                                  'Employee check-ins, breaks, leaves, EOD and updates for today will appear here in real time.',
                                  style: AppTextStyles.bodySmall(color: secondaryText),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.04),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_none_rounded,
                                size: 32,
                                color: secondaryText.withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No activity recorded today',
                              style: AppTextStyles.bodyMedium(
                                color: primaryText,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: Text(
                                'Employee check-ins, breaks, leaves, EOD and updates for today will appear here in real time.',
                                style: AppTextStyles.bodySmall(color: secondaryText),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      )
          else if (height != null)
            Expanded(
              child: _DesktopActivityList(
                activities: latestActivities,
                maxHeight: null,
                isDark: isDark,
                notificationRepo: notificationRepo,
                onNavigateToSection: onNavigateToSection,
                formatActivityTime: _formatActivityTime,
              ),
            )
          else if (maxHeight != null)
            _DesktopActivityList(
              activities: latestActivities,
              maxHeight: maxHeight,
              isDark: isDark,
              notificationRepo: notificationRepo,
              onNavigateToSection: onNavigateToSection,
              formatActivityTime: _formatActivityTime,
            )
          else
            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: latestActivities.length,
              separatorBuilder: (ctx, idx) => const SizedBox(height: 2),
              itemBuilder: (context, index) {
                final activity = latestActivities[index];
                return _ActivityItemRow(
                  title: activity.title,
                  subtitle: activity.subtitle,
                  time: _formatActivityTime(activity.timestamp),
                  icon: activity.icon,
                  badgeColor: activity.badgeColor,
                  initials: activity.initials,
                  photoUrl: activity.photoUrl,
                  isRead: activity.isRead,
                  onTap: () {
                    if (activity.notificationId != null && !activity.isRead) {
                      notificationRepo?.markAsRead(activity.notificationId!);
                    }
                    if (onNavigateToSection != null) {
                      onNavigateToSection!(activity.targetSection);
                    }
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// RECENT ACTIVITY MODEL
// =============================================================================

class _RecentActivity {
  final String activityId;
  final String? notificationId;
  final bool isRead;
  final String category;
  final String employeeId;
  final String employeeName;
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final IconData icon;
  final Color badgeColor;
  final String initials;
  final String? photoUrl;
  final int targetSection;

  const _RecentActivity({
    required this.activityId,
    this.notificationId,
    this.isRead = true,
    required this.category,
    required this.employeeId,
    required this.employeeName,
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.icon,
    required this.badgeColor,
    required this.initials,
    this.photoUrl,
    required this.targetSection,
  });
}

// =============================================================================
// ACTIVITY ITEM ROW
// =============================================================================

class _ActivityItemRow extends StatefulWidget {
  final String title;
  final String subtitle;
  final String time;
  final IconData icon;
  final Color badgeColor;
  final String initials;
  final String? photoUrl;
  final bool isRead;
  final VoidCallback? onTap;

  const _ActivityItemRow({
    required this.title,
    required this.subtitle,
    required this.time,
    required this.icon,
    required this.badgeColor,
    required this.initials,
    this.photoUrl,
    this.isRead = true,
    this.onTap,
  });

  @override
  State<_ActivityItemRow> createState() => _ActivityItemRowState();
}

class _ActivityItemRowState extends State<_ActivityItemRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final avatarSize = isMobile ? 36.0 : 40.0;

    final hoverColor = isDark
        ? const Color(0xFF141D30)
        : const Color(0xFFF1F5F9);

    final primaryText = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final mutedText = isDark
        ? AppColors.darkTextMuted
        : AppColors.lightTextMuted;

    return MouseRegion(
      onEnter: (_) {
        if (mounted) setState(() => _isHovered = true);
      },
      onExit: (_) {
        if (mounted) setState(() => _isHovered = false);
      },
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: AppDimensions.roundedMedium,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _isHovered ? hoverColor : Colors.transparent,
            borderRadius: AppDimensions.roundedMedium,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar with Activity Badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  EmployeeAvatar(
                    initials: widget.initials,
                    photoUrl: widget.photoUrl,
                    size: avatarSize,
                    borderRadius: AppDimensions.roundedMedium,
                  ),

                  // Tailored Activity Icon Badge
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: widget.badgeColor.withValues(alpha: 0.8),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        widget.icon,
                        size: 10,
                        color: widget.badgeColor,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(width: 12),

              // Title & Subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!widget.isRead) ...[
                          Container(
                            width: 6.5,
                            height: 6.5,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            widget.title,
                            style: AppTextStyles.bodyMedium(
                              color: primaryText,
                              weight: widget.isRead ? FontWeight.w600 : FontWeight.w700,
                            ).copyWith(
                              fontSize: isMobile ? 13 : 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: AppTextStyles.bodySmall(
                        color: secondaryText,
                      ).copyWith(
                        fontSize: isMobile ? 11 : 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Formatted Time (e.g. Today, 10:45 AM or Yesterday, 05:20 PM)
              Text(
                widget.time,
                style: AppTextStyles.caption(
                  color: mutedText,
                  weight: widget.isRead ? FontWeight.w500 : FontWeight.w600,
                ).copyWith(
                  fontSize: isMobile ? 11 : 12,
                ),
                maxLines: 1,
              ),

            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopActivityList extends StatefulWidget {
  final List<_RecentActivity> activities;
  final double? maxHeight;
  final bool isDark;
  final NotificationRepository? notificationRepo;
  final void Function(int sectionIndex)? onNavigateToSection;
  final String Function(DateTime) formatActivityTime;

  const _DesktopActivityList({
    required this.activities,
    this.maxHeight,
    required this.isDark,
    this.notificationRepo,
    this.onNavigateToSection,
    required this.formatActivityTime,
  });

  @override
  State<_DesktopActivityList> createState() => _DesktopActivityListState();
}

class _DesktopActivityListState extends State<_DesktopActivityList> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listWidget = Theme(
      data: Theme.of(context).copyWith(
        scrollbarTheme: ScrollbarThemeData(
          thumbColor: WidgetStateProperty.all(
            widget.isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
          ),
          radius: const Radius.circular(8),
          thickness: WidgetStateProperty.all(5.0),
        ),
      ),
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        child: ListView.separated(
          controller: _scrollController,
          shrinkWrap: widget.maxHeight != null,
          padding: const EdgeInsets.only(right: 6),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: widget.activities.length,
          separatorBuilder: (ctx, idx) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            final activity = widget.activities[index];
            return _ActivityItemRow(
              title: activity.title,
              subtitle: activity.subtitle,
              time: widget.formatActivityTime(activity.timestamp),
              icon: activity.icon,
              badgeColor: activity.badgeColor,
              initials: activity.initials,
              photoUrl: activity.photoUrl,
              isRead: activity.isRead,
              onTap: () {
                if (activity.notificationId != null && !activity.isRead) {
                  widget.notificationRepo?.markAsRead(activity.notificationId!);
                }
                if (widget.onNavigateToSection != null) {
                  widget.onNavigateToSection!(activity.targetSection);
                }
              },
            );
          },
        ),
      ),
    );

    if (widget.maxHeight != null) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight!),
        child: listWidget,
      );
    }
    return listWidget;
  }
}
