import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../core/services/firestore_service.dart';
import '../core/utils/string_utils.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final String phoneNumber;
  final String employeeId;
  final String department;
  final String designation;
  final String joiningDate;
  final String birthday;
  final String? avatarPath;
  final String initials;
  final String role; // 'admin', 'manager', 'employee' (fail-closed default: 'employee')
  final bool faceRegistered;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.employeeId,
    required this.department,
    required this.designation,
    required this.joiningDate,
    this.birthday = 'N/A',
    this.avatarPath,
    required this.initials,
    this.role = AppConstants.roleEmployee,
    this.faceRegistered = false,
    this.createdAt,
    this.updatedAt,
  });

  bool get isAdmin => role.toLowerCase() == 'admin' || role.toLowerCase() == 'super_admin';
  bool get isManager => role.toLowerCase() == 'manager';
  bool get isEmployee => role.toLowerCase() == 'employee';
  bool get hasAdminAccess => isAdmin || isManager;

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phoneNumber,
    String? employeeId,
    String? department,
    String? designation,
    String? joiningDate,
    String? birthday,
    String? avatarPath,
    String? initials,
    String? role,
    bool? faceRegistered,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      employeeId: employeeId ?? this.employeeId,
      department: department ?? this.department,
      designation: designation ?? this.designation,
      joiningDate: joiningDate ?? this.joiningDate,
      birthday: birthday ?? this.birthday,
      avatarPath: avatarPath ?? this.avatarPath,
      initials: initials ?? this.initials,
      role: role ?? this.role,
      faceRegistered: faceRegistered ?? this.faceRegistered,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': id,
      'Username': name,
      'name': name,
      'EmailAddress': email,
      'email': email,
      'MobileNumber': phoneNumber,
      'phone': phoneNumber,
      'empId': employeeId,
      'employeeId': employeeId,
      'Department': department,
      'department': department,
      'Designation': designation,
      'designation': designation,
      'joiningDate': joiningDate,
      'birthday': birthday,
      'photoUrl': avatarPath,
      'photoURL': avatarPath,
      'profileImage': avatarPath,
      'profile_image': avatarPath,
      'profilePicture': avatarPath,
      'profile_picture': avatarPath,
      'avatarPath': avatarPath,
      'avatarUrl': avatarPath,
      'imageUrl': avatarPath,
      'role': role,
      'faceRegistered': faceRegistered,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toJson() => {
        'uid': id,
        'name': name,
        'email': email,
        'phoneNumber': phoneNumber,
        'employeeId': employeeId,
        'department': department,
        'designation': designation,
        'joiningDate': joiningDate,
        'birthday': birthday,
        'avatarPath': avatarPath,
        'initials': initials,
        'role': role,
        'faceRegistered': faceRegistered,
        'createdAt': createdAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory UserModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return UserModel.fromMap(data, doc.id);
  }

  factory UserModel.fromMap(Map<String, dynamic> data, [String? docId]) {
    final name = (data['Username'] ?? data['name'] ?? data['fullName'] ?? 'User').toString().trim();
    final email = (data['EmailAddress'] ?? data['email'] ?? '').toString().trim();
    final phone = (data['MobileNumber'] ?? data['phoneNumber'] ?? data['phone'] ?? '').toString().trim();
    final empId = (data['empId'] ?? data['employeeId'] ?? '').toString().trim();
    final dept = (data['Department'] ?? data['department'] ?? 'General').toString().trim();
    final desig = (data['Designation'] ?? data['designation'] ?? 'Staff').toString().trim();

    String parseDateField(dynamic val) {
      if (val == null) return 'N/A';
      if (val is Timestamp) {
        final d = val.toDate();
        return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      }
      if (val is String && val.trim().isNotEmpty) return val.trim();
      return 'N/A';
    }

    final joiningDate = parseDateField(data['joiningDate'] ?? data['JoiningDate']);
    final birthday = parseDateField(data['birthday'] ?? data['Birthday'] ?? data['dateOfBirth']);
    final photo = (data['photoUrl'] ??
            data['photoURL'] ??
            data['profileImage'] ??
            data['profile_image'] ??
            data['profilePicture'] ??
            data['profile_picture'] ??
            data['profilePic'] ??
            data['avatarPath'] ??
            data['avatarUrl'] ??
            data['imageUrl'] ??
            data['image'])
        ?.toString();
    // Security: fail closed — missing or blank role NEVER grants admin access.
    final rawRole = (data['role'] ?? AppConstants.roleEmployee).toString().toLowerCase().trim();
    final role = rawRole.isNotEmpty ? rawRole : AppConstants.roleEmployee;
    final faceRegistered = data['faceRegistered'] == true || data['hasRegisteredFace'] == true;

    final createdAt = FirestoreService.parseDateTime(data['createdAt']);
    final updatedAt = FirestoreService.parseDateTime(data['updatedAt']);

    return UserModel(
      id: docId ?? (data['uid'] ?? data['id'] ?? '').toString(),
      name: name.isNotEmpty ? name : 'User',
      email: email,
      phoneNumber: phone,
      employeeId: empId,
      department: dept.isNotEmpty ? dept : 'General',
      designation: desig.isNotEmpty ? desig : 'Staff',
      joiningDate: joiningDate,
      birthday: birthday,
      avatarPath: photo,
      initials: generateInitials(name),
      role: role,
      faceRegistered: faceRegistered,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel.fromMap(json);

  static String generateInitials(String name) => StringUtils.generateInitials(name);
}
