import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/utils/string_utils.dart';
import '../../../data/providers/shared_firestore_streams.dart';
import '../../../data/repositories/leave_data_repository.dart';
import '../../../models/leave_request.dart';

/// Pure GetX controller for the Leave Requests module.
///
/// Consumes [SharedFirestoreStreams] directly (zero duplicate listeners on
/// `users` or `leave_requests`). Computes `pendingCount` from `allRequests`
/// (never from the filtered subset) so sidebar badges remain accurate.
class LeaveController extends GetxController {
  final LeaveDataRepository repository;
  final SharedFirestoreStreams? sharedStreams;
  final String Function()? currentUserUidProvider;
  final String Function()? currentUserNameProvider;
  final String Function()? currentUserRoleProvider;
  final bool autoStartStreams;

  LeaveController({
    required this.repository,
    this.sharedStreams,
    this.currentUserUidProvider,
    this.currentUserNameProvider,
    this.currentUserRoleProvider,
    this.autoStartStreams = true,
  });

  static LeaveController get to => Get.find<LeaveController>();

  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();

  final RxList<LeaveRequest> allRequests = <LeaveRequest>[].obs;
  final RxString searchQuery = ''.obs;
  final RxString statusFilter = 'All'.obs;
  final RxString typeFilter = 'All'.obs;
  final RxSet<String> processingIds = <String>{}.obs;

  final Map<String, String> _employeeNameMap = <String, String>{};
  final Map<String, String> _employeePhotoMap = <String, String>{};
  final Set<String> _excludedAdminIds = <String>{};
  final Set<String> _excludedAdminNames = <String>{};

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

  bool get canProcessLeaves => LeaveDataRepository.canProcessLeaves(_actorRole);

  /// Always computed from ALL requests (never affected by active UI filters).
  int get pendingCount => allRequests.where((r) => r.isPending).length;

  /// Dynamic list of leave types from standard options + real Firestore records.
  List<String> get availableLeaveTypes {
    final types = <String>{
      'All',
      'Sick Leave',
      'Casual Leave',
      'Personal Work',
      'Medical Leave',
      'Emergency Leave',
      'Half Day Leave',
      'Vacation',
      ...allRequests
          .map((r) => r.leaveType.trim())
          .where((t) => t.isNotEmpty),
    };
    return types.toList();
  }

  List<LeaveRequest> get filteredRequests {
    final q = searchQuery.value.trim().toLowerCase();
    final status = statusFilter.value.toLowerCase().trim();
    final type = typeFilter.value.toLowerCase().trim();

    return allRequests.where((req) {
      final matchesSearch = q.isEmpty ||
          req.employeeName.toLowerCase().contains(q) ||
          req.employeeId.toLowerCase().contains(q) ||
          req.reason.toLowerCase().contains(q);

      final matchesStatus =
          status == 'all' || req.status.toLowerCase().trim() == status;

      final matchesType =
          type == 'all' || req.leaveType.toLowerCase().trim() == type;

      return matchesSearch && matchesStatus && matchesType;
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
    if (shared.leaveRequestsSnapshot.value != null) {
      _processLeavesSnapshot(shared.leaveRequestsSnapshot.value!);
    }

    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(shared.usersSnapshot, (snap) {
        if (snap != null) _processUsersSnapshot(snap);
      }),
    );
    _workers.add(
      ever<QuerySnapshot<Map<String, dynamic>>?>(
        shared.leaveRequestsSnapshot,
        (snap) {
          if (snap != null) _processLeavesSnapshot(snap);
        },
      ),
    );
    _workers.add(
      ever<String?>(shared.leavesError, (err) {
        if (err != null && err.isNotEmpty) {
          errorMessage.value = 'Failed to load leave requests: $err';
          isLoading.value = false;
        }
      }),
    );
  }

  void _processUsersSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    _excludedAdminIds.clear();
    _excludedAdminNames.clear();
    _employeeNameMap.clear();
    _employeePhotoMap.clear();

    for (final doc in snap.docs) {
      final data = doc.data();
      final role = (data['role'] ?? data['userRole'] ?? AppConstants.roleEmployee)
          .toString()
          .toLowerCase()
          .trim();
      final empId = (data['empId'] ?? data['employeeId'] ?? '').toString().trim();
      final name =
          (data['Username'] ?? data['username'] ?? data['name'] ?? '')
              .toString()
              .trim();
      final photo = (data['photoUrl'] ??
              data['photoURL'] ??
              data['profileImage'] ??
              data['avatarPath'] ??
              '')
          .toString()
          .trim();

      if (role == AppConstants.roleAdmin ||
          role == AppConstants.roleManager ||
          role == 'super_admin' ||
          role == 'administrator') {
        _excludedAdminIds.add(doc.id);
        if (empId.isNotEmpty) _excludedAdminIds.add(empId);
        if (name.isNotEmpty) _excludedAdminNames.add(name.toLowerCase());
        continue;
      }

      if (name.isNotEmpty) {
        _employeeNameMap[doc.id] = name;
        if (empId.isNotEmpty) _employeeNameMap[empId] = name;
      }
      if (photo.isNotEmpty) {
        _employeePhotoMap[doc.id] = photo;
        if (empId.isNotEmpty) _employeePhotoMap[empId] = photo;
      }
    }

    if (sharedStreams?.leaveRequestsSnapshot.value != null) {
      _processLeavesSnapshot(sharedStreams!.leaveRequestsSnapshot.value!);
    }
  }

  void _processLeavesSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = <LeaveRequest>[];

    for (final doc in snap.docs) {
      final data = doc.data();
      final empId = (data['employeeId'] ?? data['empId'] ?? '').toString().trim();
      final uid = (data['userId'] ?? data['uid'] ?? '').toString().trim();
      final resolvedName = _employeeNameMap[empId] ??
          (uid.isNotEmpty ? _employeeNameMap[uid] : null) ??
          data['employeeName']?.toString() ??
          data['name']?.toString();

      if (_excludedAdminIds.contains(uid) ||
          _excludedAdminIds.contains(empId) ||
          (resolvedName != null &&
              _excludedAdminNames.contains(resolvedName.toLowerCase()))) {
        continue;
      }

      if (StringUtils.isExcludedEmployee(
        uid: uid,
        employeeId: empId,
        name: resolvedName,
      )) {
        continue;
      }

      final resolvedPhoto = data['photoUrl']?.toString() ??
          _employeePhotoMap[empId] ??
          (uid.isNotEmpty ? _employeePhotoMap[uid] : null);

      list.add(LeaveRequest.fromFirestore(doc, resolvedName, resolvedPhoto));
    }

    list.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    allRequests.assignAll(list);
    errorMessage.value = null;
    isLoading.value = false;
  }

  void setSearchQuery(String query) => searchQuery.value = query;
  void setStatusFilter(String status) => statusFilter.value = status;
  void setTypeFilter(String type) => typeFilter.value = type;

  void resetFilters() {
    searchQuery.value = '';
    statusFilter.value = 'All';
    typeFilter.value = 'All';
  }

  Future<void> refreshLeaves() async {
    errorMessage.value = null;
    final shared = sharedStreams;
    if (shared != null && !shared.isActive.value) {
      shared.start();
    } else if (shared?.leaveRequestsSnapshot.value != null) {
      _processLeavesSnapshot(shared!.leaveRequestsSnapshot.value!);
    }
  }

  Future<({bool ok, String message})> approveRequest(
    LeaveRequest request, {
    String? adminRemarks,
  }) =>
      _process(
        request,
        decision: 'Approved',
        remarks: (adminRemarks?.trim().isNotEmpty ?? false)
            ? adminRemarks!.trim()
            : 'Approved by Admin',
      );

  Future<({bool ok, String message})> rejectRequest(
    LeaveRequest request, {
    String? adminRemarks,
  }) =>
      _process(
        request,
        decision: 'Rejected',
        remarks: (adminRemarks?.trim().isNotEmpty ?? false)
            ? adminRemarks!.trim()
            : 'Declined by Admin',
      );

  Future<({bool ok, String message})> _process(
    LeaveRequest request, {
    required String decision,
    required String remarks,
  }) async {
    if (processingIds.contains(request.id)) {
      return (ok: false, message: 'This request is already being processed.');
    }
    if (!request.isPending) {
      return (
        ok: false,
        message: 'Leave request is already ${request.status.toLowerCase()}.',
      );
    }

    processingIds.add(request.id);
    try {
      await repository.processDecision(
        request: request,
        decision: decision,
        actorUid: _actorUid,
        actorName: _actorName,
        actorRole: _actorRole,
        adminRemarks: remarks,
      );

      if (!repository.hasFirestore) {
        final idx = allRequests.indexWhere((r) => r.id == request.id);
        if (idx >= 0) {
          allRequests[idx] = allRequests[idx].copyWith(
            status: decision,
            adminRemarks: remarks,
            actionBy: _actorUid,
            updatedAt: DateTime.now(),
          );
        }
      }

      return (
        ok: true,
        message:
            'Leave request for ${request.employeeName} has been ${decision.toLowerCase()}.',
      );
    } on AppException catch (e) {
      return (ok: false, message: e.message);
    } catch (e) {
      return (ok: false, message: 'Failed to process leave: $e');
    } finally {
      processingIds.remove(request.id);
    }
  }

  void seedForTesting({
    List<LeaveRequest>? requests,
    bool loading = false,
    String? error,
  }) {
    if (requests != null) allRequests.assignAll(requests);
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
