class AppConstants {
  AppConstants._();

  static const String appName = 'DOTSHOT';
  static const String appSubtitle = 'Digital Admin';
  static const String firebaseProjectId = 'dotshot-digital-attendance';
  static const String firebaseStorageBucket = 'dotshot-digital-attendance.firebasestorage.app';

  /// Paste the public Web Push VAPID key from this Firebase project's Cloud Messaging settings.
  static const String webVapidKey = 'BPQYZfY28SlYHMw6APoXTtI-ebfg-U7KLssyM_uOvip4m7GlFE9KZR_CfHA5MM0zchWAWTfAVMn90qH2H_sUcvU';

  // Navigation Items
  static const String navDashboard = 'Dashboard';
  static const String navEmployees = 'Employees';
  static const String navAttendance = 'Attendance';
  static const String navLeaveRequests = 'Leave Requests';
  static const String navLateArrivals = 'Late Arrivals';
  static const String navTasks = 'Tasks';
  static const String navEodReports = 'EOD Reports';
  static const String navMessages = 'Messages';
  static const String navNotifications = 'Notifications';
  static const String navSettings = 'Settings';
  static const String navProfile = 'Profile';

  // Firestore Collections
  static const String colUsers = 'users';
  static const String colAttendance = 'attendance';
  static const String colLeaveRequests = 'leave_requests';
  static const String colTasks = 'tasks';
  static const String colEodReports = 'eod_reports';
  static const String colChats = 'chats';
  static const String colMessages = 'messages';
  static const String colNotifications = 'notifications';
  static const String colAdminNotifications = 'admin_notifications';
  static const String colAdminTokens = 'admin_tokens';
  static const String colAdminUsers = 'admin_users';
  static const String colFcmTokens = 'fcm_tokens';
  static const String colAdminLeaves = 'admin_leaves';
  static const String colPushDispatchQueue = 'push_dispatch_queue';
  static const String colTodayNotes = 'today_notes';
  static const String colLateArrivalNotices = 'late_arrival_notices';
  static const String colSupportTickets = 'support_tickets';
  static const String colSettings = 'settings';
  static const String colPayroll = 'payroll_records';
  static const String colPayrollRevisions = 'revisions';

  // Storage Folders
  static const String storageProfileImages = 'profile_images';
  static const String storageChatAttachments = 'chat_attachments';
  static const String storageExports = 'exports';

  // User Roles
  static const String roleAdmin = 'admin';
  static const String roleManager = 'manager';
  static const String roleEmployee = 'employee';

  /// Specific employee IDs excluded from notifications and admin feeds per requirements
  static const Set<String> excludedEmployeeIds = {'DDRP145', 'DDUS111'};

  /// Specific employee names excluded from notifications per requirements (empty by default; exclusions handled by ID or root cause)
  static const Set<String> excludedEmployeeNames = {};

  /// Checks if an employee ID, UID, or document ID is in the excluded list (case-insensitive)
  static bool isExcludedEmployeeId(String? id) {
    if (id == null || id.trim().isEmpty) return false;
    final clean = id.trim().toUpperCase();
    return excludedEmployeeIds.contains(clean);
  }

  /// Checks if an employee name matches an excluded name (case-insensitive)
  static bool isExcludedEmployeeName(String? name) {
    if (name == null || name.trim().isEmpty) return false;
    final clean = name.trim().toUpperCase();
    return excludedEmployeeNames.contains(clean);
  }

  // Shift & Attendance Policy Rules (Project 1 Code authoritative standard)
  static const int officeStartHour = 10;
  static const int officeStartMinute = 30; // 10:30 AM
  static const int lateCutoffHour = 10;
  static const int lateCutoffMinute = 45; // 10:45 AM
  static const int officeEndHour = 19; // 07:00 PM (19:00)
  static const int officeEndMinute = 0; // 07:00 PM
  static const int standardWorkingMinutes = 480; // 8 Hours
  static const int allowedBreakMinutes = 45; // 45 Minutes daily allowance
  static const double geofenceRadiusMeters = 50.0;

  static const String officeStartTimeFormatted = '10:30 AM';
  static const String lateCutoffTimeFormatted = '10:45 AM';
  static const String officeEndTimeFormatted = '07:00 PM';
  static const String standardShiftFormatted = '08h 30m';

  // Attendance Statuses
  static const String statusFullDay = 'FULL DAY';
  static const String statusHalfDay = 'HALF DAY';
  static const String statusWorking = 'Working';
  static const String statusOnBreak = 'On Break';
  static const String statusNotCheckedIn = 'Not Checked In';
  static const String statusLeave = 'Leave';
  static const String statusAbsent = 'Absent';
  static const String statusWeekOff = 'Week Off';

  // Admin Leave Types
  static const String leaveTypeOfficeLeave = 'Office Leave';
  static const String leaveTypePublicHoliday = 'Public Holiday';
  static const String leaveTypeWeekOff = 'Week Off';
  static const String leaveTypeEmergencyLeave = 'Emergency Leave';
  static const String leaveTypeCustomLeave = 'Custom Leave';

  static const List<String> adminLeaveTypes = [
    leaveTypeOfficeLeave,
    leaveTypePublicHoliday,
    leaveTypeWeekOff,
    leaveTypeEmergencyLeave,
    leaveTypeCustomLeave,
  ];

  // Departments
  static const List<String> departments = [
    'All Departments',
    'Development',
    'Technology',
    'Design',
    'Quality Assurance',
    'HR',
    'Marketing',
    'Operations',
    'Administration',
    'Finance',
  ];
}
