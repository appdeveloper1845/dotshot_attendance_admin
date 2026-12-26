import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/logger_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/notification_data_repository.dart';
import '../../../models/app_notification.dart';

/// Pure GetX controller for the Notifications module.
///
/// - Reuses [SharedFirestoreStreams.usersSnapshot] for employee name/photo
///   enrichment (zero duplicate `users` listener).
/// - Maintains ONE bounded stream on `admin_notifications` (no duplicate
///   listeners, automatic unordered fallback if index/field is missing).
/// - Rolls back optimistic read/toggle/delete mutations on backend failure and
///   returns structured `({bool ok, String message})` outcomes.
/// - Prevents duplicate in-flight read/delete/send operations.
/// - Uses proper IST date comparison via [AppNotification.isTodayAt] /
///   [AppNotification.isYesterdayAt] without double `+05:30` offsets.
class NotificationController extends GetxController {
  final NotificationDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final AdminNotificationService? _notificationServiceOverride;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserNameProvider;
  final String Function()? currentUserRoleProvider;
  final DateTime Function() _nowProvider;
  final bool autoStartStreams;

  NotificationController({
    required this.repository,
    this.sharedStreams,
    AdminNotificationService? notificationService,
    this.currentUserUidProvider,
    this.currentUserNameProvider,
    this.currentUserRoleProvider,
    DateTime Function()? nowProvider,
    this.autoStartStreams = true,
  })  : _notificationServiceOverride = notificationService,
        _nowProvider = nowProvider ?? (() => DateTime.now().toUtc());

  static NotificationController get to => Get.find<NotificationController>();

  AdminNotificationService get _notificationService =>
      _notificationServiceOverride ?? AdminNotificationService();

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();
  final RxBool isBulkBusy = false.obs;
  final RxBool isSending = false.obs;

  final RxList<AppNotification> allNotifications = <AppNotification>[].obs;
  final RxString filterType = 'All'.obs;
  final RxString dateFilter = 'All'.obs;
  final Rxn<DateTime> selectedCustomDate = Rxn<DateTime>();
  final RxBool onlyUnread = false.obs;
  final RxString searchQuery = ''.obs;
  final RxInt limit = 100.obs;
  final RxSet<String> busyIds = <String>{}.obs;

  final Map<String, String> _employeeNameMap = <String, String>{};
  final Map<String, String?> _employeePhotoMap = <String, String?>{};
  final Set<String> _initialLoadedDocIds = <String>{};
  bool _isInitialSyncComplete = false;
  late final DateTime _sessionStartTime = _nowProvider();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _streamSubscription;
  final List<Worker> _workers = <Worker>[];

  String get _actorUid {
    if (currentUserUidProvider != null) return currentUserUidProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.id ?? '';
    }
    return '';
  }

  String get _actorName {
    if (currentUserNameProvider != null) return currentUserNameProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.name ?? 'Administrator';
    }
    return 'Administrator';
  }

  String get _actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.role ?? AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  bool get canAccess =>
      NotificationDataRepository.canAccessAdminNotifications(_actorRole);
  bool get canDelete =>
      NotificationDataRepository.canDeleteNotifications(_actorRole);

  bool get canLoadMore => allNotifications.length >= limit.value;

  List<AppNotification> get validNotifications =>
      allNotifications.where((n) => !n.isExcluded).toList();

  int get unreadCount =>
      validNotifications.where((n) => !n.isRead).length;

  int get todayCount {
    final now = _nowProvider();
    return validNotifications.where((n) => n.isTodayAt(now)).length;
  }

  int get yesterdayCount {
    final now = _nowProvider();
    return validNotifications.where((n) => n.isYesterdayAt(now)).length;
  }

  int get previousDatesCount {
    final now = _nowProvider();
    return validNotifications
        .where((n) => !n.isTodayAt(now) && !n.isYesterdayAt(now))
        .length;
  }

  int get unreadTodayCount {
    final now = _nowProvider();
    return validNotifications
        .where((n) => n.isTodayAt(now) && !n.isRead)
        .length;
  }

  int get attendanceCount => validNotifications
      .where(
        (n) =>
            n.type == 'attendance' ||
            n.type == 'break' ||
            n.type.contains('attend') ||
            n.type.contains('check'),
      )
      .length;

  int get loginLogoutCount => validNotifications
      .where(
        (n) =>
            n.type == 'login' ||
            n.type == 'logout' ||
            n.type.contains('login') ||
            n.type.contains('logout'),
      )
      .length;

  int get leaveCount => validNotifications
      .where((n) => n.type == 'leave' || n.type.contains('leave'))
      .length;

  int get eodCount => validNotifications
      .where((n) => n.type == 'eod' || n.type.contains('eod'))
      .length;

  int get taskCount => validNotifications
      .where((n) => n.type == 'task' || n.type.contains('task'))
      .length;

  int get profileCount => validNotifications
      .where(
        (n) =>
            n.type == 'profile' ||
            n.type == 'user' ||
            n.type.contains('profile') ||
            n.type.contains('user'),
      )
      .length;

  int get systemCount => validNotifications
      .where((n) => n.type == 'system' || n.type.contains('system'))
      .length;

  List<AppNotification> get filteredNotifications {
    final now = _nowProvider();
    var list = validNotifications;

    final df = dateFilter.value;
    if (df == 'Today') {
      list = list.where((n) => n.isTodayAt(now)).toList();
    } else if (df == 'Yesterday') {
      list = list.where((n) => n.isYesterdayAt(now)).toList();
    } else if (df == 'Previous Dates') {
      list = list
          .where((n) => !n.isTodayAt(now) && !n.isYesterdayAt(now))
          .toList();
    } else if (df == 'Custom' && selectedCustomDate.value != null) {
      final customKey =
          DateFormat('yyyy-MM-dd').format(selectedCustomDate.value!);
      list = list.where((n) => n.istDateKey == customKey).toList();
    }

    final ft = filterType.value;
    if (ft == 'Unread') {
      list = list.where((n) => !n.isRead).toList();
    } else if (ft != 'All') {
      final query = ft.toLowerCase();
      if (query == 'attendance') {
        list = list
            .where(
              (n) =>
                  n.type == 'attendance' ||
                  n.type == 'break' ||
                  n.type.contains('attend') ||
                  n.type.contains('check'),
            )
            .toList();
      } else if (query.contains('login') || query.contains('logout')) {
        list = list
            .where(
              (n) =>
                  n.type == 'login' ||
                  n.type == 'logout' ||
                  n.type.contains('login') ||
                  n.type.contains('logout'),
            )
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
      } else if (query == 'profile' || query == 'users') {
        list = list
            .where(
              (n) =>
                  n.type == 'profile' ||
                  n.type == 'user' ||
                  n.type.contains('profile') ||
                  n.type.contains('user'),
            )
            .toList();
      } else if (query == 'system') {
        list = list
            .where((n) => n.type == 'system' || n.type.contains('system'))
            .toList();
      } else {
        list = list.where((n) => n.type.toLowerCase().contains(query)).toList();
      }
    }

    if (onlyUnread.value && ft != 'Unread') {
      list = list.where((n) => !n.isRead).toList();
    }

    final q = searchQuery.value.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((n) {
        return n.cleanEmployeeName.toLowerCase().contains(q) ||
            (n.employeeId ?? '').toLowerCase().contains(q) ||
            n.title.toLowerCase().contains(q) ||
            n.description.toLowerCase().contains(q) ||
            n.type.toLowerCase().contains(q);
      }).toList();
    }

    return list;
  }

  Map<String, List<AppNotification>> get groupedByDate {
    final now = _nowProvider();
    final grouped = <String, List<AppNotification>>{};
    for (final notif in filteredNotifications) {
      final label = notif.dateGroupLabelAt(now);
      grouped.putIfAbsent(label, () => []).add(notif);
    }

    final keys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == 'Today') return -1;
        if (b == 'Today') return 1;
        if (a == 'Yesterday') return -1;
        if (b == 'Yesterday') return 1;
        if (a == 'Unknown Date') return 1;
        if (b == 'Unknown Date') return -1;
        final aDate = grouped[a]!.first.istCreatedAt;
        final bDate = grouped[b]!.first.istCreatedAt;
        return bDate.compareTo(aDate);
      });

    return {for (final k in keys) k: grouped[k]!};
  }

  @override
  void onInit() {
    super.onInit();
    if (autoStartStreams) {
      if (!canAccess) {
        errorMessage.value =
            'Only authorized administrators or managers can view notifications.';
        isLoading.value = false;
        return;
      }
      _attachSharedWorkers();
      _subscribeNotifications(ordered: true);
    }
  }

  void _attachSharedWorkers() {
    final shared = sharedStreams;
    if (shared == null) return;
    shared.start();
    if (shared.usersSnapshot.value != null) {
      _processUsersSnapshot(shared.usersSnapshot.value!);
    }
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(shared.usersSnapshot, (snap) {
        if (snap != null) _processUsersSnapshot(snap);
      }),
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _employeeNameMap.clear();
    _employeePhotoMap.clear();

    for (final doc in snap.docs) {
      final data = doc.data();
      final empId = (data['empId'] ?? data['employeeId'] ?? '').toString().trim();
      final name =
          (data['Username'] ?? data['username'] ?? data['name'] ?? '')
              .toString()
              .trim();
      final photo = (data['photoUrl'] ??
              data['photoURL'] ??
              data['profileImage'] ??
              data['avatarPath'])
          ?.toString()
          .trim();

      if (name.isNotEmpty) {
        _employeeNameMap[doc.id] = name;
        if (empId.isNotEmpty) _employeeNameMap[empId] = name;
      }
      if (photo != null && photo.isNotEmpty) {
        _employeePhotoMap[doc.id] = photo;
        if (empId.isNotEmpty) _employeePhotoMap[empId] = photo;
      }
    }

    if (allNotifications.isNotEmpty) {
      allNotifications.assignAll(allNotifications.map(_enrichNotification));
    }
  }

  AppNotification _enrichNotification(AppNotification notif) {
    final photo = (notif.profileImageUrl != null &&
            notif.profileImageUrl!.isNotEmpty)
        ? notif.profileImageUrl
        : (_employeePhotoMap[notif.employeeId] ??
            (notif.userId != null ? _employeePhotoMap[notif.userId] : null));
    final name =
        (notif.employeeName != null && notif.employeeName!.isNotEmpty)
            ? notif.employeeName
            : (_employeeNameMap[notif.employeeId] ??
                (notif.userId != null ? _employeeNameMap[notif.userId] : null));
    if (photo != notif.profileImageUrl ||
        (name != null && name != notif.employeeName)) {
      return notif.copyWith(
        profileImageUrl: photo,
        employeeName: name ?? notif.employeeName,
      );
    }
    return notif;
  }

  void _subscribeNotifications({required bool ordered}) {
    if (!repository.hasFirestore) {
      isLoading.value = false;
      return;
    }

    _streamSubscription?.cancel();
    _streamSubscription = repository
        .streamAdminNotifications(limit: limit.value, ordered: ordered)
        .listen(
      (snapshot) {
        final list = snapshot.docs
            .map((doc) => _enrichNotification(AppNotification.fromFirestore(doc)))
            .where((n) => !n.isExcluded)
            .toList();

        list.sort((a, b) {
          final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });

        if (!_isInitialSyncComplete) {
          for (final item in list) {
            _initialLoadedDocIds.add(item.id);
          }
          _isInitialSyncComplete = true;
        } else {
          for (final change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.added) {
              final doc = change.doc;
              if (_initialLoadedDocIds.add(doc.id)) {
                final notif = _enrichNotification(
                  AppNotification.fromFirestore(doc),
                );
                if (!notif.isExcluded && !notif.isRead) {
                  final dt = notif.createdAt?.toUtc();
                  final isFresh = dt == null ||
                      dt.isAfter(
                        _sessionStartTime
                            .toUtc()
                            .subtract(const Duration(minutes: 1)),
                      );
                  if (isFresh) {
                    _notificationService.notifyNewAdminEvent(notif);
                  }
                }
              }
            }
          }
        }

        allNotifications.assignAll(list);
        errorMessage.value = null;
        isLoading.value = false;
      },
      onError: (Object err) {
        if (ordered) {
          LoggerService.warn(
            'NotificationController',
            'Ordered notifications stream failed; trying unordered fallback.',
          );
          _subscribeNotifications(ordered: false);
        } else {
          LoggerService.error(
            'NotificationController',
            'Notifications stream error',
            err,
          );
          errorMessage.value = 'Failed to load notifications. Please try again.';
          isLoading.value = false;
        }
      },
    );
  }

  void setFilterType(String type) => filterType.value = type;

  void setDateFilter(String value) {
    dateFilter.value = value;
    if (value != 'Custom') {
      selectedCustomDate.value = null;
    }
  }

  void setSelectedCustomDate(DateTime? date) {
    selectedCustomDate.value = date;
    if (date != null) dateFilter.value = 'Custom';
  }

  void setOnlyUnread(bool value) => onlyUnread.value = value;
  void setSearchQuery(String query) => searchQuery.value = query;

  void resetFilters() {
    dateFilter.value = 'All';
    filterType.value = 'All';
    selectedCustomDate.value = null;
    onlyUnread.value = false;
    searchQuery.value = '';
  }

  void loadMore() {
    limit.value += 50;
    if (repository.hasFirestore) {
      _subscribeNotifications(ordered: true);
    }
  }

  Future<void> refreshNotifications() async {
    errorMessage.value = null;
    if (!canAccess) {
      errorMessage.value =
          'Only authorized administrators or managers can view notifications.';
      return;
    }
    if (repository.hasFirestore) {
      isLoading.value = allNotifications.isEmpty;
      _subscribeNotifications(ordered: true);
    }
  }

  Future<({bool ok, String message})> markAsRead(String id) async {
    final idx = allNotifications.indexWhere((n) => n.id == id);
    if (idx == -1) return (ok: false, message: 'Notification not found.');
    if (allNotifications[idx].isRead) return (ok: true, message: 'Already read.');
    return _setRead(id, true);
  }

  Future<({bool ok, String message})> toggleRead(String id) async {
    final idx = allNotifications.indexWhere((n) => n.id == id);
    if (idx == -1) return (ok: false, message: 'Notification not found.');
    return _setRead(id, !allNotifications[idx].isRead);
  }

  Future<({bool ok, String message})> _setRead(String id, bool target) async {
    if (!canAccess) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can update alerts.',
      );
    }
    if (busyIds.contains(id)) {
      return (ok: false, message: 'Update already in progress.');
    }

    final idx = allNotifications.indexWhere((n) => n.id == id);
    if (idx == -1) return (ok: false, message: 'Notification not found.');
    final previous = allNotifications[idx];

    busyIds.add(id);
    allNotifications[idx] = previous.copyWith(isRead: target);

    try {
      await repository.setReadStatus(
        id: id,
        isRead: target,
        actorRole: _actorRole,
      );
      return (
        ok: true,
        message: target ? 'Marked as read.' : 'Marked as unread.',
      );
    } on AppException catch (e) {
      // Roll back optimistic state on failure
      final rollbackIdx = allNotifications.indexWhere((n) => n.id == id);
      if (rollbackIdx != -1) allNotifications[rollbackIdx] = previous;
      return (ok: false, message: e.message);
    } catch (e) {
      final rollbackIdx = allNotifications.indexWhere((n) => n.id == id);
      if (rollbackIdx != -1) allNotifications[rollbackIdx] = previous;
      return (ok: false, message: 'Failed to update notification: $e');
    } finally {
      busyIds.remove(id);
    }
  }

  Future<({bool ok, String message})> markAllAsRead() async {
    if (!canAccess) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can update alerts.',
      );
    }
    if (isBulkBusy.value) {
      return (ok: false, message: 'A bulk operation is already in progress.');
    }

    final unread = allNotifications.where((n) => !n.isRead && !n.isExcluded).toList();
    if (unread.isEmpty) {
      return (ok: true, message: 'All notifications are already read.');
    }

    final snapshot = List<AppNotification>.from(allNotifications);
    isBulkBusy.value = true;
    allNotifications.assignAll(
      allNotifications.map((n) => n.isExcluded ? n : n.copyWith(isRead: true)),
    );

    try {
      await repository.markAllAsRead(
        unreadIds: unread.map((n) => n.id).toList(),
        actorRole: _actorRole,
      );
      return (ok: true, message: 'Marked ${unread.length} notifications as read.');
    } on AppException catch (e) {
      allNotifications.assignAll(snapshot);
      return (ok: false, message: e.message);
    } catch (e) {
      allNotifications.assignAll(snapshot);
      return (ok: false, message: 'Failed to mark all as read: $e');
    } finally {
      isBulkBusy.value = false;
    }
  }

  Future<({bool ok, String message})> deleteNotification(String id) async {
    if (!canDelete) {
      return (
        ok: false,
        message: 'Only administrators can permanently delete notifications.',
      );
    }
    if (busyIds.contains(id)) {
      return (ok: false, message: 'Delete already in progress.');
    }

    final idx = allNotifications.indexWhere((n) => n.id == id);
    if (idx == -1) return (ok: false, message: 'Notification not found.');
    final removed = allNotifications[idx];

    busyIds.add(id);
    allNotifications.removeAt(idx);

    try {
      await repository.deleteNotification(id: id, actorRole: _actorRole);
      return (ok: true, message: 'Notification deleted.');
    } on AppException catch (e) {
      allNotifications.insert(idx.clamp(0, allNotifications.length), removed);
      return (ok: false, message: e.message);
    } catch (e) {
      allNotifications.insert(idx.clamp(0, allNotifications.length), removed);
      return (ok: false, message: 'Failed to delete notification: $e');
    } finally {
      busyIds.remove(id);
    }
  }

  Future<({bool ok, String message})> clearAllNotifications() async {
    if (!canDelete) {
      return (
        ok: false,
        message: 'Only administrators can clear all notifications.',
      );
    }
    if (isBulkBusy.value) {
      return (ok: false, message: 'A bulk operation is already in progress.');
    }

    final snapshot = List<AppNotification>.from(allNotifications);
    isBulkBusy.value = true;
    allNotifications.clear();

    try {
      await repository.clearAllNotifications(actorRole: _actorRole);
      return (ok: true, message: 'All notifications cleared.');
    } on AppException catch (e) {
      allNotifications.assignAll(snapshot);
      return (ok: false, message: e.message);
    } catch (e) {
      allNotifications.assignAll(snapshot);
      return (ok: false, message: 'Failed to clear notifications: $e');
    } finally {
      isBulkBusy.value = false;
    }
  }

  Future<({bool ok, String message})> sendNotification({
    required String title,
    required String message,
    required String category,
    String? targetUid,
  }) async {
    if (isSending.value) {
      return (ok: false, message: 'Notification broadcast already in progress.');
    }
    if (!canAccess) {
      return (
        ok: false,
        message: 'Only authorized administrators or managers can send alerts.',
      );
    }

    isSending.value = true;
    try {
      final sent = await repository.sendNotification(
        title: title,
        message: message,
        type: category,
        actorUid: _actorUid,
        actorName: _actorName,
        actorRole: _actorRole,
        targetUid: targetUid,
      );
      if (!repository.hasFirestore) {
        allNotifications.insert(0, sent);
      }
      return (
        ok: true,
        message: 'Notification "$title" sent successfully.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to send notification: $e');
    } finally {
      isSending.value = false;
    }
  }

  void seedForTesting({
    List<AppNotification>? notifications,
    bool loading = false,
    String? error,
  }) {
    if (notifications != null) {
      allNotifications.assignAll(notifications);
    }
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    _streamSubscription?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
