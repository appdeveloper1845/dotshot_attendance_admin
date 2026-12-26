import 'package:cloud_firestore/cloud_firestore.dart';

/// Utilities for safe chunked Firestore WriteBatch execution.
/// Firestore enforces a hard limit of 500 operations per WriteBatch; we chunk at 450
/// for headroom.
class BatchUtils {
  BatchUtils._();

  static const int maxBatchSize = 450;

  /// Commits a list of mutation callbacks across chunked WriteBatch instances.
  static Future<int> commitChunked(
    FirebaseFirestore firestore,
    List<void Function(WriteBatch batch)> operations, {
    int chunkSize = maxBatchSize,
  }) async {
    if (operations.isEmpty) return 0;
    final effectiveSize = chunkSize.clamp(1, 499);
    int committed = 0;

    for (int i = 0; i < operations.length; i += effectiveSize) {
      final end = (i + effectiveSize < operations.length)
          ? i + effectiveSize
          : operations.length;
      final batch = firestore.batch();
      for (int j = i; j < end; j++) {
        operations[j](batch);
      }
      await batch.commit();
      committed += (end - i);
    }

    return committed;
  }
}
