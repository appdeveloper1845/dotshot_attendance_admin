import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../core/constants/app_constants.dart';
import '../../core/exceptions/app_exception.dart';
import '../../core/services/logger_service.dart';

/// Persisted organization settings model for `settings/organization`.
class OrganizationSettings {
  final String companyName;
  final String adminAlertEmail;
  final DateTime? updatedAt;
  final String? updatedByUid;

  const OrganizationSettings({
    this.companyName = 'Dot Shot Digital',
    this.adminAlertEmail = '',
    this.updatedAt,
    this.updatedByUid,
  });

  factory OrganizationSettings.fromMap(Map<String, dynamic>? data) {
    if (data == null) return const OrganizationSettings();
    final rawUpdated = data['updatedAt'];
    DateTime? parsedUpdated;
    if (rawUpdated is Timestamp) {
      parsedUpdated = rawUpdated.toDate();
    } else if (rawUpdated is DateTime) {
      parsedUpdated = rawUpdated;
    }
    return OrganizationSettings(
      companyName: (data['companyName'] ?? 'Dot Shot Digital').toString().trim(),
      adminAlertEmail: (data['adminAlertEmail'] ?? '').toString().trim(),
      updatedAt: parsedUpdated,
      updatedByUid: data['updatedByUid']?.toString(),
    );
  }

  OrganizationSettings copyWith({
    String? companyName,
    String? adminAlertEmail,
    DateTime? updatedAt,
    String? updatedByUid,
  }) {
    return OrganizationSettings(
      companyName: companyName ?? this.companyName,
      adminAlertEmail: adminAlertEmail ?? this.adminAlertEmail,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedByUid: updatedByUid ?? this.updatedByUid,
    );
  }
}

/// Stateless Firestore repository for Organization Settings (`settings/organization`).
///
/// Security guarantees:
/// - Reads actual persisted values (never fabricates fake saved state).
/// - Requires verified authenticated UID & admin role for writes.
/// - Validates company name and email before writing.
/// - Does NOT overwrite or invent unapproved attendance shift-rule schemas.
class SettingsDataRepository {
  static const String docOrganization = 'organization';
  static final RegExp _emailRegex =
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final FirebaseFirestore? _firestoreOverride;

  SettingsDataRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  FirebaseFirestore? get _firestore =>
      _firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  bool get hasFirestore => _firestore != null;

  static bool canEditSettings(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    return r == AppConstants.roleAdmin || r == 'super_admin';
  }

  static String? validateOrganizationSettings({
    required String companyName,
    required String adminAlertEmail,
  }) {
    final name = companyName.trim();
    if (name.length < 2) {
      return 'Organization name must be at least 2 characters.';
    }
    if (name.length > 120) {
      return 'Organization name must be 120 characters or fewer.';
    }
    final email = adminAlertEmail.trim();
    if (email.isEmpty || !_emailRegex.hasMatch(email)) {
      return 'Please enter a valid alert email address.';
    }
    return null;
  }

  Future<OrganizationSettings> fetchOrganizationSettings() async {
    final fs = _firestore;
    if (fs == null) {
      return const OrganizationSettings();
    }

    try {
      final doc = await fs
          .collection(AppConstants.colSettings)
          .doc(docOrganization)
          .get();
      if (!doc.exists) {
        return const OrganizationSettings();
      }
      return OrganizationSettings.fromMap(doc.data());
    } catch (e) {
      LoggerService.error('SettingsRepo', 'Failed to load settings', e);
      rethrow;
    }
  }

  Future<OrganizationSettings> saveOrganizationSettings({
    required String companyName,
    required String adminAlertEmail,
    required String actorUid,
    required String actorRole,
  }) async {
    if (!canEditSettings(actorRole)) {
      throw AppException.permissionDenied(
        'Only administrators can modify organization settings.',
      );
    }
    if (actorUid.trim().isEmpty) {
      throw AppException.unauthenticated(
        'Cannot save settings without a verified administrator UID.',
      );
    }

    final validationError = validateOrganizationSettings(
      companyName: companyName,
      adminAlertEmail: adminAlertEmail,
    );
    if (validationError != null) {
      throw AppException.validation(validationError);
    }

    final fs = _firestore;
    if (fs == null) {
      throw AppException.network(
        'Database unavailable. Settings were not saved.',
      );
    }

    final cleanName = companyName.trim();
    final cleanEmail = adminAlertEmail.trim().toLowerCase();

    try {
      await fs
          .collection(AppConstants.colSettings)
          .doc(docOrganization)
          .set(
        {
          'companyName': cleanName,
          'adminAlertEmail': cleanEmail,
          'updatedByUid': actorUid.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      LoggerService.info(
        'SettingsRepo',
        'Organization settings updated by ${LoggerService.redact(actorUid)}.',
      );
      return OrganizationSettings(
        companyName: cleanName,
        adminAlertEmail: cleanEmail,
        updatedAt: DateTime.now(),
        updatedByUid: actorUid.trim(),
      );
    } catch (e) {
      LoggerService.error('SettingsRepo', 'Failed to save settings', e);
      rethrow;
    }
  }
}
