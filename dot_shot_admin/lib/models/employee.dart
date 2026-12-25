import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/services/firestore_service.dart';

class Employee {
  final String id; // Employee ID e.g. DDVP203 or EMP-XXXXXX
  final String uid; // Firebase Auth UID
  final String name;
  final String email;
  final String phoneNumber;
  final String department;
  final String designation;
  final String joiningDate;
  final String birthday;
  final String? photoUrl;
  final String role; // 'employee', 'manager', 'admin'
  final String faceIdStatus; // 'Registered', 'Pending'
  final bool faceRegistered;
  final String status; // 'Active', 'Inactive'
  final String initials;
  final String? fcmToken;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? updatedBy;
  final String? updatedByRole;

  const Employee({
    required this.id,
    this.uid = '',
    required this.name,
    required this.email,
    this.phoneNumber = '',
    required this.department,
    this.designation = 'Staff',
    this.joiningDate = 'N/A',
    this.birthday = 'N/A',
    this.photoUrl,
    this.role = 'employee',
    required this.faceIdStatus,
    this.faceRegistered = false,
    this.status = 'Active',
    required this.initials,
    this.fcmToken,
    this.createdAt,
    this.updatedAt,
    this.updatedBy,
    this.updatedByRole,
  });

  /// Utility to strip out employee IDs / codes (such as DDRP199, DDD0936, EMP001, etc.)
  /// from employee names while preserving the pure display name.
  static String cleanNameOf(String rawName) {
    if (rawName.trim().isEmpty) return rawName;
    var cleaned = rawName.trim();

    // 1. Remove parenthesized codes like (DDRP199), (DDD0936), (EMP001), (EMP-01), (1234), etc.
    cleaned = cleaned.replaceAll(RegExp(r'\s*\([A-Za-z0-9_\-\s]+\)\s*'), ' ');

    // 2. Remove bracketed codes like [DDRP199]
    cleaned = cleaned.replaceAll(RegExp(r'\s*\[[A-Za-z0-9_\-\s]+\]\s*'), ' ');

    // 3. Remove trailing dash/slash with code e.g. " - DDRP199" or " / DDRP199"
    cleaned = cleaned.replaceAll(RegExp(r'\s*[-/]\s*[A-Za-z0-9_\-]{3,}\s*$'), ' ');

    // Normalize multiple whitespaces
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

    // If cleaning emptied the name entirely (e.g. rawName was only an ID), return original
    if (cleaned.isEmpty) {
      return rawName.trim();
    }
    return cleaned;
  }

  String get cleanName => cleanNameOf(name);

  bool get isActive => status.toLowerCase() == 'active';
  bool get isFaceRegistered => faceRegistered || faceIdStatus.toLowerCase() == 'registered';
  bool get isAdmin =>
      role.toLowerCase().trim() == 'admin' ||
      role.toLowerCase().trim() == 'super_admin' ||
      role.toLowerCase().trim() == 'administrator';
  bool get isEmployee => !isAdmin;
  bool get wasUpdatedByAdmin {
    final r = (updatedByRole ?? '').toLowerCase().trim();
    if (r == 'admin' || r == 'super_admin' || r == 'administrator') return true;
    final b = (updatedBy ?? '').toLowerCase().trim();
    if (b == 'admin' || b == 'super_admin' || b == 'administrator') return true;
    return false;
  }

  Employee copyWith({
    String? id,
    String? uid,
    String? name,
    String? email,
    String? phoneNumber,
    String? department,
    String? designation,
    String? joiningDate,
    String? birthday,
    String? photoUrl,
    String? role,
    String? faceIdStatus,
    bool? faceRegistered,
    String? status,
    String? initials,
    String? fcmToken,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
    String? updatedByRole,
  }) {
    return Employee(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      department: department ?? this.department,
      designation: designation ?? this.designation,
      joiningDate: joiningDate ?? this.joiningDate,
      birthday: birthday ?? this.birthday,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      faceIdStatus: faceIdStatus ?? this.faceIdStatus,
      faceRegistered: faceRegistered ?? this.faceRegistered,
      status: status ?? this.status,
      initials: initials ?? this.initials,
      fcmToken: fcmToken ?? this.fcmToken,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedByRole: updatedByRole ?? this.updatedByRole,
    );
  }

  static String extractDisplayName(Map<String, dynamic> data, {String defaultName = 'Employee'}) {
    final candidates = [
      data['Username'],
      data['username'],
      data['userName'],
      data['name'],
      data['fullName'],
      data['full_name'],
      data['displayName'],
      data['display_name'],
      data['employeeName'],
      data['employee_name'],
      data['empName'],
      data['Name'],
      data['user_name'],
    ];
    for (final c in candidates) {
      if (c != null) {
        final s = c.toString().trim();
        if (s.isNotEmpty &&
            s.toLowerCase() != 'employee' &&
            s.toLowerCase() != 'user' &&
            s.toLowerCase() != 'null') {
          return s;
        }
      }
    }
    final first = (data['firstName'] ?? data['first_name'] ?? '').toString().trim();
    final last = (data['lastName'] ?? data['last_name'] ?? '').toString().trim();
    if (first.isNotEmpty || last.isNotEmpty) {
      return '$first $last'.trim();
    }
    final emailName = (data['email'] ?? data['EmailAddress'] ?? '').toString().split('@').first.trim();
    if (emailName.isNotEmpty) {
      return emailName;
    }
    return defaultName;
  }

  factory Employee.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final docId = doc.id;

    final rawName = extractDisplayName(data);
    final rawEmail = (data['EmailAddress'] ??
            data['emailAddress'] ??
            data['email'] ??
            data['Email'] ??
            data['mail'] ??
            '')
        .toString()
        .trim();
    final rawPhone = (data['MobileNumber'] ??
            data['mobileNumber'] ??
            data['mobile'] ??
            data['phoneNumber'] ??
            data['phone'] ??
            data['Phone'] ??
            '')
        .toString()
        .trim();
    final rawEmpId = (data['empId'] ??
            data['employeeId'] ??
            data['EmpId'] ??
            data['employee_id'] ??
            data['id'] ??
            docId)
        .toString()
        .trim();
    final rawDept = (data['Department'] ??
            data['department'] ??
            data['dept'] ??
            'General')
        .toString()
        .trim();
    final rawDesig = (data['Designation'] ??
            data['designation'] ??
            data['role'] ??
            data['position'] ??
            data['title'] ??
            'Staff')
        .toString()
        .trim();

    String formatDate(dynamic val) {
      if (val == null) return 'N/A';
      if (val is Timestamp) {
        final d = val.toDate();
        return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      }
      if (val is DateTime) {
        return '${val.day.toString().padLeft(2, '0')}/${val.month.toString().padLeft(2, '0')}/${val.year}';
      }
      if (val is int) {
        final d = DateTime.fromMillisecondsSinceEpoch(val);
        return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      }
      if (val is String && val.trim().isNotEmpty) return val.trim();
      return 'N/A';
    }

    final joiningDate = formatDate(data['joiningDate'] ??
        data['JoiningDate'] ??
        data['joining_date'] ??
        data['joinDate']);
    final birthday = formatDate(data['birthday'] ??
        data['Birthday'] ??
        data['dateOfBirth'] ??
        data['dob']);
    final rawPhoto = (data['photoUrl'] ??
            data['photoURL'] ??
            data['profileImage'] ??
            data['profile_image'] ??
            data['profilePicture'] ??
            data['profile_picture'] ??
            data['profilePic'] ??
            data['profilePicUrl'] ??
            data['avatarPath'] ??
            data['avatarUrl'] ??
            data['avatar'] ??
            data['imageUrl'] ??
            data['image'] ??
            data['photo'])
        ?.toString()
        .trim();
    final photo = (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null;
    final role = (data['role'] ?? data['userRole'] ?? 'employee')
        .toString()
        .toLowerCase()
        .trim();

    final hasFaceEmbedding = data['faceEmbedding'] != null &&
        (data['faceEmbedding'] is List && (data['faceEmbedding'] as List).isNotEmpty);
    final isFaceReg = data['faceRegistered'] == true ||
        data['hasRegisteredFace'] == true ||
        data['isFaceRegistered'] == true ||
        data['faceIdStatus']?.toString().toLowerCase() == 'registered' ||
        hasFaceEmbedding;
    final faceStatus = isFaceReg ? 'Registered' : 'Pending';
    final userStatus = (data['status'] ?? data['userStatus'] ?? 'Active').toString().trim();

    final createdAt = FirestoreService.parseDateTime(data['createdAt']);
    final updatedAt = FirestoreService.parseDateTime(data['updatedAt']);

    final updatedBy = data['updatedBy']?.toString() ??
        data['lastUpdatedBy']?.toString() ??
        data['updated_by']?.toString() ??
        data['modifiedBy']?.toString();
    final updatedByRole = data['updatedByRole']?.toString() ??
        data['lastUpdatedByRole']?.toString() ??
        data['updated_by_role']?.toString() ??
        data['updaterRole']?.toString();

    return Employee(
      id: rawEmpId.isNotEmpty ? rawEmpId : docId,
      uid: docId,
      name: rawName.isNotEmpty ? rawName : 'Employee',
      email: rawEmail,
      phoneNumber: rawPhone,
      department: rawDept.isNotEmpty ? rawDept : 'General',
      designation: rawDesig.isNotEmpty ? rawDesig : 'Staff',
      joiningDate: joiningDate,
      birthday: birthday,
      photoUrl: photo,
      role: role.isNotEmpty ? role : 'employee',
      faceIdStatus: faceStatus,
      faceRegistered: isFaceReg,
      status: userStatus.isNotEmpty ? userStatus : 'Active',
      initials: generateInitials(rawName),
      fcmToken: data['fcmToken']?.toString(),
      createdAt: createdAt,
      updatedAt: updatedAt,
      updatedBy: updatedBy,
      updatedByRole: updatedByRole,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'empId': id,
      'employeeId': id,
      'Username': name,
      'name': name,
      'employeeName': name,
      'displayName': name,
      'EmailAddress': email,
      'email': email,
      'MobileNumber': phoneNumber,
      'phone': phoneNumber,
      'Department': department,
      'department': department,
      'Designation': designation,
      'designation': designation,
      'joiningDate': joiningDate,
      'birthday': birthday,
      'photoUrl': photoUrl,
      'photoURL': photoUrl,
      'profileImage': photoUrl,
      'profile_image': photoUrl,
      'profilePicture': photoUrl,
      'profile_picture': photoUrl,
      'avatarPath': photoUrl,
      'avatarUrl': photoUrl,

      'imageUrl': photoUrl,
      'role': role,
      'faceRegistered': faceRegistered,
      'status': status,
      if (updatedBy != null) 'updatedBy': updatedBy,
      if (updatedByRole != null) 'updatedByRole': updatedByRole,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static String generateInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'EM';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  }
}
