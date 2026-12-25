import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:googleapis_auth/auth_io.dart';

/// Direct FCM v1 push notification dispatcher using Service Account credentials.
/// Enables reliable device-to-device push notifications on the Firebase Free (Spark) tier
/// without needing Cloud Functions or a Blaze billing plan.
class FcmSenderService {
  FcmSenderService._internal();
  static final FcmSenderService instance = FcmSenderService._internal();

  static const String _projectId = 'dotshot-digital-attendance';
  static const String _fcmUrl =
      'https://fcm.googleapis.com/v1/projects/$_projectId/messages:send';

  static const Map<String, dynamic> _serviceAccountJson = {
    "type": "service_account",
    "project_id": "dotshot-digital-attendance",
    "private_key_id": "f589ec32461ffcfff8cac09e9671b937ed285442",
    "private_key":
        "-----BEGIN PRIVATE KEY-----\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC5fq6m7S5OwHqu\ngAWIadTcGPz5xwvc8BGq75RlB865YZ9Uai12TUYHE8rSKvoDqWpYTdHMeFRbGGko\nJiainXmsMuhkGnoMhQYTEENtWskjwosoKQSfknLcM/rLGBUiO6O+Npv5f741P8mc\nNJEJqqjJO7POk8AuwbDNldBEK2/oVjaN+B+qfX6hTVikv9L2dZG2+6SmC8a153xt\nv7KbRJ1q1SyrTVdRhvhGaswR9nW/JgtPeH8+F9Ae0RzGpalThuZpgUfPdF4eAnWT\nM0cU0TuR0iOPJLyG1z/JPDHDz13UTdhp/WObHbddTMjBY8hTPSpLLdJUbQpVqczM\nFjs8yDzPAgMBAAECggEAG43E1cjvkwUmdBtSNxQ5aURQ961ohrYmebTC30sMmx70\nMu7et+78kvqOqy91Gewlft54Zp4NMcbrf+pC3O71bu3U9WG1dXyhDV3iFjFhJW21\njA6jwCxZ4XnbLCX0pbQkO5ITEzm1gGVsRkbMsJnoHpQ+vlXWO1vMLo2tdSLaqbE8\nBVyd2vRdkdV+0oyn8VY89GBLGPwGJhlm61h+AAwGI73N5om3oKoX0mx7SuhD42CE\nzN94ceG84B7YOaCdeCQQvVLTl8zvYboEEBbM0S2i5HC6jxLnCX6MFNmGyvdSXnuu\nr4iocuhyL+yc/KAEdPrMOJ2mJiq26kJuuDlinNNhiQKBgQDbtcQe9lqKCmTm46Aq\nd91FYE3HvDDuanrKX952iv+WVMgrFbQp6FcVW7iojrX1onOZ9Q8fAAEl1cfKVqa7\nI4TyFeGbp/hnitNnlKUxFRFCXengtZ4x3Y5crHxHPXjv/9JZX1KM9ikDhge9OyeO\nzqh/5vCmYZtXX4ioHiI7EgZTawKBgQDYIijSJKewL6NzTgJ7ZUQqtwz3XF/gkyyc\nDOVhZBO+EN8uH0x9ylXEc5Ak8uTPAxl4IKFaht+bHaCtfbob5dzaSFPVolsI4u6H\nFrL7n7OqJwFmpRqQVLmUlFTzKdk4iAk7X8gAi/NHrBG3Q09C7qfUqoHxtK7n+gMj\nnECpCjp5LQKBgG9DxLc9YSqJCwJWghUfsKHinGErL8h9igOUu09jIv5Znykai6ux\navB5C7Ho28MyasKr9OVpFiu38L7KVRNucHQ8mo0+ajDdgCPzhhiuJ5hpgPh4YU21\netP50dIuEmHQNxFlkaOrQaf0J1UwcN8ETxa+uF46DfYYfldNM16gyS1TAoGAH0by\nOVbsnWaHdMw5N7oz3yqWScWoaktiDUMgfrOI19yBL59/5kQ9nSxME8zCp+J+8Q9n\nyj3yZfQnqHOlVxwwlbYZy7SvD94nPo1eYWN/EISMg1opOfHI2WON15KayL+G9nyp\n6MpX7mtMNQUcl0cKKpByNZQ8K33WrnSSNuQwChECgYEAs6OrqlKa3cxMi4/M07CH\nAakNbG09MgnAlDLOuGjk58NosqR0RZtgVBQMK7eYN+3bj+aulHSo1z+MIpsTxksu\nmltS65bFEsMS5KuQORixBopnhkec4d/RphXgTZTdTM9F25o+d8Y4D0Kc+eOQQsXu\nz89C6Kn1J4tsMBQwK2S9nk4=\n-----END PRIVATE KEY-----\n",
    "client_email":
        "firebase-adminsdk-fbsvc@dotshot-digital-attendance.iam.gserviceaccount.com",
    "client_id": "103429807352317657900",
    "auth_uri": "https://accounts.google.com/o/oauth2/auth",
    "token_uri": "https://oauth2.googleapis.com/token",
  };

  AuthClient? _authenticatedClient;
  DateTime? _tokenExpiry;

  /// Get authenticated HTTP client with auto-refreshing OAuth2 credentials
  Future<AuthClient?> _getClient() async {
    try {
      if (_authenticatedClient != null &&
          _tokenExpiry != null &&
          DateTime.now().isBefore(_tokenExpiry!.subtract(const Duration(minutes: 5)))) {
        return _authenticatedClient;
      }

      final credentials = ServiceAccountCredentials.fromJson(_serviceAccountJson);
      final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
      _authenticatedClient = await clientViaServiceAccount(credentials, scopes);
      _tokenExpiry = DateTime.now().add(const Duration(minutes: 55));
      return _authenticatedClient;
    } catch (e) {
      debugPrint('[FCM-SENDER] Error authenticating with Service Account: $e');
      return null;
    }
  }

  /// Send FCM v1 push notification to a specific device token
  Future<bool> sendToToken({
    required String targetToken,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
  }) async {
    if (targetToken.trim().isEmpty) return false;

    try {
      final client = await _getClient();
      if (client == null) {
        debugPrint('[FCM-SENDER] Could not obtain OAuth2 client');
        return false;
      }

      final stringData = <String, String>{
        'title': title,
        'body': body,
        'click_action': 'FLUTTER_NOTIFICATION_CLICK',
      };
      if (data != null) {
        data.forEach((k, v) {
          stringData[k] = v.toString();
        });
      }

      final payload = {
        'message': {
          'token': targetToken.trim(),
          'notification': {
            'title': title,
            'body': body,
          },
          'data': stringData,
          'android': {
            'priority': 'HIGH',
            'notification': {
              'channel_id': channelId,
              'sound': 'default',
              'priority': 'MAX',
              'default_sound': true,
              'default_vibrate_timings': true,
              'notification_priority': 'PRIORITY_MAX',
              'visibility': 'PUBLIC',
              'click_action': 'FLUTTER_NOTIFICATION_CLICK',
            },
          },
        },
      };

      final response = await client.post(
        Uri.parse(_fcmUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        debugPrint('[FCM-SENDER] Successfully delivered push to token (${response.statusCode})');
        return true;
      } else {
        debugPrint('[FCM-SENDER] Failed to deliver push: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('[FCM-SENDER] Exception sending push to token: $e');
      return false;
    }
  }

  /// Send FCM push notification to a specific user across all their registered devices
  Future<void> sendToUser({
    required String targetUserId,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
  }) async {
    if (targetUserId.trim().isEmpty) return;

    try {
      final fs = FirebaseFirestore.instance;
      final tokens = <String>{};

      // 1. Fetch from users/{userId} doc
      final userDoc = await fs.collection('users').doc(targetUserId.trim()).get();
      if (userDoc.exists) {
        final fcmTok = userDoc.data()?['fcmToken']?.toString();
        if (fcmTok != null && fcmTok.trim().length > 10) {
          tokens.add(fcmTok.trim());
        }
      }

      // 2. Fetch from users/{userId}/fcm_tokens subcollection
      final subTokens = await fs
          .collection('users')
          .doc(targetUserId.trim())
          .collection('fcm_tokens')
          .get();
      for (final doc in subTokens.docs) {
        final t = doc.data()['token']?.toString();
        if (t != null && t.trim().length > 10) {
          tokens.add(t.trim());
        }
      }

      debugPrint('[FCM-SENDER] Found ${tokens.length} tokens for user $targetUserId. Sending push...');

      for (final tok in tokens) {
        await sendToToken(
          targetToken: tok,
          title: title,
          body: body,
          channelId: channelId,
          data: data,
        );
      }
    } catch (e) {
      debugPrint('[FCM-SENDER] Error sending push to user $targetUserId: $e');
    }
  }

  /// Send FCM push notification to all registered Admin devices
  Future<void> sendToAllAdmins({
    required String title,
    required String body,
    String channelId = 'admin_notifications',
    Map<String, dynamic>? data,
  }) async {
    try {
      final fs = FirebaseFirestore.instance;
      final adminTokens = <String>{};

      // 1. Fetch from admin_tokens collection
      final globalSnap = await fs.collection('admin_tokens').get();
      for (final doc in globalSnap.docs) {
        final t = doc.data()['token']?.toString();
        if (t != null && t.trim().length > 10) {
          adminTokens.add(t.trim());
        }
      }

      // 2. Fetch from admin_users/{adminUid}/fcm_tokens
      final adminUsersSnap = await fs.collection('admin_users').get();
      for (final uDoc in adminUsersSnap.docs) {
        final tSnap = await uDoc.reference.collection('fcm_tokens').get();
        for (final doc in tSnap.docs) {
          final t = doc.data()['token']?.toString();
          if (t != null && t.trim().length > 10) {
            adminTokens.add(t.trim());
          }
        }
      }

      debugPrint('[FCM-SENDER] Dispatching background push to ${adminTokens.length} admin devices...');

      for (final tok in adminTokens) {
        await sendToToken(
          targetToken: tok,
          title: title,
          body: body,
          channelId: channelId,
          data: data,
        );
      }
    } catch (e) {
      debugPrint('[FCM-SENDER] Error sending push to admins: $e');
    }
  }
}
