import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/late_arrival_data_repository.dart';
import '../../../models/late_arrival_notice.dart';

/// Filter options supported on the Late Arrival Messages screen.
class LateArrivalFilter {
  LateArrivalFilter._();

  static const String all = 'All';
  static const String pending = 'Pending';
  static const String approved = 'Approved';
  static const String rejected = 'Rejected';
  static const String today = 'Today';

  static const List<String> options = [
    all,
    pending,
    approved,
    rejected,
    today,
  ];
}

/// Pure GetX controller for the Late Arrival Messages module.
///
/// Consumes [SharedFirestoreStreams] directly (zero duplicate listeners on
/// `users` or `late_arrival_notices`).
///
/// Business rules enforced:
/// - All employees are eligible (no `EXCLUDED_EMPLOYEE_IDS` filtering).
/// - `pendingCount` is always computed from ALL notices, never filtered subset.
/// - Managers CANNOT review their own late-arrival notice.
/// - Admins / super_admins may review their own notice per policy.
/// - `processingIds` guards against double-taps and concurrent review calls.
class LateArrivalController extends GetxController {
  final LateArrivalDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserRoleProvider;
  final String Function()? currentUserNameProvider;
  final DateTime Function() _nowProvider;
  final bool autoStartStreams;

  LateArrivalController({
    required this.repository,
    this.sharedStreams,
    this.currentUserUidProvider,
    this.currentUserRoleProvider,
    this.currentUserNameProvider,
    DateTime Function()? nowProvider,
    this.autoStartStreams = true,
  }) : _nowProvider = nowProvider ?? (() => DateTime.now().toUtc());

  static LateArrivalController get to => Get.find<LateArrivalController>();

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();

  final RxList<LateArrivalNotice> allNotices = <LateArrivalNotice>[].obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedFilter = LateArrivalFilter.all.obs;
  final RxSet<String> processingIds = <String>{}.obs;

  final Map<String, String> _userNameMap = <String, String>{};
  final Map<String, String> _userPhotoMap = <String, String>{};
  final List<Worker> _workers = <Worker>[];

  String get actorUid {
    if (currentUserUidProvider != null) return currentUserUidProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.id ?? '';
    }
    return '';
  }

  String get actorRole {
    if (currentUserRoleProvider != null) return currentUserRoleProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.role ?? AppConstants.roleEmployee;
    }
    return AppConstants.roleEmployee;
  }

  String get actorName {
    if (currentUserNameProvider != null) return currentUserNameProvider!();
    if (Get.isRegistered<AuthService>()) {
      return AuthService.to.currentUser?.name ?? 'Administrator';
    }
    return 'Administrator';
  }

  bool get canReviewAny => LateArrivalDataRepository.canReviewRole(actorRole);

  bool isOwnNotice(LateArrivalNotice notice) {
    final uid = actorUid.trim();
    return uid.isNotEmpty && notice.uid.trim() == uid;
  }

  ({bool allowed, String? reason}) reviewAuthorizationFor(
    LateArrivalNotice notice,
  ) {
    return LateArrivalDataRepository.checkReviewAuthorization(
      callerUid: actorUid,
      callerRole: actorRole,
      targetUid: notice.uid,
    );
  }

  bool canReviewNotice(LateArrivalNotice notice) =>
      notice.isPending && reviewAuthorizationFor(notice).allowed;

  /// Total pending count across ALL notices (for sidebar badge & summary).
  int get pendingCount => allNotices.where((n) => n.isPending).length;

  int get approvedCount => allNotices.where((n) => n.isApproved).length;

  int get rejectedCount => allNotices.where((n) => n.isRejected).length;

  int get todayCount {
    final now = _nowProvider();
    return allNotices.where((n) => n.isTodayAt(now)).length;
  }

  int countForFilter(String filter) {
    switch (filter) {
      case LateArrivalFilter.pending:
        return pendingCount;
      case LateArrivalFilter.approved:
        return approvedCount;
      case LateArrivalFilter.rejected:
        return rejectedCount;
      case LateArrivalFilter.today:
        return todayCount;
      case LateArrivalFilter.all:
      default:
        return allNotices.length;
    }
  }

  List<LateArrivalNotice> get filteredNotices {
    final now = _nowProvider();
    final filter = selectedFilter.value;
    final query = searchQuery.value.trim().toLowerCase();

    return allNotices.where((notice) {
      bool matchesFilter;
      switch (filter) {
        case LateArrivalFilter.pending:
          matchesFilter = notice.isPending;
          break;
        case LateArrivalFilter.approved:
          matchesFilter = notice.isApproved;
          break;
        case LateArrivalFilter.rejected:
          matchesFilter = notice.isRejected;
          break;
        case LateArrivalFilter.today:
          matchesFilter = notice.isTodayAt(now);
          break;
        case LateArrivalFilter.all:
        default:
          matchesFilter = true;
      }

      if (!matchesFilter) return false;
      if (query.isEmpty) return true;

      return notice.employeeName.toLowerCase().contains(query) ||
          notice.cleanEmployeeName.toLowerCase().contains(query) ||
          notice.employeeId.toLowerCase().contains(query) ||
          notice.message.toLowerCase().contains(query) ||
          notice.dateKey.toLowerCase().contains(query) ||
          (notice.adminResponse?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    if (autoStartStreams) {
      _attachSharedWorkers();
    }
  }

  void _attachSharedWorkers() {
    final shared = sharedStreams;
    if (shared == null) {
      isLoading.value = false;
      return;
    }

    shared.start();
    if (shared.usersSnapshot.value != null) {
      _processUsersSnapshot(shared.usersSnapshot.value!);
    }
    if (shared.lateArrivalNoticesSnapshot.value != null) {
      _processNoticesSnapshot(shared.lateArrivalNoticesSnapshot.value!);
    }

    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(shared.usersSnapshot, (snap) {
        if (snap != null) _processUsersSnapshot(snap);
      }),
    );
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(
        shared.lateArrivalNoticesSnapshot,
        (snap) {
          if (snap != null) _processNoticesSnapshot(snap);
        },
      ),
    );
    _workers.add(
      ever<String?>(shared.lateArrivalsError, (err) {
        if (err != null && err.isNotEmpty) {
          errorMessage.value = 'Failed to load late arrival messages: $err';
          isLoading.value = false;
        }
      }),
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _userNameMap.clear();
    _userPhotoMap.clear();

    for (final doc in snap.docs) {
      final data = doc.data();
      final empId = (data['empId'] ?? data['employeeId'] ?? '').toString().trim();
      final name = (data['Username'] ??
              data['username'] ??
              data['name'] ??
              data['fullName'] ??
              data['displayName'] ??
              '')
          .toString()
          .trim();
      final photo = (data['photoUrl'] ??
              data['photoURL'] ??
              data['profileImage'] ??
              data['avatarPath'] ??
              '')
          .toString()
          .trim();

      if (name.isNotEmpty) {
        _userNameMap[doc.id] = name;
        if (empId.isNotEmpty) _userNameMap[empId] = name;
      }
      if (photo.isNotEmpty) {
        _userPhotoMap[doc.id] = photo;
        if (empId.isNotEmpty) _userPhotoMap[empId] = photo;
      }
    }

    if (sharedStreams?.lateArrivalNoticesSnapshot.value != null) {
      _processNoticesSnapshot(sharedStreams!.lateArrivalNoticesSnapshot.value!);
    } else if (allNotices.isNotEmpty) {
      allNotices.assignAll(allNotices.map(_enrichNotice));
    }
  }

  LateArrivalNotice _enrichNotice(LateArrivalNotice notice) {
    final photo = notice.profileImageUrl ??
        _userPhotoMap[notice.uid] ??
        _userPhotoMap[notice.employeeId];
    final reviewerName = notice.reviewedBy != null
        ? (_userNameMap[notice.reviewedBy!] ?? notice.reviewedByName)
        : notice.reviewedByName;
    final resolvedName = notice.employeeName.trim().isNotEmpty
        ? notice.employeeName
        : (_userNameMap[notice.uid] ?? _userNameMap[notice.employeeId] ?? 'Employee');

    if (photo == notice.profileImageUrl &&
        reviewerName == notice.reviewedByName &&
        resolvedName == notice.employeeName) {
      return notice;
    }
    return notice.copyWith(
      employeeName: resolvedName,
      profileImageUrl: photo,
      reviewedByName: reviewerName,
    );
  }

  void _processNoticesSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = <LateArrivalNotice>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      final uid = (data['uid'] ?? '').toString().trim();
      final empId = (data['employeeId'] ?? '').toString().trim();
      final reviewerUid = (data['reviewedBy'] ?? '').toString().trim();

      list.add(
        LateArrivalNotice.fromFirestore(
          doc,
          resolvedEmployeeName:
              _userNameMap[uid] ?? _userNameMap[empId] ?? 'Employee',
          resolvedPhotoUrl: _userPhotoMap[uid] ?? _userPhotoMap[empId],
          resolvedReviewerName:
              reviewerUid.isNotEmpty ? _userNameMap[reviewerUid] : null,
        ),
      );
    }

    // Sort newest first; pending notices with missing timestamps stay near top.
    list.sort((a, b) {
      final aTime = a.submittedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.submittedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final cmp = bTime.compareTo(aTime);
      if (cmp != 0) return cmp;
      return b.dateKey.compareTo(a.dateKey);
    });

    allNotices.assignAll(list);
    errorMessage.value = null;
    isLoading.value = false;
  }

  void setFilter(String filter) => selectedFilter.value = filter;
  void setSearchQuery(String query) => searchQuery.value = query;

  void resetFilters() {
    selectedFilter.value = LateArrivalFilter.all;
    searchQuery.value = '';
  }

  Future<void> refreshNotices() async {
    errorMessage.value = null;
    final shared = sharedStreams;
    if (shared == null) {
      isLoading.value = false;
      return;
    }
    if (!shared.isActive.value) {
      isLoading.value = allNotices.isEmpty;
      shared.start();
    } else if (shared.lateArrivalsError.value != null) {
      // Restart shared stream cleanly to retry after transient error.
      isLoading.value = allNotices.isEmpty;
      shared.stop();
      shared.start();
    } else if (shared.lateArrivalNoticesSnapshot.value != null) {
      _processNoticesSnapshot(shared.lateArrivalNoticesSnapshot.value!);
    }
  }

  Future<({bool ok, String message})> approveNotice(
    LateArrivalNotice notice, {
    String? adminResponse,
  }) =>
      _review(
        notice,
        decision: LateArrivalStatus.approved,
        adminResponse: adminResponse,
      );

  Future<({bool ok, String message})> rejectNotice(
    LateArrivalNotice notice, {
    required String reason,
  }) =>
      _review(
        notice,
        decision: LateArrivalStatus.rejected,
        adminResponse: reason,
      );

  Future<({bool ok, String message})> _review(
    LateArrivalNotice notice, {
    required String decision,
    String? adminResponse,
  }) async {
    if (processingIds.contains(notice.id)) {
      return (
        ok: false,
        message: 'This late arrival message is already being processed.',
      );
    }

    final authCheck = reviewAuthorizationFor(notice);
    if (!authCheck.allowed) {
      return (
        ok: false,
        message: authCheck.reason ?? 'You are not authorized to review this message.',
      );
    }

    if (!notice.isPending) {
      return (
        ok: false,
        message:
            'This late arrival message has already been ${notice.status.toLowerCase()}.',
      );
    }

    final validationError = LateArrivalNotice.validateAdminResponse(
      decision: decision,
      response: adminResponse,
    );
    if (validationError != null) {
      return (ok: false, message: validationError);
    }

    final trimmed = adminResponse?.trim() ?? '';
    final normalizedResponse = trimmed.isEmpty ? null : trimmed;

    processingIds.add(notice.id);
    try {
      await repository.reviewNotice(
        notice: notice,
        decision: decision,
        actorUid: actorUid,
        actorRole: actorRole,
        adminResponse: normalizedResponse,
      );

      // Update in-memory list when backed by a fake/local repository in tests.
      if (!repository.hasFirestore) {
        final idx = allNotices.indexWhere((n) => n.id == notice.id);
        if (idx >= 0) {
          allNotices[idx] = allNotices[idx].copyWith(
            status: decision,
            reviewedAt: _nowProvider(),
            reviewedBy: actorUid,
            reviewedByName: actorName,
            adminResponse: normalizedResponse,
          );
        }
      }

      return (
        ok: true,
        message:
            'Late arrival message for ${notice.cleanEmployeeName} has been ${decision.toLowerCase()}.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to update late arrival message: $e');
    } finally {
      processingIds.remove(notice.id);
    }
  }

  void seedForTesting({
    List<LateArrivalNotice>? notices,
    bool loading = false,
    String? error,
  }) {
    if (notices != null) allNotices.assignAll(notices);
    isLoading.value = loading;
    errorMessage.value = error;
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
