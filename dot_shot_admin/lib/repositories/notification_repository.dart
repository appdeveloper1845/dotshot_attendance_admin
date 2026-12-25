import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import '../core/services/notification_service.dart';
import '../models/app_notification.dart';

class NotificationRepository extends ChangeNotifier {
  final FirebaseFirestore? _firestore;
  final AdminNotificationService _notificationService;

  StreamSubscription? _adminNotificationsSubscription;
  StreamSubscription? _attendanceSubscription;
  StreamSubscription? _leaveSubscription;
  StreamSubscription? _eodSubscription;
  StreamSubscription? _tasksSubscription;
  StreamSubscription? _usersSubscription;

  List<AppNotification> _notifications = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Filter States
  String _filterType = 'All'; // 'All', 'Unread', 'attendance', 'login', 'leave', 'eod', 'task', 'profile', 'system'
  String _dateFilter = 'All'; // 'All', 'Today', 'Yesterday', 'Previous Dates', 'Custom'
  DateTime? _selectedCustomDate;
  bool _onlyUnread = false;
  String _searchQuery = '';
  int _limit = 100;

  // Runtime deduplication caches
  final Set<String> _processedEvents = {};
  final Set<String> _initialLoadedDocIds = {};
  final Set<String> _syncedEventKeys = {};
  bool _isInitialSyncComplete = false;

  // Leave request tracking to prevent false automatic Leave Approved notifications
  final Map<String, String> _previousLeaveStatuses = {};
  bool _isInitialLeaveLoad = true;

  // Session start time to ignore stale background alerts
  final DateTime _sessionStartTime = DateTime.now();

  // Employee name and photo mappings
  Map<String, String> _employeeNameMap = {};
  Map<String, String?> _employeePhotoMap = {};

  NotificationRepository({
    FirebaseFirestore? firestore,
    AdminNotificationService? notificationService,
  })  : _firestore =
            firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
        _notificationService =
            notificationService ?? AdminNotificationService() {
    if (Firebase.apps.isEmpty || _firestore == null) {
      _isLoading = false;
    } else {
      _initStream();
      _initEventSync();
    }
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get filterType => _filterType;
  String get dateFilter => _dateFilter;
  DateTime? get selectedCustomDate => _selectedCustomDate;
  bool get onlyUnread => _onlyUnread;
  String get searchQuery => _searchQuery;
  int get limit => _limit;
  bool get canLoadMore => _notifications.length >= _limit;

  List<AppNotification> get allNotifications => List.unmodifiable(_notifications);

  /// All active/valid notifications excluding filtered employee IDs (DDRP145, DDUS111)
  List<AppNotification> get validNotifications =>
      List.unmodifiable(_notifications.where((n) => !n.isExcluded).toList());

  /// Current DateTime in IST (Indian Standard Time, UTC+5:30)
  static DateTime get _nowIst =>
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  /// Today's YYYY-MM-DD in IST
  static String get todayIstKey =>
      DateFormat('yyyy-MM-dd').format(_nowIst);

  /// Yesterday's YYYY-MM-DD in IST
  static String get yesterdayIstKey =>
      DateFormat('yyyy-MM-dd').format(_nowIst.subtract(const Duration(days: 1)));

  /// Checks whether a Firestore user document represents a valid active employee.
  /// Rejects administrative roles and accounts marked as inactive, disabled, deactivated, or suspended.
  static bool isUserDocActive(Map<String, dynamic> data) {
    // 1. Role check: reject admin accounts
    final role = (data['role'] ?? data['userRole'] ?? '').toString().toLowerCase().trim();
    if (role == 'admin' || role == 'super_admin' || role == 'administrator') {
      return false;
    }

    // 2. Boolean flags: reject disabled/deactivated
    if (data['disabled'] == true ||
        data['isActive'] == false ||
        data['deactivated'] == true ||
        data['isDeactivated'] == true ||
        data['isDeleted'] == true) {
      return false;
    }

    // 3. String status: reject inactive, disabled, suspended
    final status = (data['status'] ?? data['userStatus'] ?? 'Active').toString().toLowerCase().trim();
    if (status == 'inactive' ||
        status == 'disabled' ||
        status == 'deactivated' ||
        status == 'suspended' ||
        status == 'blocked') {
      return false;
    }

    return true;
  }

  // Date-wise counts (excluding DDRP145 and DDUS111)
  int get todayCount => _notifications.where((n) => n.isToday && !n.isExcluded).length;
  int get yesterdayCount => _notifications.where((n) => n.isYesterday && !n.isExcluded).length;
  int get previousDatesCount => _notifications.where((n) => !n.isToday && !n.isYesterday && !n.isExcluded).length;
  int get unreadTodayCount => _notifications.where((n) => n.isToday && !n.isRead && !n.isExcluded).length;

  // Category counts (excluding DDRP145 and DDUS111)
  int get unreadCount => _notifications.where((n) => !n.isRead && !n.isExcluded).length;

  int get attendanceCount => _notifications
      .where((n) =>
          !n.isExcluded &&
          (n.type == 'attendance' ||
           n.type == 'break' ||
           n.type.contains('attend') ||
           n.type.contains('check')))
      .length;

  int get loginLogoutCount => _notifications
      .where((n) =>
          !n.isExcluded &&
          (n.type == 'login' ||
           n.type == 'logout' ||
           n.type.contains('login') ||
           n.type.contains('logout')))
      .length;

  int get leaveCount => _notifications
      .where((n) => !n.isExcluded && (n.type == 'leave' || n.type.contains('leave')))
      .length;

  int get eodCount => _notifications
      .where((n) => !n.isExcluded && (n.type == 'eod' || n.type.contains('eod')))
      .length;

  int get taskCount => _notifications
      .where((n) => !n.isExcluded && (n.type == 'task' || n.type.contains('task')))
      .length;

  int get profileCount => _notifications
      .where((n) =>
          !n.isExcluded &&
          (n.type == 'profile' ||
           n.type == 'user' ||
           n.type.contains('profile') ||
           n.type.contains('user')))
      .length;

  int get systemCount => _notifications
      .where((n) => !n.isExcluded && (n.type == 'system' || n.type.contains('system')))
      .length;

  /// Returns filtered list based on dateFilter, filterType, onlyUnread, and searchQuery
  List<AppNotification> get notifications {
    var list = _notifications.where((n) => !n.isExcluded).toList();

    // 1. Date Filter
    if (_dateFilter == 'Today') {
      list = list.where((n) => n.isToday).toList();
    } else if (_dateFilter == 'Yesterday') {
      list = list.where((n) => n.isYesterday).toList();
    } else if (_dateFilter == 'Previous Dates') {
      list = list.where((n) => !n.isToday && !n.isYesterday).toList();
    } else if (_dateFilter == 'Custom' && _selectedCustomDate != null) {
      final customKey = DateFormat('yyyy-MM-dd').format(_selectedCustomDate!);
      list = list.where((n) => n.istDateKey == customKey).toList();
    }

    // 2. Category / Type Filter
    if (_filterType == 'Unread') {
      list = list.where((n) => !n.isRead).toList();
    } else if (_filterType != 'All') {
      final query = _filterType.toLowerCase();
      if (query == 'attendance') {
        list = list
            .where((n) =>
                n.type == 'attendance' ||
                n.type == 'break' ||
                n.type.contains('attend') ||
                n.type.contains('check'))
            .toList();
      } else if (query == 'login' || query == 'logout' || query.contains('login') || query.contains('logout')) {
        list = list
            .where((n) =>
                n.type == 'login' ||
                n.type == 'logout' ||
                n.type.contains('login') ||
                n.type.contains('logout'))
            .toList();
      } else if (query == 'leave' || query == 'leaves') {
        list = list
            .where((n) => n.type == 'leave' || n.type.contains('leave'))
            .toList();
      } else if (query == 'eod' || query == 'eod reports') {
        list = list
            .where((n) => n.type == 'eod' || n.type.contains('eod'))
            .toList();
      } else if (query == 'task' || query == 'tasks') {
        list = list
            .where((n) => n.type == 'task' || n.type.contains('task'))
            .toList();
      } else if (query == 'profile' || query == 'users' || query == 'profile & users') {
        list = list
            .where((n) =>
                n.type == 'profile' ||
                n.type == 'user' ||
                n.type.contains('profile') ||
                n.type.contains('user'))
            .toList();
      } else if (query == 'chat' || query == 'message' || query == 'messages') {
        list = list
            .where((n) => n.type == 'chat' || n.type.contains('message'))
            .toList();
      } else if (query == 'system') {
        list = list
            .where((n) => n.type == 'system' || n.type.contains('system'))
            .toList();
      } else {
        list = list
            .where((n) => n.type.toLowerCase().contains(query))
            .toList();
      }
    }

    // 3. Unread Only Filter
    if (_onlyUnread && _filterType != 'Unread') {
      list = list.where((n) => !n.isRead).toList();
    }

    // 4. Search Filter (by name, ID, title, message)
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((n) {
        final nameMatch = n.cleanEmployeeName.toLowerCase().contains(q);
        final idMatch = (n.employeeId ?? '').toLowerCase().contains(q);
        final titleMatch = n.title.toLowerCase().contains(q);
        final descMatch = n.description.toLowerCase().contains(q);
        final typeMatch = n.type.toLowerCase().contains(q);
        return nameMatch || idMatch || titleMatch || descMatch || typeMatch;
      }).toList();
    }

    return list;
  }

  /// Groups notifications date-wise: "Today", "Yesterday", and formatted previous dates (e.g. "12 Oct 2026")
  /// Preserves sorted order (latest first).
  Map<String, List<AppNotification>> get groupedByDate {
    final list = notifications;
    final Map<String, List<AppNotification>> grouped = {};

    for (final notif in list) {
      final label = notif.dateGroupLabel;
      grouped.putIfAbsent(label, () => []).add(notif);
    }

    // Sort groups so "Today" is first, "Yesterday" second, then descending dates
    final sortedKeys = grouped.keys.toList()..sort((a, b) {
      if (a == 'Today') return -1;
      if (b == 'Today') return 1;
      if (a == 'Yesterday') return -1;
      if (b == 'Yesterday') return 1;

      // Extract representative date from first item in group
      final aDate = grouped[a]?.first.istCreatedAt ?? DateTime(1970);
      final bDate = grouped[b]?.first.istCreatedAt ?? DateTime(1970);
      return bDate.compareTo(aDate);
    });

    final Map<String, List<AppNotification>> ordered = {};
    for (final k in sortedKeys) {
      ordered[k] = grouped[k]!;
    }
    return ordered;
  }

  void setFilterType(String type) {
    if (_filterType != type) {
      _filterType = type;
      notifyListeners();
    }
  }

  void setDateFilter(String filter) {
    if (_dateFilter != filter) {
      _dateFilter = filter;
      if (filter != 'Custom') {
        _selectedCustomDate = null;
      }
      notifyListeners();
    }
  }

  void setSelectedCustomDate(DateTime? date) {
    _selectedCustomDate = date;
    if (date != null) {
      _dateFilter = 'Custom';
    }
    notifyListeners();
  }

  void setOnlyUnread(bool value) {
    if (_onlyUnread != value) {
      _onlyUnread = value;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery != query) {
      _searchQuery = query;
      notifyListeners();
    }
  }

  /// Manually refresh the notifications stream and reset error state
  void refresh() {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    _syncedEventKeys.clear();
    _isInitialLeaveLoad = true;
    _previousLeaveStatuses.clear();
    _initStream();
    _initEventSync();
  }

  /// Increase query limit to load older notifications from Firestore
  void loadMore() {
    _limit += 50;
    _initStream();
  }

  /// Update employee cache for rich notification formatting
  void updateEmployeeInfo(Map<String, String> nameMap, Map<String, String?> photoMap) {
    _employeeNameMap = Map.from(nameMap);
    _employeePhotoMap = Map.from(photoMap);
    if (_notifications.isNotEmpty) {
      _notifications = _notifications.map((notif) {
        final photo = (notif.profileImageUrl != null && notif.profileImageUrl!.isNotEmpty)
            ? notif.profileImageUrl
            : (_employeePhotoMap[notif.employeeId] ??
                (notif.userId != null ? _employeePhotoMap[notif.userId] : null));
        final name = (notif.employeeName != null && notif.employeeName!.isNotEmpty)
            ? notif.employeeName
            : (_employeeNameMap[notif.employeeId] ??
                (notif.userId != null ? _employeeNameMap[notif.userId] : null));
        if (photo != notif.profileImageUrl || (name != null && name != notif.employeeName)) {
          return notif.copyWith(
            profileImageUrl: photo,
            employeeName: name ?? notif.employeeName,
          );
        }
        return notif;
      }).toList();
      notifyListeners();
    }
  }

  /// 1. Real-time permanent stream on `admin_notifications` collection
  void _initStream() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _adminNotificationsSubscription?.cancel();
    _adminNotificationsSubscription = fs
        .collection(AppConstants.colAdminNotifications)
        .orderBy('createdAt', descending: true)
        .limit(_limit)
        .snapshots()
        .listen(
      (snapshot) {
        final list = snapshot.docs
            .map((doc) {
              final notif = AppNotification.fromFirestore(doc);
              final photo = (notif.profileImageUrl != null && notif.profileImageUrl!.isNotEmpty)
                  ? notif.profileImageUrl
                  : (_employeePhotoMap[notif.employeeId] ??
                      (notif.userId != null ? _employeePhotoMap[notif.userId] : null));
              final name = (notif.employeeName != null && notif.employeeName!.isNotEmpty)
                  ? notif.employeeName
                  : (_employeeNameMap[notif.employeeId] ??
                      (notif.userId != null ? _employeeNameMap[notif.userId] : null));
              if (photo != notif.profileImageUrl || (name != null && name != notif.employeeName)) {
                return notif.copyWith(
                  profileImageUrl: photo,
                  employeeName: name ?? notif.employeeName,
                );
              }
              return notif;
            })
            .where((n) => !n.isExcluded)
            .toList();

        // Sort latest first in memory as secondary guarantee
        list.sort((a, b) {
          final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });

        // If this is initial snapshot load, mark existing documents as seen and do NOT re-alert
        if (!_isInitialSyncComplete) {
          for (final item in list) {
            _initialLoadedDocIds.add(item.id);
            _processedEvents.add(item.id);
          }
          _isInitialSyncComplete = true;
        } else {
          // Check for newly added documents to trigger real-time foreground popup & heads-up banner
          for (final change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.added) {
              final newDoc = change.doc;
              if (!_initialLoadedDocIds.contains(newDoc.id)) {
                _initialLoadedDocIds.add(newDoc.id);
                final appNotif = AppNotification.fromFirestore(newDoc);
                if (appNotif.isExcluded) continue;
                final isCreatedDuringSession = appNotif.createdAt == null ||
                    appNotif.createdAt!.isAfter(
                      _sessionStartTime.subtract(const Duration(minutes: 1)),
                    );
                if (!appNotif.isRead && isCreatedDuringSession) {
                  debugPrint(
                    '[ADMIN-NOTIFICATION] Live notification arrived: [${appNotif.type}/${appNotif.eventType}] "${appNotif.title}"',
                  );
                  _notificationService.notifyNewAdminEvent(appNotif);
                }
              }
            }
          }
        }

        _notifications = list;
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (err) {
        debugPrint('[ADMIN-NOTIFICATION] Stream error with orderBy, attempting fallback: $err');
        _fallbackStreamWithoutOrderBy(fs);
      },
    );
  }

  void _fallbackStreamWithoutOrderBy(FirebaseFirestore fs) {
    _adminNotificationsSubscription?.cancel();
    _adminNotificationsSubscription = fs
        .collection(AppConstants.colAdminNotifications)
        .limit(_limit)
        .snapshots()
        .listen(
      (snapshot) {
        final list = snapshot.docs
            .map((doc) {
              final notif = AppNotification.fromFirestore(doc);
              final photo = (notif.profileImageUrl != null && notif.profileImageUrl!.isNotEmpty)
                  ? notif.profileImageUrl
                  : (_employeePhotoMap[notif.employeeId] ??
                      (notif.userId != null ? _employeePhotoMap[notif.userId] : null));
              final name = (notif.employeeName != null && notif.employeeName!.isNotEmpty)
                  ? notif.employeeName
                  : (_employeeNameMap[notif.employeeId] ??
                      (notif.userId != null ? _employeeNameMap[notif.userId] : null));
              if (photo != notif.profileImageUrl || (name != null && name != notif.employeeName)) {
                return notif.copyWith(
                  profileImageUrl: photo,
                  employeeName: name ?? notif.employeeName,
                );
              }
              return notif;
            })
            .where((n) => !n.isExcluded)
            .toList();

        list.sort((a, b) {
          final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });

        _notifications = list;
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (fallbackErr) {
        debugPrint('[ADMIN-NOTIFICATION] Fallback stream error: $fallbackErr');
        _errorMessage = fallbackErr.toString();
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  /// Evaluates leave request status transition according to strict business rules:
  /// 1. Initial fetch or refresh suppresses all existing documents (no false approved/rejected alerts).
  /// 2. New leave requests emit only when initially submitted with 'pending' status.
  /// 3. Leave Approved emits ONLY when previous status was 'pending' and new status is 'approved'.
  /// 4. Leave Rejected emits ONLY when previous status was 'pending' and new status is 'rejected'.
  /// 5. Unrelated field updates (notes, employee info, timestamps) where status didn't change emit null.
  /// 6. Already approved or rejected records updated for unrelated fields emit null.
  static String? evaluateLeaveStatusTransition({
    required String? prevStatus,
    required String currentStatus,
    bool isInitialLoad = false,
  }) {
    if (isInitialLoad) return null;

    final curr = currentStatus.toLowerCase().trim();
    final prev = prevStatus?.toLowerCase().trim();

    // Initial creation / first appearance
    if (prev == null) {
      if (curr == 'pending') {
        return 'new_request';
      }
      // If doc appears already approved or rejected without prior pending state, suppress it
      return null;
    }

    // Unrelated update on same status (e.g. pending -> pending, approved -> approved)
    if (prev == curr) {
      return null;
    }

    // Strict transition: Pending -> Approved
    if (prev == 'pending' && curr == 'approved') {
      return 'approved';
    }

    // Strict transition: Pending -> Rejected
    if (prev == 'pending' && curr == 'rejected') {
      return 'rejected';
    }

    // Any other irregular transition
    return null;
  }

  /// 2. Real-time Attendance & Activity Event Sync Bridge.
  /// Bounded queries listen to active records and bridge them into `admin_notifications`
  /// with deterministic document IDs, guaranteeing immediate real-time sync with 0 lag and 0 duplicates.
  void _initEventSync() {
    final fs = _firestore;
    if (Firebase.apps.isEmpty || fs == null) return;

    _attendanceSubscription?.cancel();
    _leaveSubscription?.cancel();
    _eodSubscription?.cancel();
    _tasksSubscription?.cancel();
    _usersSubscription?.cancel();

    final todayKey = todayIstKey;

    // 2a. Attendance Stream (today's records)
    _attendanceSubscription = fs
        .collection('attendance')
        .where('date', isEqualTo: todayKey)
        .snapshots()
        .listen(
      (snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          syncAttendanceDocument(data, doc.id);
        }
      },
      onError: (err) {
        debugPrint('[NOTIF-SYNC] Attendance stream error: $err');
      },
    );

    // 2b. Leave Requests Stream (25 recent records)
    _leaveSubscription = fs
        .collection('leave_requests')
        .limit(25)
        .snapshots()
        .listen(
      (snapshot) {
        // Initial load: absorb historical document statuses without emitting false approved/rejected notifications
        if (_isInitialLeaveLoad) {
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final status = data['status']?.toString().toLowerCase().trim() ?? 'pending';
            _previousLeaveStatuses[doc.id] = status;
            if (status == 'pending') {
              _syncedEventKeys.add('leave_req_${doc.id}');
            }
          }
          _isInitialLeaveLoad = false;
          return;
        }

        // Live changes: inspect docChanges and previous statuses
        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            _previousLeaveStatuses.remove(change.doc.id);
            continue;
          }

          final doc = change.doc;
          final data = doc.data();
          if (data == null) continue;
          final leaveId = doc.id;
          final userId = data['userId']?.toString() ?? data['uid']?.toString() ?? '';
          final empId = data['employeeId']?.toString() ?? data['empId']?.toString() ?? '';
          if (AppConstants.isExcludedEmployeeId(empId) || AppConstants.isExcludedEmployeeId(userId)) {
            continue;
          }

          final status = data['status']?.toString().toLowerCase().trim() ?? 'pending';
          final prevStatus = _previousLeaveStatuses[leaveId];
          _previousLeaveStatuses[leaveId] = status;

          final action = evaluateLeaveStatusTransition(
            prevStatus: prevStatus,
            currentStatus: status,
            isInitialLoad: false,
          );

          if (action == null) continue;

          final name = (data['employeeName']?.toString().isNotEmpty == true)
              ? data['employeeName'].toString()
              : (_employeeNameMap[empId] ?? _employeeNameMap[userId] ?? 'Employee');
          final photo = (data['photoUrl']?.toString().isNotEmpty == true)
              ? data['photoUrl'].toString()
              : (_employeePhotoMap[empId] ?? _employeePhotoMap[userId]);
          final leaveType = data['leaveType']?.toString() ?? data['type']?.toString() ?? 'Leave';

          final startDate = data['startDate']?.toString() ?? data['date']?.toString() ?? '';
          final endDate = data['endDate']?.toString() ?? startDate;
          final dateRange = startDate.isNotEmpty && endDate.isNotEmpty && startDate != endDate
              ? ' ($startDate – $endDate)'
              : (startDate.isNotEmpty ? ' ($startDate)' : '');

          if (action == 'new_request') {
            final eventKey = 'leave_req_$leaveId';
            if (!_syncedEventKeys.contains(eventKey)) {
              _syncedEventKeys.add(eventKey);
              final createdDt = FirestoreService.parseDateTime(data['createdAt'] ?? data['appliedAt']);
              _syncAdminNotification(
                docId: eventKey,
                type: 'leave',
                eventType: 'leave_request',
                title: 'New Leave Request: $name',
                message: '$name submitted a $leaveType request$dateRange.',
                userId: userId,
                employeeId: empId,
                employeeName: name,
                profileImageUrl: photo,
                targetPage: 'leave_requests',
                createdAt: createdDt,
                metadata: {'leaveId': leaveId, 'leaveType': leaveType, 'status': status},
              );
            }
          } else if (action == 'approved' || action == 'rejected') {
            final eventKey = 'leave_status_${leaveId}_$action';
            if (!_syncedEventKeys.contains(eventKey)) {
              _syncedEventKeys.add(eventKey);
              final statusTitle = action == 'approved' ? 'Leave Approved' : 'Leave Rejected';
              _syncAdminNotification(
                docId: eventKey,
                type: 'leave',
                eventType: action == 'approved' ? 'leave_approved' : 'leave_rejected',
                title: '$statusTitle: $name',
                message: '$name\'s $leaveType request was $action$dateRange.',
                userId: userId,
                employeeId: empId,
                employeeName: name,
                profileImageUrl: photo,
                targetPage: 'leave_requests',
                metadata: {'leaveId': leaveId, 'leaveType': leaveType, 'status': status},
              );
            }
          }
        }
      },
      onError: (err) {
        debugPrint('[NOTIF-SYNC] Leave stream error: $err');
      },
    );

    // 2c. EOD Reports Stream (today's reports)
    _eodSubscription = fs
        .collection('eod_reports')
        .where('date', isEqualTo: todayKey)
        .snapshots()
        .listen(
      (snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final reportId = doc.id;
          final userId = data['uid']?.toString() ?? data['userId']?.toString() ?? '';
          final empId = data['employeeId']?.toString() ?? data['empId']?.toString() ?? '';
          if (AppConstants.isExcludedEmployeeId(empId) || AppConstants.isExcludedEmployeeId(userId)) {
            continue;
          }
          final eventKey = 'eod_$reportId';
          if (!_syncedEventKeys.contains(eventKey)) {
            _syncedEventKeys.add(eventKey);
            final name = (data['employeeName']?.toString().isNotEmpty == true)
                ? data['employeeName'].toString()
                : (_employeeNameMap[empId] ?? _employeeNameMap[userId] ?? 'Employee');
            final photo = (data['photoUrl']?.toString().isNotEmpty == true)
                ? data['photoUrl'].toString()
                : (_employeePhotoMap[empId] ?? _employeePhotoMap[userId]);
            final date = data['date']?.toString() ?? todayKey;
            final createdDt = FirestoreService.parseDateTime(data['createdAt'] ?? data['timestamp'] ?? data['submittedAt']);

            _syncAdminNotification(
              docId: eventKey,
              type: 'eod',
              eventType: 'eod_submit',
              title: 'EOD Report: $name',
              message: '$name submitted their End-of-Day report for $date.',
              userId: userId,
              employeeId: empId,
              employeeName: name,
              profileImageUrl: photo,
              targetPage: 'eod_reports',
              dateKey: date,
              createdAt: createdDt,
              metadata: {'reportId': reportId, 'date': date, 'hoursWorked': data['hoursWorked']?.toString() ?? ''},
            );
          }
        }
      },
      onError: (err) {
        debugPrint('[NOTIF-SYNC] EOD stream error: $err');
      },
    );

    // 2d. Tasks Stream (25 recent tasks)
    _tasksSubscription = fs
        .collection('tasks')
        .limit(25)
        .snapshots()
        .listen(
      (snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final taskId = doc.id;
          final assignedUid = data['assignedToUid']?.toString() ?? data['assignedTo']?.toString() ?? '';
          final assignedEmpId = data['assignedEmployeeId']?.toString() ?? data['assignedEmpId']?.toString() ?? '';
          if (AppConstants.isExcludedEmployeeId(assignedEmpId) || AppConstants.isExcludedEmployeeId(assignedUid)) {
            continue;
          }
          final title = data['title']?.toString() ?? 'Task';
          final assignedName = (data['assignedEmployeeName']?.toString().isNotEmpty == true)
              ? data['assignedEmployeeName'].toString()
              : (data['assignedToName']?.toString().isNotEmpty == true
                  ? data['assignedToName'].toString()
                  : (_employeeNameMap[assignedEmpId] ?? _employeeNameMap[assignedUid] ?? 'Team Member'));
          final photo = _employeePhotoMap[assignedEmpId] ?? _employeePhotoMap[assignedUid];

          // 1. Task Creation Sync
          final createdKey = 'task_created_$taskId';
          if (!_syncedEventKeys.contains(createdKey)) {
            _syncedEventKeys.add(createdKey);
            final createdDt = FirestoreService.parseDateTime(data['createdAt']);
            _syncAdminNotification(
              docId: createdKey,
              type: 'task',
              eventType: 'task_create',
              title: 'Task Assigned: $assignedName',
              message: '"$title" was assigned to $assignedName.',
              userId: assignedUid,
              employeeId: assignedEmpId,
              employeeName: assignedName,
              profileImageUrl: photo,
              targetPage: 'tasks',
              createdAt: createdDt,
              metadata: {'taskId': taskId, 'taskTitle': title, 'status': data['status']?.toString() ?? 'Pending'},
            );
          }

          // 2. Task Status Updates
          final status = data['status']?.toString().toLowerCase() ?? '';
          if (status.isNotEmpty && status != 'pending') {
            final statusClean = status.replaceAll(RegExp(r'\s+'), '_');
            final eventKey = 'task_status_${taskId}_$statusClean';

            if (!_syncedEventKeys.contains(eventKey)) {
              _syncedEventKeys.add(eventKey);
              final updatedDt = FirestoreService.parseDateTime(data['updatedAt'] ?? data['createdAt']);

              String notifTitle;
              String notifBody;
              if (status == 'completed') {
                notifTitle = 'Task Completed: $assignedName';
                notifBody = '$assignedName completed "$title".';
              } else if (status == 'in progress') {
                notifTitle = 'Task In Progress: $assignedName';
                notifBody = '$assignedName started working on "$title".';
              } else {
                notifTitle = 'Task Updated: $assignedName';
                notifBody = '"$title" status changed to $status.';
              }

              _syncAdminNotification(
                docId: eventKey,
                type: 'task',
                eventType: 'task_update',
                title: notifTitle,
                message: notifBody,
                userId: assignedUid,
                employeeId: assignedEmpId,
                employeeName: assignedName,
                profileImageUrl: photo,
                targetPage: 'tasks',
                createdAt: updatedDt,
                metadata: {'taskId': taskId, 'taskTitle': title, 'status': status},
              );
            }
          }
        }
      },
      onError: (err) {
        debugPrint('[NOTIF-SYNC] Task stream error: $err');
      },
    );

    // 2e. Users Stream (50 active users for Login, Logout, Profile Updates, and Creation)
    _usersSubscription = fs
        .collection('users')
        .limit(50)
        .snapshots()
        .listen(
      (snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final userId = doc.id;
          final empId = (data['empId'] ?? data['employeeId'] ?? '').toString();

          // Exclude specific employee IDs DDRP145 and DDUS111
          if (AppConstants.isExcludedEmployeeId(empId) || AppConstants.isExcludedEmployeeId(userId)) {
            continue;
          }

          // Exclude inactive / disabled / non-employee accounts
          if (!isUserDocActive(data)) {
            continue;
          }

          final name = (data['employeeName'] ?? data['Username'] ?? data['username'] ?? data['name'] ?? 'Employee').toString();
          final photo = (data['photoUrl'] ?? data['profileImage'] ?? '').toString();

          // 1. Employee Login (Actual session login)
          final lastLogin = data['lastLogin'] ?? data['lastLoginAt'] ?? data['loginTime'] ?? data['last_login'];
          if (lastLogin != null) {
            final loginDt = FirestoreService.parseDateTime(lastLogin);
            final timeClean = loginDt != null
                ? loginDt.millisecondsSinceEpoch.toString()
                : lastLogin.toString().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
            final eventKey = 'login_${userId}_$timeClean';
            if (!_syncedEventKeys.contains(eventKey)) {
              _syncedEventKeys.add(eventKey);
              final timeStr = loginDt != null ? DateFormat('hh:mm a').format(loginDt) : '';
              _syncAdminNotification(
                docId: eventKey,
                type: 'login',
                eventType: 'login',
                title: '$name Logged In',
                message: '$name${empId.isNotEmpty ? " ($empId)" : ""} logged in to the employee portal${timeStr.isNotEmpty ? " at $timeStr" : ""}.',
                userId: userId,
                employeeId: empId,
                employeeName: name,
                profileImageUrl: photo.isNotEmpty ? photo : null,
                targetPage: 'employees',
                createdAt: loginDt,
                metadata: {'action': 'login', 'empId': empId},
              );
            }
          }

          // 2. Employee Logout (Actual session logout - ignores listener/presence disconnects)
          final lastLogout = data['lastLogout'] ?? data['lastLogoutAt'] ?? data['logoutTime'] ?? data['last_logout'];
          if (lastLogout != null) {
            final logoutDt = FirestoreService.parseDateTime(lastLogout);
            final timeClean = logoutDt != null
                ? logoutDt.millisecondsSinceEpoch.toString()
                : lastLogout.toString().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
            final eventKey = 'logout_${userId}_$timeClean';
            if (!_syncedEventKeys.contains(eventKey)) {
              _syncedEventKeys.add(eventKey);
              final timeStr = logoutDt != null ? DateFormat('hh:mm a').format(logoutDt) : '';
              _syncAdminNotification(
                docId: eventKey,
                type: 'logout',
                eventType: 'logout',
                title: '$name Logged Out',
                message: '$name${empId.isNotEmpty ? " ($empId)" : ""} logged out from the employee portal${timeStr.isNotEmpty ? " at $timeStr" : ""}.',
                userId: userId,
                employeeId: empId,
                employeeName: name,
                profileImageUrl: photo.isNotEmpty ? photo : null,
                targetPage: 'employees',
                createdAt: logoutDt,
                metadata: {'action': 'logout', 'empId': empId},
              );
            }
          }

          // 3. Profile Updated
          final updatedAt = data['updatedAt'] ?? data['profileUpdatedAt'];
          if (updatedAt != null) {
            final updatedDt = FirestoreService.parseDateTime(updatedAt);
            final timeClean = updatedDt != null ? updatedDt.millisecondsSinceEpoch.toString() : 'update';
            final eventKey = 'profile_updated_${userId}_$timeClean';
            if (!_syncedEventKeys.contains(eventKey)) {
              _syncedEventKeys.add(eventKey);
              _syncAdminNotification(
                docId: eventKey,
                type: 'profile',
                eventType: 'profile_update',
                title: '$name Updated Profile',
                message: '$name${empId.isNotEmpty ? " ($empId)" : ""} updated their employee profile information.',
                userId: userId,
                employeeId: empId,
                employeeName: name,
                profileImageUrl: photo.isNotEmpty ? photo : null,
                targetPage: 'employees',
                createdAt: updatedDt,
                metadata: {'action': 'profile_updated', 'empId': empId},
              );
            }
          }
        }
      },
      onError: (err) {
        debugPrint('[NOTIF-SYNC] Users stream error: $err');
      },
    );
  }

  /// Parses and syncs an attendance document (Check-In, Check-Out, Break Start, Break End)
  /// with deterministic ID into `admin_notifications`.
  void syncAttendanceDocument(Map<String, dynamic> data, String docId) {
    final todayKey = todayIstKey;

    // Extract date and user key accurately
    String date = (data['date'] ?? data['dateKey'] ?? data['attendanceDate'] ?? '').toString().trim();
    String userId = data['uid']?.toString() ?? data['userId']?.toString() ?? '';
    String empId = data['employeeId']?.toString() ?? data['empId']?.toString() ?? '';

    if (AppConstants.isExcludedEmployeeId(empId) ||
        AppConstants.isExcludedEmployeeId(userId) ||
        AppConstants.isExcludedEmployeeId(docId)) {
      return;
    }

    if (docId.contains('_')) {
      final parts = docId.split('_');
      for (final p in parts) {
        if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(p)) {
          if (date.isEmpty) date = p;
        } else if (p.isNotEmpty) {
          if (empId.isEmpty && userId.isEmpty) {
            empId = p;
          }
        }
      }
    }
    if (date.isEmpty) date = todayKey;
    final userKey = userId.isNotEmpty ? userId : (empId.isNotEmpty ? empId : docId);

    final resolvedName = (data['employeeName']?.toString().isNotEmpty == true)
        ? data['employeeName'].toString()
        : (_employeeNameMap[empId] ?? _employeeNameMap[userId] ?? 'Employee');
    final resolvedPhoto = (data['photoUrl']?.toString().isNotEmpty == true)
        ? data['photoUrl'].toString()
        : (_employeePhotoMap[empId] ?? _employeePhotoMap[userId]);

    // 1. Check-In
    final checkIn = data['checkInTime'] ?? data['checkIn'] ?? data['inTime'] ?? data['check_in_time'];
    if (checkIn != null) {
      final eventKey = 'attendance_in_${date}_$userKey';
      if (!_syncedEventKeys.contains(eventKey)) {
        _syncedEventKeys.add(eventKey);
        final checkInDt = FirestoreService.parseDateTime(checkIn);
        final checkInStr = checkInDt != null ? DateFormat('hh:mm a').format(checkInDt) : 'Office';
        final isLate = data['isLate'] == true || (data['status']?.toString().toUpperCase() == 'HALF DAY');

        _syncAdminNotification(
          docId: eventKey,
          type: 'attendance',
          eventType: 'check_in',
          title: isLate ? 'Late Check-In Alert' : '$resolvedName Checked In',
          message: '$resolvedName checked in for $date at $checkInStr${isLate ? " (Late Arrival)" : ""}.',
          userId: userId,
          employeeId: empId,
          employeeName: resolvedName,
          profileImageUrl: resolvedPhoto,
          targetPage: 'attendance',
          dateKey: date,
          createdAt: checkInDt,
          metadata: {'date': date, 'action': 'check_in', 'isLate': isLate.toString(), 'status': data['status']?.toString() ?? 'Working'},
        );
      }
    }

    // 2. Check-Out
    final checkOut = data['checkOutTime'] ?? data['checkOut'] ?? data['outTime'] ?? data['check_out_time'];
    if (checkOut != null) {
      final eventKey = 'attendance_out_${date}_$userKey';
      if (!_syncedEventKeys.contains(eventKey)) {
        _syncedEventKeys.add(eventKey);
        final checkOutDt = FirestoreService.parseDateTime(checkOut);
        final checkOutStr = checkOutDt != null ? DateFormat('hh:mm a').format(checkOutDt) : '';

        _syncAdminNotification(
          docId: eventKey,
          type: 'attendance',
          eventType: 'check_out',
          title: '$resolvedName Checked Out',
          message: '$resolvedName checked out for $date${checkOutStr.isNotEmpty ? " at $checkOutStr" : ""}.',
          userId: userId,
          employeeId: empId,
          employeeName: resolvedName,
          profileImageUrl: resolvedPhoto,
          targetPage: 'attendance',
          dateKey: date,
          createdAt: checkOutDt,
          metadata: {'date': date, 'action': 'check_out', 'status': data['status']?.toString() ?? 'Checked Out'},
        );
      }
    }

    // 3. Break Start
    final isOnBreak = data['isOnBreak'] == true || data['is_on_break'] == true;
    final breaksArr = data['breaks'] is List ? (data['breaks'] as List) : null;
    dynamic breakStart = data['breakStartTime'] ?? data['lastBreakStart'] ?? data['breakStart'];
    if (breakStart == null && breaksArr != null && breaksArr.isNotEmpty) {
      final lastB = breaksArr.last;
      if (lastB is Map) breakStart = lastB['startTime'];
    }

    if (isOnBreak && breakStart != null) {
      final breakDt = FirestoreService.parseDateTime(breakStart);
      final breakClean = breakDt != null ? breakDt.millisecondsSinceEpoch.toString() : 'start';
      final eventKey = 'break_start_${date}_${userKey}_$breakClean';
      if (!_syncedEventKeys.contains(eventKey)) {
        _syncedEventKeys.add(eventKey);
        final breakStr = breakDt != null ? DateFormat('hh:mm a').format(breakDt) : '';

        _syncAdminNotification(
          docId: eventKey,
          type: 'break',
          eventType: 'break_start',
          title: '$resolvedName On Break',
          message: '$resolvedName started a break ($date${breakStr.isNotEmpty ? " at $breakStr" : ""}).',
          userId: userId,
          employeeId: empId,
          employeeName: resolvedName,
          profileImageUrl: resolvedPhoto,
          targetPage: 'attendance',
          dateKey: date,
          createdAt: breakDt,
          metadata: {'date': date, 'action': 'break_start', 'status': 'On Break'},
        );
      }
    }

    // 4. Break End
    dynamic breakEnd = data['breakEndTime'] ?? data['resumeTime'] ?? data['resumedAt'] ?? data['breakEnd'];
    if (breakEnd == null && breaksArr != null && breaksArr.isNotEmpty) {
      final lastB = breaksArr.last;
      if (lastB is Map && lastB['endTime'] != null) breakEnd = lastB['endTime'];
    }

    if (!isOnBreak && breakEnd != null) {
      final breakEndDt = FirestoreService.parseDateTime(breakEnd);
      final breakEndClean = breakEndDt != null ? breakEndDt.millisecondsSinceEpoch.toString() : 'end';
      final eventKey = 'break_end_${date}_${userKey}_$breakEndClean';
      if (!_syncedEventKeys.contains(eventKey)) {
        _syncedEventKeys.add(eventKey);
        final breakEndStr = breakEndDt != null ? DateFormat('hh:mm a').format(breakEndDt) : '';

        _syncAdminNotification(
          docId: eventKey,
          type: 'break',
          eventType: 'break_end',
          title: '$resolvedName Resumed Work',
          message: '$resolvedName ended break and resumed work ($date${breakEndStr.isNotEmpty ? " at $breakEndStr" : ""}).',
          userId: userId,
          employeeId: empId,
          employeeName: resolvedName,
          profileImageUrl: resolvedPhoto,
          targetPage: 'attendance',
          dateKey: date,
          createdAt: breakEndDt,
          metadata: {'date': date, 'action': 'break_end', 'status': 'Working'},
        );
      }
    }
  }

  /// Syncs an event to `admin_notifications` using a deterministic document ID.
  /// This guarantees that:
  /// 1. History is stored permanently in Firestore.
  /// 2. Zero duplicate notifications are created.
  /// 3. The admin notifications stream receives the update immediately.
  Future<void> _syncAdminNotification({
    required String docId,
    required String type,
    String? eventType,
    required String title,
    required String message,
    required String userId,
    required String employeeId,
    required String employeeName,
    String? profileImageUrl,
    required String targetPage,
    String? dateKey,
    DateTime? createdAt,
    Map<String, dynamic>? metadata,
  }) async {
    if (AppConstants.isExcludedEmployeeId(employeeId) ||
        AppConstants.isExcludedEmployeeId(userId) ||
        AppConstants.isExcludedEmployeeId(docId)) {
      debugPrint('[NOTIF-SYNC] Skipped excluded employee ($employeeId / $userId): $docId');
      return;
    }
    for (final exc in AppConstants.excludedEmployeeIds) {
      if (title.toUpperCase().contains(exc) || message.toUpperCase().contains(exc)) {
        debugPrint('[NOTIF-SYNC] Skipped excluded employee in text ($exc): $docId');
        return;
      }
    }

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      final payload = {
        'notificationId': docId,
        'type': type,
        'eventType': eventType ?? type,
        'title': title,
        'message': message,
        'description': message,
        'userId': userId,
        'employeeId': employeeId,
        'employeeName': employeeName,
        if (profileImageUrl != null && profileImageUrl.isNotEmpty)
          'profileImageUrl': profileImageUrl,
        'targetPage': targetPage,
        'isRead': false,
        'read': false, // Backward & Forward compatibility
        'dateKey': dateKey ?? (createdAt != null ? DateFormat('yyyy-MM-dd').format(createdAt) : todayIstKey),
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt)
            : FieldValue.serverTimestamp(),
        if (metadata != null) ...{'metadata': metadata},
      };

      await fs
          .collection(AppConstants.colAdminNotifications)
          .doc(docId)
          .set(payload, SetOptions(merge: true));

      debugPrint('[NOTIF-SYNC] Synced [$type/${eventType ?? type}] event to admin_notifications: $docId');
    } catch (e) {
      debugPrint('[NOTIF-SYNC] Failed to write event notification ($docId): $e');
    }
  }

  /// Mark all notifications as read in Firestore (NEVER DELETES RECORDS!)
  Future<void> markAllAsRead() async {
    final unread = _notifications.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return;

    _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    final batch = fs.batch();
    for (final notif in unread) {
      final docRef = fs.collection(AppConstants.colAdminNotifications).doc(notif.id);
      batch.update(docRef, {'isRead': true, 'read': true});
    }

    try {
      await batch.commit();
      debugPrint('[ADMIN-NOTIFICATION] Marked all unread notifications as read.');
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error marking all read: $e');
    }
  }

  /// Mark single notification as read (NEVER DELETES RECORD!)
  Future<void> markAsRead(String id) async {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
    }

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colAdminNotifications).doc(id).update({
        'isRead': true,
        'read': true,
      });
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error marking read ($id): $e');
    }
  }

  /// Toggle read/unread status of a notification
  Future<void> toggleRead(String id) async {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index == -1) return;
    final newStatus = !_notifications[index].isRead;
    _notifications[index] = _notifications[index].copyWith(isRead: newStatus);
    notifyListeners();

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colAdminNotifications).doc(id).update({
        'isRead': newStatus,
        'read': newStatus,
      });
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error toggling read ($id): $e');
    }
  }

  /// Delete single notification (Only via explicit admin action)
  Future<void> deleteNotification(String id) async {
    _notifications.removeWhere((n) => n.id == id);
    notifyListeners();

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      await fs.collection(AppConstants.colAdminNotifications).doc(id).delete();
      debugPrint('[ADMIN-NOTIFICATION] Deleted notification ($id)');
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error deleting notification ($id): $e');
    }
  }

  /// Clear all notifications (Only via explicit admin action)
  Future<void> clearAllNotifications() async {
    _notifications.clear();
    notifyListeners();

    final fs = _firestore;
    if (fs == null || Firebase.apps.isEmpty) return;

    try {
      final snapshot = await fs.collection(AppConstants.colAdminNotifications).get();
      final batch = fs.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      debugPrint('[ADMIN-NOTIFICATION] Cleared all notifications permanently from Firestore.');
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error clearing notifications: $e');
    }
  }

  /// Dispatch broadcast or targeted notification to employees
  Future<void> sendNotification({
    required String title,
    required String message,
    required String type,
    String? eventType,
    String? senderName,
    String? targetUid,
  }) async {
    final fs = _firestore;
    final now = DateTime.now();
    final newId = 'admin_broadcast_${now.millisecondsSinceEpoch}';

    final newNotif = AppNotification(
      id: newId,
      title: title,
      description: message,
      type: type,
      eventType: eventType ?? 'system_broadcast',
      time: 'Just now',
      isRead: false,
      createdAt: now,
      dateKey: todayIstKey,
      targetPage: type,
    );

    if (fs != null && Firebase.apps.isNotEmpty) {
      await fs.collection(AppConstants.colAdminNotifications).doc(newId).set(newNotif.toFirestore());
    } else {
      _notifications.insert(0, newNotif);
      notifyListeners();
    }

    if (targetUid == null ||
        targetUid.isEmpty ||
        targetUid == 'All Employees') {
      await _notificationService.sendBroadcastNotification(
        title: title,
        message: message,
        senderName: senderName ?? 'Admin',
        data: {'type': type, 'eventType': eventType ?? 'system_broadcast'},
      );
    } else {
      await _notificationService.sendNotificationToUser(
        targetUid: targetUid,
        title: title,
        message: message,
        type: type,
        data: {'sender': senderName ?? 'Admin', 'eventType': eventType ?? 'user_message'},
      );
    }
  }

  /// Helper for unit & widget tests to inject mock notifications without Firestore
  @visibleForTesting
  void setTestingNotifications({
    List<AppNotification>? notifications,
    bool? isLoading,
    String? errorMessage,
  }) {
    if (notifications != null) {
      _notifications = List.from(notifications);
    }
    if (isLoading != null) {
      _isLoading = isLoading;
    }
    if (errorMessage != null || errorMessage == null && _errorMessage != null) {
      _errorMessage = errorMessage;
    }
    notifyListeners();
  }

  @visibleForTesting
  Map<String, String> get previousLeaveStatuses => Map.unmodifiable(_previousLeaveStatuses);

  @visibleForTesting
  bool get isInitialLeaveLoad => _isInitialLeaveLoad;

  @visibleForTesting
  void setInitialLeaveLoadForTesting(bool value) {
    _isInitialLeaveLoad = value;
  }

  @visibleForTesting
  void setPreviousLeaveStatusForTesting(String leaveId, String status) {
    _previousLeaveStatuses[leaveId] = status.toLowerCase().trim();
  }

  @override
  void dispose() {
    _adminNotificationsSubscription?.cancel();
    _adminNotificationsSubscription = null;
    _attendanceSubscription?.cancel();
    _attendanceSubscription = null;
    _leaveSubscription?.cancel();
    _leaveSubscription = null;
    _eodSubscription?.cancel();
    _eodSubscription = null;
    _tasksSubscription?.cancel();
    _tasksSubscription = null;
    _usersSubscription?.cancel();
    _usersSubscription = null;
    _previousLeaveStatuses.clear();
    super.dispose();
  }
}
