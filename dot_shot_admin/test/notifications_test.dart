import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_admin/features/dashboard/widgets/recent_activity_card.dart';
import 'package:dot_shot_admin/models/app_notification.dart';
import 'package:dot_shot_admin/repositories/notification_repository.dart';

void main() {
  group('AppNotification Model Tests', () {
    test('IST Date Grouping accurately classifies Today, Yesterday, and Previous Dates', () {
      final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final todayDt = nowIst;
      final yesterdayDt = nowIst.subtract(const Duration(days: 1));
      final previousDt = nowIst.subtract(const Duration(days: 5));

      final todayNotif = AppNotification(
        id: 'test_1',
        type: 'attendance',
        eventType: 'check_in',
        title: 'Vikas Patel Checked In',
        description: 'Vikas Patel checked in at 10:30 AM',
        time: 'Just now',
        employeeId: 'DDVP203',
        employeeName: 'Vikas Patel',
        isRead: false,
        createdAt: todayDt,
      );

      final yesterdayNotif = AppNotification(
        id: 'test_2',
        type: 'leave',
        eventType: 'leave_request',
        title: 'New Leave Request: Anjali Sharma',
        description: 'Anjali Sharma requested Sick Leave',
        time: '1d ago',
        employeeId: 'DDAS104',
        employeeName: 'Anjali Sharma',
        isRead: true,
        createdAt: yesterdayDt,
      );

      final previousNotif = AppNotification(
        id: 'test_3',
        type: 'eod',
        eventType: 'eod_submit',
        title: 'EOD Report: Rahul Verma',
        description: 'Rahul Verma submitted EOD',
        time: '5d ago',
        employeeId: 'DDRV305',
        employeeName: 'Rahul Verma',
        isRead: true,
        createdAt: previousDt,
      );

      expect(todayNotif.isToday, isTrue);
      expect(todayNotif.isYesterday, isFalse);
      expect(todayNotif.dateGroupLabel, equals('Today'));

      expect(yesterdayNotif.isToday, isFalse);
      expect(yesterdayNotif.isYesterday, isTrue);
      expect(yesterdayNotif.dateGroupLabel, equals('Yesterday'));

      expect(previousNotif.isToday, isFalse);
      expect(previousNotif.isYesterday, isFalse);
      expect(previousNotif.dateGroupLabel, isNot(equals('Today')));
      expect(previousNotif.dateGroupLabel, isNot(equals('Yesterday')));
    });

    test('Clean employee name removes bracketed identifiers or employee codes', () {
      final notifWithCode = AppNotification(
        id: 'test_clean_1',
        type: 'login',
        title: 'Employee Logged In',
        description: 'Logged in',
        time: 'Just now',
        employeeName: 'Rohan Mehra (DD-002)',
        isRead: false,
      );

      expect(notifWithCode.cleanEmployeeName, equals('Rohan Mehra'));
    });

    test('Navigation index correctly routes according to notification type and targetPage', () {
      const attendanceNotif = AppNotification(
        id: 'n1',
        type: 'attendance',
        targetPage: 'attendance',
        title: 'Attendance',
        description: '',
        time: '',
        isRead: false,
      );
      expect(attendanceNotif.targetNavIndex, equals(2)); // Attendance screen

      const leaveNotif = AppNotification(
        id: 'n2',
        type: 'leave',
        targetPage: 'leave_requests',
        title: 'Leave',
        description: '',
        time: '',
        isRead: false,
      );
      expect(leaveNotif.targetNavIndex, equals(3)); // Leave Requests

      const taskNotif = AppNotification(
        id: 'n3',
        type: 'task',
        targetPage: 'tasks',
        title: 'Task',
        description: '',
        time: '',
        isRead: false,
      );
      expect(taskNotif.targetNavIndex, equals(4)); // Tasks

      const eodNotif = AppNotification(
        id: 'n4',
        type: 'eod',
        targetPage: 'eod_reports',
        title: 'EOD',
        description: '',
        time: '',
        isRead: false,
      );
      expect(eodNotif.targetNavIndex, equals(5)); // EOD Reports

      const employeeNotif = AppNotification(
        id: 'n5',
        type: 'profile',
        targetPage: 'employees',
        title: 'Profile',
        description: '',
        time: '',
        isRead: false,
      );
      expect(employeeNotif.targetNavIndex, equals(1)); // Employees
    });

    test('toFirestore preserves permanent read, isRead, eventType, dateKey and metadata', () {
      final now = DateTime.now();
      final notif = AppNotification(
        id: 'stable_event_123',
        type: 'attendance',
        eventType: 'check_in',
        title: 'Vikas Patel Checked In',
        description: 'Office arrival',
        time: 'Just now',
        userId: 'uid_123',
        employeeId: 'DDVP203',
        employeeName: 'Vikas Patel',
        isRead: false,
        targetPage: 'attendance',
        createdAt: now,
        metadata: {'action': 'check_in', 'isLate': false},
      );

      final map = notif.toFirestore();
      expect(map['notificationId'], equals('stable_event_123'));
      expect(map['type'], equals('attendance'));
      expect(map['eventType'], equals('check_in'));
      expect(map['isRead'], isFalse);
      expect(map['read'], isFalse);
      expect(map['dateKey'], isNotNull);
      expect(map['metadata']['action'], equals('check_in'));
    });
  });

  group('NotificationRepository Date-Wise & Filter Tests', () {
    late NotificationRepository repo;
    final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

    final sampleNotifications = [
      AppNotification(
        id: 'notif_today_1',
        type: 'attendance',
        eventType: 'check_in',
        title: 'Vikas Patel Checked In',
        description: 'Checked in at 10:20 AM',
        time: '10m ago',
        employeeId: 'DDVP203',
        employeeName: 'Vikas Patel',
        isRead: false,
        createdAt: nowIst.subtract(const Duration(minutes: 10)),
      ),
      AppNotification(
        id: 'notif_today_2',
        type: 'break',
        eventType: 'break_start',
        title: 'Vikas Patel On Break',
        description: 'Break started at 01:15 PM',
        time: '5m ago',
        employeeId: 'DDVP203',
        employeeName: 'Vikas Patel',
        isRead: true,
        createdAt: nowIst.subtract(const Duration(minutes: 5)),
      ),
      AppNotification(
        id: 'notif_yesterday_1',
        type: 'leave',
        eventType: 'leave_request',
        title: 'New Leave Request: Anjali Sharma',
        description: 'Submitted leave for tomorrow',
        time: '1d ago',
        employeeId: 'DDAS104',
        employeeName: 'Anjali Sharma',
        isRead: false,
        createdAt: nowIst.subtract(const Duration(days: 1, hours: 2)),
      ),
      AppNotification(
        id: 'notif_older_1',
        type: 'eod',
        eventType: 'eod_submit',
        title: 'EOD Report: Rahul Verma',
        description: 'Daily progress report filed',
        time: '3d ago',
        employeeId: 'DDRV305',
        employeeName: 'Rahul Verma',
        isRead: true,
        createdAt: nowIst.subtract(const Duration(days: 3)),
      ),
      AppNotification(
        id: 'notif_older_2',
        type: 'login',
        eventType: 'login',
        title: 'Rohan Mehra Logged In',
        description: 'Logged in to employee portal',
        time: '4d ago',
        employeeId: 'DDRM002',
        employeeName: 'Rohan Mehra',
        isRead: false,
        createdAt: nowIst.subtract(const Duration(days: 4)),
      ),
    ];

    setUp(() {
      repo = NotificationRepository();
      repo.setTestingNotifications(
        notifications: sampleNotifications,
        isLoading: false,
      );
    });

    test('Initial counts match sample dataset', () {
      expect(repo.allNotifications.length, equals(5));
      expect(repo.todayCount, equals(2));
      expect(repo.yesterdayCount, equals(1));
      expect(repo.previousDatesCount, equals(2));
      expect(repo.unreadCount, equals(3));
    });

    test('Date grouping returns ordered map with Today, Yesterday, and Previous Dates', () {
      final grouped = repo.groupedByDate;
      expect(grouped.containsKey('Today'), isTrue);
      expect(grouped.containsKey('Yesterday'), isTrue);
      expect(grouped['Today']?.length, equals(2));
      expect(grouped['Yesterday']?.length, equals(1));
    });

    test('Date filter "Today" filters notifications to only today items', () {
      repo.setDateFilter('Today');
      expect(repo.notifications.length, equals(2));
      expect(repo.notifications.every((n) => n.isToday), isTrue);
    });

    test('Date filter "Yesterday" filters notifications to only yesterday items', () {
      repo.setDateFilter('Yesterday');
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.isYesterday, isTrue);
    });

    test('Category filter filters by activity type correctly', () {
      repo.setFilterType('attendance');
      expect(repo.notifications.length, equals(2)); // attendance and break items

      repo.setFilterType('leave');
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.type, equals('leave'));

      repo.setFilterType('eod');
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.type, equals('eod'));

      repo.setFilterType('login');
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.type, equals('login'));
    });

    test('Unread filter filters by unread status', () {
      repo.setOnlyUnread(true);
      expect(repo.notifications.length, equals(3));
      expect(repo.notifications.every((n) => !n.isRead), isTrue);
    });

    test('Search filter matches employee name or title', () {
      repo.setSearchQuery('Anjali');
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.cleanEmployeeName, equals('Anjali Sharma'));

      repo.setSearchQuery('Vikas');
      expect(repo.notifications.length, equals(2));

      repo.setSearchQuery('non_existent');
      expect(repo.notifications.isEmpty, isTrue);
    });

    test('Marking as read updates read state in memory without deleting notifications', () {
      repo.markAsRead('notif_today_1');
      final notif = repo.allNotifications.firstWhere((n) => n.id == 'notif_today_1');
      expect(notif.isRead, isTrue);
      expect(repo.allNotifications.length, equals(5)); // No data loss
    });
  });

  group('Excluded Employees Filtering Tests (DDRP145 & DDUS111)', () {
    test('Notifications directly targeting DDRP145 or DDUS111 are excluded', () {
      final notif1 = AppNotification(
        id: 'n_1',
        type: 'login',
        title: 'User Logged In',
        description: 'Logged in',
        time: 'Just now',
        employeeId: 'DDRP145',
        isRead: false,
      );

      final notif2 = AppNotification(
        id: 'n_2',
        type: 'logout',
        title: 'User Logged Out',
        description: 'Logged out',
        time: 'Just now',
        employeeId: 'ddus111', // case-insensitive
        isRead: false,
      );

      final notif3 = AppNotification(
        id: 'n_3',
        type: 'attendance',
        title: 'Checked In',
        description: 'Check in at 10:00 AM',
        time: 'Just now',
        userId: 'DDUS111',
        isRead: false,
      );

      final notif4 = AppNotification(
        id: 'login_DDRP145_1728888888',
        type: 'login',
        title: 'Employee Logged In',
        description: 'Logged in',
        time: 'Just now',
        isRead: false,
      );

      final notif5 = AppNotification(
        id: 'n_5',
        type: 'attendance',
        title: 'DDRP145 Checked In',
        description: 'Checked in for today',
        time: 'Just now',
        isRead: false,
      );

      final notif6 = AppNotification(
        id: 'n_6',
        type: 'leave',
        title: 'Leave Submitted',
        description: 'Employee DDUS111 requested leave',
        time: 'Just now',
        isRead: false,
      );

      final notif7 = AppNotification(
        id: 'n_7',
        type: 'task',
        title: 'Task Update',
        description: 'Task updated',
        time: 'Just now',
        isRead: false,
        metadata: {'empId': 'DDRP145'},
      );

      final validNotif = AppNotification(
        id: 'n_valid',
        type: 'login',
        title: 'Vikas Patel Logged In',
        description: 'Vikas Patel (DDVP203) logged in',
        time: 'Just now',
        employeeId: 'DDVP203',
        isRead: false,
      );

      expect(notif1.isExcluded, isTrue);
      expect(notif2.isExcluded, isTrue);
      expect(notif3.isExcluded, isTrue);
      expect(notif4.isExcluded, isTrue);
      expect(notif5.isExcluded, isTrue);
      expect(notif6.isExcluded, isTrue);
      expect(notif7.isExcluded, isTrue);
      expect(validNotif.isExcluded, isFalse);
    });

    test('Repository completely filters out excluded employees from UI and badge counts', () {
      final repo = NotificationRepository();
      final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

      final testList = [
        AppNotification(
          id: 'valid_login_1',
          type: 'login',
          eventType: 'login',
          title: 'Aarav Patel Logged In',
          description: 'Aarav Patel logged in',
          time: '1m ago',
          employeeId: 'DDAP101',
          isRead: false,
          createdAt: now,
        ),
        AppNotification(
          id: 'excluded_1',
          type: 'login',
          eventType: 'login',
          title: 'Excluded User Logged In',
          description: 'DDRP145 logged in',
          time: '2m ago',
          employeeId: 'DDRP145',
          isRead: false,
          createdAt: now,
        ),
        AppNotification(
          id: 'excluded_2',
          type: 'logout',
          eventType: 'logout',
          title: 'DDUS111 Logged Out',
          description: 'Employee logged out',
          time: '3m ago',
          employeeId: 'DDUS111',
          isRead: false,
          createdAt: now,
        ),
      ];

      repo.setTestingNotifications(
        notifications: testList,
        isLoading: false,
      );

      // Excluded notifications are excluded from unread count (badge)
      expect(repo.unreadCount, equals(1));
      expect(repo.loginLogoutCount, equals(1));
      expect(repo.todayCount, equals(1));

      // Excluded notifications never appear in filtered list
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.id, equals('valid_login_1'));
    });
  });

  group('Active Employee Filtering Tests (NotificationRepository.isUserDocActive)', () {
    test('Valid active employee returns true', () {
      final activeUser = {
        'role': 'employee',
        'status': 'Active',
        'isActive': true,
        'disabled': false,
      };
      expect(NotificationRepository.isUserDocActive(activeUser), isTrue);
    });

    test('Admin accounts are excluded from employee activity tracking', () {
      final adminUser1 = {'role': 'admin', 'status': 'Active'};
      final adminUser2 = {'role': 'super_admin', 'status': 'Active'};
      final adminUser3 = {'role': 'administrator', 'status': 'Active'};

      expect(NotificationRepository.isUserDocActive(adminUser1), isFalse);
      expect(NotificationRepository.isUserDocActive(adminUser2), isFalse);
      expect(NotificationRepository.isUserDocActive(adminUser3), isFalse);
    });

    test('Disabled or deactivated accounts return false', () {
      expect(NotificationRepository.isUserDocActive({'disabled': true, 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'isActive': false, 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'deactivated': true, 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'isDeactivated': true, 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'isDeleted': true, 'role': 'employee'}), isFalse);
    });

    test('Inactive or suspended status strings return false', () {
      expect(NotificationRepository.isUserDocActive({'status': 'Inactive', 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'status': 'disabled', 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'status': 'suspended', 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'status': 'deactivated', 'role': 'employee'}), isFalse);
      expect(NotificationRepository.isUserDocActive({'status': 'blocked', 'role': 'employee'}), isFalse);
    });
  });

  group('Login and Logout Event Processing Tests', () {
    test('Login and logout notifications are categorized properly and update badge in real time', () {
      final repo = NotificationRepository();
      final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

      final loginNotif = AppNotification(
        id: 'login_uid1_123',
        type: 'login',
        eventType: 'login',
        title: 'Kavita Nair Logged In',
        description: 'Kavita Nair (DDKN108) logged in to the employee portal at 10:15 AM.',
        time: 'Just now',
        employeeId: 'DDKN108',
        employeeName: 'Kavita Nair',
        isRead: false,
        createdAt: now,
      );

      final logoutNotif = AppNotification(
        id: 'logout_uid1_456',
        type: 'logout',
        eventType: 'logout',
        title: 'Kavita Nair Logged Out',
        description: 'Kavita Nair (DDKN108) logged out from the employee portal at 07:00 PM.',
        time: 'Just now',
        employeeId: 'DDKN108',
        employeeName: 'Kavita Nair',
        isRead: false,
        createdAt: now,
      );

      repo.setTestingNotifications(
        notifications: [loginNotif, logoutNotif],
        isLoading: false,
      );

      expect(repo.loginLogoutCount, equals(2));
      expect(repo.unreadCount, equals(2));

      repo.setFilterType('login');
      expect(repo.notifications.length, equals(2));
      expect(repo.notifications.any((n) => n.eventType == 'login'), isTrue);
      expect(repo.notifications.any((n) => n.eventType == 'logout'), isTrue);

      // Real-time read update
      repo.markAsRead('login_uid1_123');
      expect(repo.unreadCount, equals(1)); // Unread badge decrements immediately
      expect(repo.loginLogoutCount, equals(2)); // Total count unchanged
    });
  });

  group('Leave Request Notification Transition & Historical Suppression Tests', () {
    test('Pending -> Approved transition generates "approved" notification', () {
      final transition = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'pending',
        currentStatus: 'approved',
        isInitialLoad: false,
      );
      expect(transition, equals('approved'));

      // Case-insensitive validation
      final transitionUpper = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'Pending',
        currentStatus: 'Approved',
        isInitialLoad: false,
      );
      expect(transitionUpper, equals('approved'));
    });

    test('Pending -> Rejected transition generates "rejected" notification', () {
      final transition = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'pending',
        currentStatus: 'rejected',
        isInitialLoad: false,
      );
      expect(transition, equals('rejected'));

      // Case-insensitive validation
      final transitionUpper = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'Pending',
        currentStatus: 'Rejected',
        isInitialLoad: false,
      );
      expect(transitionUpper, equals('rejected'));
    });

    test('Initial load and refresh suppress historical records without notifications', () {
      // Historical approved doc during initial load
      final initApproved = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: null,
        currentStatus: 'approved',
        isInitialLoad: true,
      );
      expect(initApproved, isNull);

      // Historical pending doc during initial load
      final initPending = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: null,
        currentStatus: 'pending',
        isInitialLoad: true,
      );
      expect(initPending, isNull);

      // Verify repository initial flag and refresh behavior
      final repo = NotificationRepository();
      expect(repo.isInitialLeaveLoad, isTrue);

      // Simulate load completed and status cached
      repo.setInitialLeaveLoadForTesting(false);
      repo.setPreviousLeaveStatusForTesting('leave_1', 'pending');
      expect(repo.isInitialLeaveLoad, isFalse);
      expect(repo.previousLeaveStatuses['leave_1'], equals('pending'));

      // On manual refresh(), initial load flag is reset and previous statuses cleared
      repo.refresh();
      expect(repo.isInitialLeaveLoad, isTrue);
      expect(repo.previousLeaveStatuses, isEmpty);
    });

    test('Unrelated document updates generate zero notifications', () {
      // Approved doc updated for remarks, notes, or timestamps
      final approvedUnrelated = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'approved',
        currentStatus: 'approved',
        isInitialLoad: false,
      );
      expect(approvedUnrelated, isNull);

      // Pending doc updated for reason, notes, or dates
      final pendingUnrelated = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'pending',
        currentStatus: 'pending',
        isInitialLoad: false,
      );
      expect(pendingUnrelated, isNull);

      // Rejected doc updated for admin notes
      final rejectedUnrelated = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: 'rejected',
        currentStatus: 'rejected',
        isInitialLoad: false,
      );
      expect(rejectedUnrelated, isNull);
    });

    test('Direct creation with Approved or Rejected status does not emit false alerts', () {
      // Historical document imported or created directly as approved
      final directApproved = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: null,
        currentStatus: 'approved',
        isInitialLoad: false,
      );
      expect(directApproved, isNull);

      // Historical document imported or created directly as rejected
      final directRejected = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: null,
        currentStatus: 'rejected',
        isInitialLoad: false,
      );
      expect(directRejected, isNull);
    });

    test('New leave request submitted with Pending status generates "new_request" notification', () {
      final newPending = NotificationRepository.evaluateLeaveStatusTransition(
        prevStatus: null,
        currentStatus: 'pending',
        isInitialLoad: false,
      );
      expect(newPending, equals('new_request'));
      expect(newPending, isNot(equals('approved')));
    });

    test('Actual approval for Rajesh Patankar or other non-excluded employee is NOT hidden in the UI', () {
      final repo = NotificationRepository();
      final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

      final legitimateApprovalNotif = AppNotification(
        id: 'leave_status_req99_approved',
        type: 'leave',
        eventType: 'leave_approved',
        title: 'Leave Approved: Rajesh Patankar',
        description: 'Rajesh Patankar\'s Sick Leave request was approved.',
        time: 'Just now',
        employeeId: 'DDRP999', // Valid non-excluded employee ID
        employeeName: 'Rajesh Patankar',
        isRead: false,
        createdAt: now,
      );  

      expect(legitimateApprovalNotif.isExcluded, isFalse);

      repo.setTestingNotifications(
        notifications: [legitimateApprovalNotif],
        isLoading: false,
      );

      // Appears in repository notifications and increments leave and unread badges
      expect(repo.notifications.length, equals(1));
      expect(repo.unreadCount, equals(1));
      expect(repo.leaveCount, equals(1));
      expect(repo.notifications.first.title, equals('Leave Approved: Rajesh Patankar'));

      // Notifications targeting excluded IDs (e.g. DDRP145) remain properly excluded
      final excludedIdNotif = AppNotification(
        id: 'leave_status_req145_approved',
        type: 'leave',
        eventType: 'leave_approved',
        title: 'Leave Approved: DDRP145',
        description: 'Leave approved',
        time: 'Just now',
        employeeId: 'DDRP145',
        isRead: false,
        createdAt: now,
      );
      expect(excludedIdNotif.isExcluded, isTrue);
    });

    test('Deterministic document IDs prevent duplicate notifications between client and backend', () {
      const requestId = 'req_abc_123';
      const approvedDocId = 'leave_status_${requestId}_approved';
      const rejectedDocId = 'leave_status_${requestId}_rejected';
      const requestDocId = 'leave_req_$requestId';

      expect(approvedDocId, equals('leave_status_req_abc_123_approved'));
      expect(rejectedDocId, equals('leave_status_req_abc_123_rejected'));
      expect(requestDocId, equals('leave_req_req_abc_123'));
    });
  });

  group('Bottom Navigation Bar Visibility Tests', () {
    bool shouldShowBottomNav({required bool isMobile, required int selectedIndex}) {
      return isMobile && selectedIndex != 7;
    }

    test('Bottom Navigation Bar is hidden completely on Notifications page (index 7)', () {
      expect(shouldShowBottomNav(isMobile: true, selectedIndex: 7), isFalse);
    });

    test('Bottom Navigation Bar remains visible on all other mobile screens', () {
      final otherScreens = [0, 1, 2, 3, 4, 5, 6, 8, 9];
      for (final idx in otherScreens) {
        expect(
          shouldShowBottomNav(isMobile: true, selectedIndex: idx),
          isTrue,
          reason: 'Screen index $idx should display bottom navigation bar on mobile',
        );
      }
    });

    test('Bottom Navigation Bar is not displayed on Desktop or Tablet regardless of screen', () {
      for (int i = 0; i <= 9; i++) {
        expect(shouldShowBottomNav(isMobile: false, selectedIndex: i), isFalse);
      }
    });
  });

  group('Dashboard Recent Activity Synchronization & Display Tests', () {
    late NotificationRepository repo;
    final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

    // Helper to generate 24 notifications with varied categories, dates, and read statuses
    List<AppNotification> generate24Notifications() {
      return [
        // 1-4: Login and Logout
        AppNotification(
          id: 'notif_1',
          type: 'login',
          eventType: 'login',
          title: 'Vikas Patel Logged In',
          description: 'Logged into mobile app',
          time: '5m ago',
          employeeId: 'DDVP203',
          employeeName: 'Vikas Patel',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(minutes: 5)),
        ),
        AppNotification(
          id: 'notif_2',
          type: 'logout',
          eventType: 'logout',
          title: 'Priya Rao Logged Out',
          description: 'Logged out of mobile app',
          time: '15m ago',
          employeeId: 'DDPR204',
          employeeName: 'Priya Rao',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(minutes: 15)),
        ),
        AppNotification(
          id: 'notif_3',
          type: 'login',
          eventType: 'login',
          title: 'Amit Kumar Logged In',
          description: 'Logged into web panel',
          time: '30m ago',
          employeeId: 'DDAK101',
          employeeName: 'Amit Kumar',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(minutes: 30)),
        ),
        AppNotification(
          id: 'notif_4',
          type: 'logout',
          eventType: 'logout',
          title: 'Sneha Gupta Logged Out',
          description: 'Session ended',
          time: '45m ago',
          employeeId: 'DDSG102',
          employeeName: 'Sneha Gupta',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(minutes: 45)),
        ),

        // 5-8: Attendance Check-in & Check-out
        AppNotification(
          id: 'notif_5',
          type: 'attendance',
          eventType: 'check_in',
          title: 'Vikas Patel Checked In',
          description: 'Checked in on time at 10:00 AM',
          time: '1h ago',
          employeeId: 'DDVP203',
          employeeName: 'Vikas Patel',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(hours: 1)),
        ),
        AppNotification(
          id: 'notif_6',
          type: 'attendance',
          eventType: 'check_out',
          title: 'Priya Rao Checked Out',
          description: 'Checked out at 07:00 PM',
          time: '2h ago',
          employeeId: 'DDPR204',
          employeeName: 'Priya Rao',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(hours: 2)),
        ),
        AppNotification(
          id: 'notif_7',
          type: 'attendance',
          eventType: 'check_in',
          title: 'Amit Kumar Checked In',
          description: 'Checked in at 09:30 AM',
          time: '3h ago',
          employeeId: 'DDAK101',
          employeeName: 'Amit Kumar',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(hours: 3)),
        ),
        AppNotification(
          id: 'notif_8',
          type: 'attendance',
          eventType: 'check_out',
          title: 'Sneha Gupta Checked Out',
          description: 'Checked out at 06:45 PM',
          time: '4h ago',
          employeeId: 'DDSG102',
          employeeName: 'Sneha Gupta',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(hours: 4)),
        ),

        // 9-10: Breaks
        AppNotification(
          id: 'notif_9',
          type: 'break',
          eventType: 'break_start',
          title: 'Vikas Patel Started Break',
          description: 'Lunch break started',
          time: '5h ago',
          employeeId: 'DDVP203',
          employeeName: 'Vikas Patel',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(hours: 5)),
        ),
        AppNotification(
          id: 'notif_10',
          type: 'break',
          eventType: 'break_end',
          title: 'Vikas Patel Resumed Work',
          description: 'Break ended after 30m',
          time: '6h ago',
          employeeId: 'DDVP203',
          employeeName: 'Vikas Patel',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(hours: 6)),
        ),

        // 11-14: Leave Requests & Approvals/Rejections (spanning Yesterday)
        AppNotification(
          id: 'notif_11',
          type: 'leave',
          eventType: 'leave_request',
          title: 'New Leave Request: Anjali Sharma',
          description: 'Sick leave requested for tomorrow',
          time: '1d ago',
          employeeId: 'DDAS104',
          employeeName: 'Anjali Sharma',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(days: 1, hours: 1)),
        ),
        AppNotification(
          id: 'notif_12',
          type: 'leave',
          eventType: 'leave_approved',
          title: 'Leave Approved: Anjali Sharma',
          description: 'Admin approved sick leave',
          time: '1d ago',
          employeeId: 'DDAS104',
          employeeName: 'Anjali Sharma',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 1, hours: 2)),
        ),
        AppNotification(
          id: 'notif_13',
          type: 'leave',
          eventType: 'leave_rejected',
          title: 'Leave Rejected: Rahul Verma',
          description: 'Casual leave rejected due to project deadline',
          time: '1d ago',
          employeeId: 'DDRV305',
          employeeName: 'Rahul Verma',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 1, hours: 3)),
        ),
        AppNotification(
          id: 'notif_14',
          type: 'leave',
          eventType: 'leave_request',
          title: 'New Leave Request: Sneha Gupta',
          description: 'Earned leave requested',
          time: '1d ago',
          employeeId: 'DDSG102',
          employeeName: 'Sneha Gupta',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 1, hours: 4)),
        ),

        // 15-18: Tasks (spanning Earlier Dates)
        AppNotification(
          id: 'notif_15',
          type: 'task',
          eventType: 'task_assigned',
          title: 'Task Assigned: Design Mockups',
          description: 'Assigned to Rohit Kumar',
          time: '2d ago',
          employeeId: 'DDRK106',
          employeeName: 'Rohit Kumar',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(days: 2, hours: 1)),
        ),
        AppNotification(
          id: 'notif_16',
          type: 'task',
          eventType: 'task_completed',
          title: 'Task Completed: Design Mockups',
          description: 'Rohit Kumar marked task completed',
          time: '2d ago',
          employeeId: 'DDRK106',
          employeeName: 'Rohit Kumar',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 2, hours: 2)),
        ),
        AppNotification(
          id: 'notif_17',
          type: 'task',
          eventType: 'task_assigned',
          title: 'Task Assigned: API Integration',
          description: 'Assigned to Pooja Patel',
          time: '2d ago',
          employeeId: 'DDPP107',
          employeeName: 'Pooja Patel',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 2, hours: 3)),
        ),
        AppNotification(
          id: 'notif_18',
          type: 'task',
          eventType: 'task_completed',
          title: 'Task Completed: API Integration',
          description: 'Pooja Patel completed integration',
          time: '2d ago',
          employeeId: 'DDPP107',
          employeeName: 'Pooja Patel',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 2, hours: 4)),
        ),

        // 19-21: EOD Reports
        AppNotification(
          id: 'notif_19',
          type: 'eod',
          eventType: 'eod_submit',
          title: 'EOD Report: Rahul Verma',
          description: 'Submitted daily report with 4 tasks completed',
          time: '3d ago',
          employeeId: 'DDRV305',
          employeeName: 'Rahul Verma',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(days: 3, hours: 1)),
        ),
        AppNotification(
          id: 'notif_20',
          type: 'eod',
          eventType: 'eod_submit',
          title: 'EOD Report: Priya Rao',
          description: 'Submitted daily report',
          time: '3d ago',
          employeeId: 'DDPR204',
          employeeName: 'Priya Rao',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 3, hours: 2)),
        ),
        AppNotification(
          id: 'notif_21',
          type: 'eod',
          eventType: 'eod_submit',
          title: 'EOD Report: Amit Kumar',
          description: 'Daily progress filed',
          time: '3d ago',
          employeeId: 'DDAK101',
          employeeName: 'Amit Kumar',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 3, hours: 3)),
        ),

        // 22-24: Profile Updates
        AppNotification(
          id: 'notif_22',
          type: 'profile',
          eventType: 'profile_update',
          title: 'Anjali Sharma Updated Profile',
          description: 'Phone number and address updated',
          time: '4d ago',
          employeeId: 'DDAS104',
          employeeName: 'Anjali Sharma',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(days: 4, hours: 1)),
        ),
        AppNotification(
          id: 'notif_23',
          type: 'profile',
          eventType: 'profile_update',
          title: 'Vikas Patel Updated Profile',
          description: 'Emergency contact updated',
          time: '4d ago',
          employeeId: 'DDVP203',
          employeeName: 'Vikas Patel',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 4, hours: 2)),
        ),
        AppNotification(
          id: 'notif_24',
          type: 'profile',
          eventType: 'profile_update',
          title: 'Rohit Kumar Updated Profile',
          description: 'Profile photo updated',
          time: '4d ago',
          employeeId: 'DDRK106',
          employeeName: 'Rohit Kumar',
          isRead: true,
          createdAt: nowIst.subtract(const Duration(days: 4, hours: 3)),
        ),
      ];
    }

    setUp(() {
      repo = NotificationRepository();
      repo.setTestingNotifications(
        notifications: generate24Notifications(),
        isLoading: false,
      );
    });

    test('All 24 notifications are present in NotificationRepository.validNotifications', () {
      expect(repo.validNotifications.length, equals(24));
    });

    testWidgets('Dashboard Recent Activity displays only activities from today in IST, excluding previous days', (tester) async {
      tester.view.physicalSize = const Size(1200, 5000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecentActivityCard(
                notificationRepo: repo,
                notifications: repo.validNotifications,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify header count badge shows "10 today" and live status
      expect(find.text('10 today'), findsOneWidget);
      expect(find.text('Live (Today)'), findsOneWidget);

      // 2. Verify today's activities are displayed
      expect(find.text('Vikas Patel Logged In'), findsOneWidget);
      expect(find.text('Priya Rao Logged Out'), findsOneWidget);
      expect(find.text('Amit Kumar Logged In'), findsOneWidget);
      expect(find.text('Sneha Gupta Logged Out'), findsOneWidget);
      expect(find.text('Vikas Patel Checked In'), findsOneWidget);
      expect(find.text('Priya Rao Checked Out'), findsOneWidget);
      expect(find.text('Amit Kumar Checked In'), findsOneWidget);
      expect(find.text('Sneha Gupta Checked Out'), findsOneWidget);
      expect(find.text('Vikas Patel Started Break'), findsOneWidget);
      expect(find.text('Vikas Patel Resumed Work'), findsOneWidget);

      // 3. Verify previous days activities (yesterday, 2d ago, 3d ago, 4d ago) are strictly excluded
      expect(find.text('New Leave Request: Anjali Sharma'), findsNothing);
      expect(find.text('Leave Approved: Anjali Sharma'), findsNothing);
      expect(find.text('Leave Rejected: Rahul Verma'), findsNothing);
      expect(find.text('Task Assigned: Design Mockups'), findsNothing);
      expect(find.text('Task Completed: Design Mockups'), findsNothing);
      expect(find.text('EOD Report: Rahul Verma'), findsNothing);
      expect(find.text('Anjali Sharma Updated Profile'), findsNothing);
      expect(find.text('Rohit Kumar Updated Profile'), findsNothing);
    });

    testWidgets('Excluded employees DDRP145 and DDUS111 are excluded from Recent Activity', (tester) async {
      final notifsWithExcluded = [
        ...generate24Notifications(),
        AppNotification(
          id: 'excluded_1',
          type: 'attendance',
          eventType: 'check_in',
          title: 'Rajesh Patankar Checked In',
          description: 'DDRP145 checked in',
          time: 'Just now',
          employeeId: 'DDRP145',
          employeeName: 'Rajesh Patankar',
          isRead: false,
          createdAt: nowIst,
        ),
        AppNotification(
          id: 'excluded_2',
          type: 'login',
          eventType: 'login',
          title: 'DDUS111 Logged In',
          description: 'Login event for DDUS111',
          time: 'Just now',
          employeeId: 'DDUS111',
          employeeName: 'DDUS111 User',
          isRead: false,
          createdAt: nowIst,
        ),
      ];

      tester.view.physicalSize = const Size(1200, 5000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      repo.setTestingNotifications(notifications: notifsWithExcluded, isLoading: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecentActivityCard(
                notificationRepo: repo,
                notifications: repo.validNotifications,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Total count badge should still be 10 today (excluding the 2 excluded items)
      expect(find.text('10 today'), findsOneWidget);
      expect(find.text('Rajesh Patankar Checked In'), findsNothing);
      expect(find.text('DDUS111 Logged In'), findsNothing);
    });

    testWidgets('Real-time synchronization: Adding a new today notification updates Recent Activity live', (tester) async {
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: repo,
                builder: (context, _) => RecentActivityCard(
                  notificationRepo: repo,
                  notifications: repo.validNotifications,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('10 today'), findsOneWidget);

      // Now simulate an 11th notification from today arriving in real time
      final newTodayNotif = AppNotification(
        id: 'notif_live_11',
        type: 'attendance',
        eventType: 'check_in',
        title: 'Kavita Singh Checked In',
        description: 'Checked in at 10:45 AM',
        time: 'Just now',
        employeeId: 'DDKS108',
        employeeName: 'Kavita Singh',
        isRead: false,
        createdAt: nowIst,
      );

      final updatedList = [newTodayNotif, ...generate24Notifications()];
      repo.setTestingNotifications(notifications: updatedList, isLoading: false);

      await tester.pumpAndSettle();

      // Verify header updates to 11 today and new activity is rendered
      expect(find.text('11 today'), findsOneWidget);
      expect(find.text('Kavita Singh Checked In'), findsOneWidget);
    });

    testWidgets('Multiple activities for same user today (e.g. 10 profile updates) are all displayed separately without merging', (tester) async {
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Generate 10 distinct profile updates performed today by the same user
      final tenProfileUpdates = List.generate(10, (index) {
        final updateNum = index + 1;
        return AppNotification(
          id: 'profile_update_vikas_$updateNum',
          type: 'profile',
          eventType: 'profile_update',
          title: 'Vikas Patel updated profile',
          description: 'Profile change #$updateNum saved',
          time: '${updateNum}m ago',
          employeeId: 'DDVP203',
          employeeName: 'Vikas Patel',
          isRead: false,
          createdAt: nowIst.subtract(Duration(minutes: updateNum * 2)),
        );
      });

      repo.setTestingNotifications(notifications: tenProfileUpdates, isLoading: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecentActivityCard(
                notificationRepo: repo,
                notifications: repo.validNotifications,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header should display "10 today"
      expect(find.text('10 today'), findsOneWidget);

      // All 10 distinct profile updates should be rendered separately
      for (int i = 1; i <= 10; i++) {
        expect(find.text('Profile change #$i saved'), findsOneWidget,
            reason: 'Profile update #$i should appear separately without deduplication');
      }
    });

    testWidgets('Activities from all users (employees and admins) are displayed in Recent Activity', (tester) async {
      tester.view.physicalSize = const Size(1200, 5000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final allUserNotifs = [
        AppNotification(
          id: 'admin_update_1',
          type: 'profile',
          eventType: 'profile_update',
          title: 'Profile Updated',
          description: 'Admin updated their profile details',
          time: '1m ago',
          employeeId: 'ADMIN01',
          employeeName: 'Super Admin',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(minutes: 1)),
          metadata: {'role': 'admin'},
        ),
        AppNotification(
          id: 'emp_update_1',
          type: 'profile',
          eventType: 'profile_update',
          title: 'Profile Updated',
          description: 'Employee updated contact info',
          time: '3m ago',
          employeeId: 'DDEMP01',
          employeeName: 'Regular Employee',
          isRead: false,
          createdAt: nowIst.subtract(const Duration(minutes: 3)),
          metadata: {'role': 'employee'},
        ),
      ];

      repo.setTestingNotifications(notifications: allUserNotifs, isLoading: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecentActivityCard(
                notificationRepo: repo,
                notifications: repo.validNotifications,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 today'), findsOneWidget);
      expect(find.text('Super Admin updated profile'), findsOneWidget);
      expect(find.text('Regular Employee updated profile'), findsOneWidget);
    });

    testWidgets('Tapping an unread activity item marks it as read and invokes navigation callback', (tester) async {
      int? navigatedIndex;

      tester.view.physicalSize = const Size(1200, 5000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      repo.setTestingNotifications(notifications: generate24Notifications(), isLoading: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: repo,
                builder: (context, _) => RecentActivityCard(
                  notificationRepo: repo,
                  notifications: repo.validNotifications,
                  onNavigateToSection: (sec) {
                    navigatedIndex = sec;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // notif_1 ('Vikas Patel Logged In') is initially unread (isRead: false)
      expect(repo.validNotifications.firstWhere((n) => n.id == 'notif_1').isRead, isFalse);

      // Tap on the item
      await tester.tap(find.text('Vikas Patel Logged In'));
      await tester.pumpAndSettle();

      // Verify markAsRead was executed
      expect(repo.validNotifications.firstWhere((n) => n.id == 'notif_1').isRead, isTrue);

      // Verify navigated to section 1 (Employees for login/logout)
      expect(navigatedIndex, equals(1));
    });

    testWidgets('Activities are strictly sorted by timestamp in descending order', (tester) async {
      tester.view.physicalSize = const Size(1200, 5000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Pass notifications in shuffled / out-of-order sequence
      final shuffled = generate24Notifications().reversed.toList();
      repo.setTestingNotifications(notifications: shuffled, isLoading: false);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecentActivityCard(
                notificationRepo: repo,
                notifications: repo.validNotifications,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find text widgets of today's items and check their vertical positions
      // notif_1 is 5m ago (newest), notif_10 is 6h ago (older)
      final firstItemPos = tester.getTopLeft(find.text('Vikas Patel Logged In')).dy;
      final olderItemPos = tester.getTopLeft(find.text('Vikas Patel Resumed Work')).dy;

      // Newer item must be above older item
      expect(firstItemPos, lessThan(olderItemPos));
    });
  });
}


