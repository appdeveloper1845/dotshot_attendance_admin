import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  /// Default storage instance from Firebase app
  FirebaseStorage? get storage {
    if (Firebase.apps.isEmpty) return null;
    return FirebaseStorage.instance;
  }

  /// Resolve candidate FirebaseStorage instances to handle different bucket naming conventions
  /// (e.g. default instance, gs://, .firebasestorage.app, .appspot.com).
  List<FirebaseStorage> _getStorageInstances() {
    if (Firebase.apps.isEmpty) return [];
    final instances = <FirebaseStorage>[];

    // 1. Primary default instance configured with FirebaseOptions
    try {
      instances.add(FirebaseStorage.instance);
    } catch (_) {}

    // 2. gs:// URI format with configured bucket
    try {
      instances.add(FirebaseStorage.instanceFor(
        bucket: 'gs://${AppConstants.firebaseStorageBucket}',
      ));
    } catch (_) {}

    // 3. gs:// URI format with project default .appspot.com
    try {
      instances.add(FirebaseStorage.instanceFor(
        bucket: 'gs://${AppConstants.firebaseProjectId}.appspot.com',
      ));
    } catch (_) {}

    // 4. Raw host with .appspot.com
    try {
      instances.add(FirebaseStorage.instanceFor(
        bucket: '${AppConstants.firebaseProjectId}.appspot.com',
      ));
    } catch (_) {}

    return instances;
  }

  /// Upload employee profile picture and return download URL.
  /// If Firebase Storage bucket throws object-not-found or is unprovisioned,
  /// falls back to a high-fidelity data URL to ensure seamless cross-device sync.
  Future<String?> uploadProfileImage({
    required String uid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = '${uid}_$timestamp.jpg';

    final metadata = SettableMetadata(
      contentType: contentType,
      customMetadata: {
        'uploadedBy': 'AdminPanel',
        'uid': uid,
        'uploadedAt': DateTime.now().toIso8601String(),
      },
    );

    final storageInstances = _getStorageInstances();
    dynamic lastError;

    for (final st in storageInstances) {
      try {
        final ref = st
            .ref()
            .child(AppConstants.storageProfileImages)
            .child(fileName);

        final uploadTask = ref.putData(bytes, metadata);
        final snapshot = await uploadTask;

        if (snapshot.state == TaskState.success || snapshot.bytesTransferred > 0) {
          // Retry getDownloadURL up to 3 times with short delay to avoid timing race conditions
          String? downloadUrl;
          for (int attempt = 0; attempt < 3; attempt++) {
            try {
              downloadUrl = await ref.getDownloadURL();
              if (downloadUrl.isNotEmpty) break;
            } catch (err) {
              if (attempt == 2) rethrow;
              await Future.delayed(const Duration(milliseconds: 300));
            }
          }

          if (downloadUrl != null && downloadUrl.isNotEmpty) {
            debugPrint('[StorageService] Profile image uploaded successfully to Firebase Storage: $downloadUrl');
            return downloadUrl;
          }
        }
      } catch (e) {
        debugPrint('[StorageService] Upload attempt failed for bucket (${st.bucket}): $e');
        lastError = e;
      }
    }

    // Fallback: If Firebase Storage is not activated in Firebase Console or throws object-not-found,
    // generate an inline base64 data URL so image synchronizes across all devices via Firestore without error.
    debugPrint('[StorageService] Firebase Storage failed ($lastError). Using synchronized Data URL fallback.');
    try {
      final base64String = base64Encode(bytes);
      final dataUrl = 'data:$contentType;base64,$base64String';
      return dataUrl;
    } catch (e) {
      if (lastError != null) throw lastError;
      rethrow;
    }
  }

  /// Upload chat attachment and return download URL
  Future<String?> uploadChatAttachment({
    required String employeeUid,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    try {
      final st = storage;
      if (st == null) return null;

      final timeId = DateTime.now().millisecondsSinceEpoch;
      final ref = st
          .ref()
          .child(AppConstants.storageChatAttachments)
          .child(employeeUid)
          .child('${timeId}_$fileName');

      final metadata = SettableMetadata(
        contentType: contentType,
        customMetadata: {'uploadedBy': 'AdminPanel'},
      );

      final task = await ref.putData(bytes, metadata);
      return await task.ref.getDownloadURL();
    } catch (e) {
      debugPrint('[StorageService] Error uploading chat attachment: $e');
      rethrow;
    }
  }

  /// Upload exported attendance CSV string/bytes and return download URL
  Future<String?> uploadExportCsv({
    required String fileName,
    required Uint8List csvBytes,
  }) async {
    try {
      final st = storage;
      if (st == null) return null;

      final now = DateTime.now();
      final monthDir = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final ref = st
          .ref()
          .child(AppConstants.storageExports)
          .child(monthDir)
          .child(fileName);

      final metadata = SettableMetadata(
        contentType: 'text/csv',
        customMetadata: {'generatedAt': now.toIso8601String()},
      );

      final task = await ref.putData(csvBytes, metadata);
      return await task.ref.getDownloadURL();
    } catch (e) {
      debugPrint('[StorageService] Error uploading export CSV: $e');
      return null;
    }
  }
}
