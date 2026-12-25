import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../firebase_options.dart';
import '../../models/app_notification.dart';
import '../constants/app_constants.dart';
import 'platform_notification/platform_notification.dart';

/// Dedicated Android Notification Channels
const String kAdminChannelId = 'admin_notifications';
const String kAdminChannelName = 'Admin Notifications';
const String kAdminChannelDescription =
    'High-priority notifications with sound for DOTSHOT Admin Panel';

const String kAttendanceChannelId = 'attendance_notifications';
const String kAttendanceChannelName = 'Attendance Notifications';
const String kAttendanceChannelDescription =
    'High-priority notifications with sound for DOTSHOT Attendance';

/// Top-level background message handler for Firebase Messaging.
/// Runs in a separate Dart isolate — must initialize all dependencies locally.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    debugPrint(
      '[ADMIN-NOTIFICATION] Background notification received: id=${message.messageId}, title=${message.notification?.title}',
    );

    // For messages with a notification payload, Android displays them automatically
    // via the system tray using the default channel. Only data-only messages need
    // manual display here.
    if (message.notification == null && message.data.isNotEmpty) {
      final title = message.data['title']?.toString() ?? 'Attendance Alert';
      final body =
          message.data['message']?.toString() ??
          message.data['body']?.toString() ??
          'New update in Attendance System';

      // Initialize the plugin in this background isolate before using it
      final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
      const androidInitSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(
        android: androidInitSettings,
      );
      await flutterLocalNotificationsPlugin.initialize(initSettings);

      const androidDetails = AndroidNotificationDetails(
        kAdminChannelId,
        kAdminChannelName,
        channelDescription: kAdminChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
      );
      const notifDetails = NotificationDetails(android: androidDetails);
      final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);
      await flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        notifDetails,
        payload: jsonEncode(message.data),
      );
      debugPrint(
        '[ADMIN-NOTIFICATION] Background notification displayed: id=$id, title=$title',
      );
    }
  } catch (e) {
    debugPrint('[ADMIN-NOTIFICATION] Background handler error: $e');
  }
}

class AdminNotificationService {
  static final AdminNotificationService _instance =
      AdminNotificationService._internal();

  factory AdminNotificationService() => _instance;

  AdminNotificationService._internal();

  FirebaseFirestore? get _firestore =>
      Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null;

  FirebaseMessaging? get _messaging =>
      Firebase.apps.isNotEmpty ? FirebaseMessaging.instance : null;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  final StreamController<AppNotification> _foregroundNotificationController =
      StreamController<AppNotification>.broadcast();

  /// Stream of real-time notifications for in-app floating banner popup
  Stream<AppNotification> get onForegroundNotification =>
      _foregroundNotificationController.stream;

  String? _fcmToken;

  String? get fcmToken => _fcmToken;

  /// Callback when a push notification is clicked
  void Function(String targetPage, Map<String, dynamic> data)?
  onNotificationTapped;

  // Deduplication cache for runtime events
  final Set<String> _processedNotificationIds = {};

  bool _initialized = false;

  /// Initialize FCM permissions, local notification plugin, channels, tokens, and listeners
  Future<void> init({
    void Function(String targetPage, Map<String, dynamic> data)?
    onNotificationClick,
  }) async {
    if (onNotificationClick != null) {
      onNotificationTapped = onNotificationClick;
    }

    if (_initialized) return;
    _initialized = true;

    debugPrint('[ADMIN-NOTIFICATION] Firebase initialized');

    // 1. Request Web / Browser Notification Permissions
    if (kIsWeb) {
      await requestBrowserNotificationPermission();
    }

    // 2. Initialize Flutter Local Notifications for Mobile / Desktop
    await _initializeLocalNotifications();

    final msg = _messaging;
    if (msg == null) {
      debugPrint('[ADMIN-NOTIFICATION] Firebase Messaging is not available.');
      return;
    }

    try {
      // 3. Request Notification Permissions (FCM & Android 13+ POST_NOTIFICATIONS)
      await _requestPermissions(msg);

      // 4. Set foreground presentation options for iOS/Web
      await msg.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 5. Retrieve and persist FCM Token
      await _fetchAndPersistToken();                                                                 

      if (!kIsWeb) {
        try {
          await msg.subscribeToTopic('admin_notifications');
          await msg.subscribeToTopic('admin_alerts');
        } catch (e) {
          debugPrint('[ADMIN-NOTIFICATION] Topic subscription notice: $e');
        }
      }

      // 6. Listen to token refresh
      msg.onTokenRefresh.listen((newToken) async {
        final masked = newToken.length > 10
            ? '${newToken.substring(0, 10)}...'
            : newToken;
        debugPrint('[ADMIN-NOTIFICATION] FCM token received: $masked');
        _fcmToken = newToken;
        await _saveAdminToken(newToken);
      });

      // 7. Foreground message listener -> Explicitly trigger in-app popup & local banner
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint(
          '[ADMIN-NOTIFICATION] Foreground notification received: ${message.notification?.title} - ${message.notification?.body}',
        );
        _handleIncomingForegroundMessage(message);
      });

      // 8. Background message opened app listener (When tapped from system notification bar)
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint(
          '[ADMIN-NOTIFICATION] Notification clicked: ${message.data}',
        );
        _handleMessageTap(message.data);
      });

      // 9. Terminated state message handler (Check if app was opened via FCM notification tap)
      final initialMessage = await msg.getInitialMessage();
      if (initialMessage != null) {
        debugPrint(
          '[ADMIN-NOTIFICATION] Notification clicked (initial launch): ${initialMessage.data}',
        );
        _handleMessageTap(initialMessage.data);
      }

      // 10. Terminated state local notification check
      final appLaunchDetails = await _localNotifications
          .getNotificationAppLaunchDetails();
      if (appLaunchDetails?.didNotificationLaunchApp ?? false) {
        final payload = appLaunchDetails?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          debugPrint(
            '[ADMIN-NOTIFICATION] Notification clicked (Local Notification launch): $payload',
          );
          _handlePayloadTap(payload);
        }
      }
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Initialization warning: $e');
    }
  }

  /// Initialize flutter_local_notifications plugin and create Android channels
  Future<void> _initializeLocalNotifications() async {
    if (kIsWeb) return;

    try {
      const androidInitSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const darwinInitSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidInitSettings,
        iOS: darwinInitSettings,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final payload = response.payload;
          debugPrint(
            '[ADMIN-NOTIFICATION] Notification clicked: payload=$payload',
          );
          if (payload != null && payload.isNotEmpty) {
            _handlePayloadTap(payload);
          }
        },
      );

      // Create Android Notification Channels for Heads-Up / Banner display
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (androidPlugin != null) {
        const adminChannel = AndroidNotificationChannel(
          kAdminChannelId,
          kAdminChannelName,
          description: kAdminChannelDescription,
          importance: Importance.max,
          enableVibration: true,
          playSound: true,
          showBadge: true,
        );

        const attendanceChannel = AndroidNotificationChannel(
          kAttendanceChannelId,
          kAttendanceChannelName,
          description: kAttendanceChannelDescription,
          importance: Importance.max,
          enableVibration: true,
          playSound: true,
          showBadge: true,
        );

        await androidPlugin.createNotificationChannel(adminChannel);
        await androidPlugin.createNotificationChannel(attendanceChannel);
        debugPrint(
          '[ADMIN-NOTIFICATION] Notification channel registered: $kAdminChannelId & $kAttendanceChannelId',
        );
      }
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Local notifications init error: $e');
    }
  }

  /// Request Notification Permissions (Firebase Messaging + Android 13+ POST_NOTIFICATIONS)
  Future<void> _requestPermissions(FirebaseMessaging msg) async {
    try {
      final settings = await msg.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      debugPrint(
        '[ADMIN-NOTIFICATION] Notification permission: ${settings.authorizationStatus}',
      );

      // Android 13+ runtime POST_NOTIFICATIONS request
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (androidPlugin != null) {
          final androidGranted = await androidPlugin
              .requestNotificationsPermission();
          debugPrint(
            '[ADMIN-NOTIFICATION] Notification permission (Android POST_NOTIFICATIONS): $androidGranted',
          );
        }                         
      }
    } catch (e) {
      debugPrint(
        '[ADMIN-NOTIFICATION] Error requesting notification permissions: $e',
      );
    }
  }

  /// Handle incoming FCM message while app is foreground or background
  void _handleIncomingForegroundMessage(RemoteMessage message) {
    final notif = message.notification;
    final data = message.data;

    final title =
        notif?.title ?? data['title']?.toString() ?? 'Attendance Alert';
    final body =
        notif?.body ??
        data['message']?.toString() ??
        data['body']?.toString() ??
        '';
    final type = data['type']?.toString() ?? 'attendance';
    final targetPage = data['targetPage']?.toString() ?? type;
    final notifId =
        data['notificationId']?.toString() ??
        message.messageId ??
        'fcm_${DateTime.now().millisecondsSinceEpoch}';

    final eventType = data['eventType']?.toString() ?? type;
    final dateKey = data['dateKey']?.toString();

    final appNotif = AppNotification(
      id: notifId,
      type: type,
      eventType: eventType,
      title: title,
      description: body,
      time: 'Just now',
      employeeName: data['employeeName']?.toString(),
      employeeId: data['employeeId']?.toString(),
      userId: data['userId']?.toString(),
      targetPage: targetPage,
      isRead: false,
      createdAt: DateTime.now(),
      dateKey: dateKey,
      metadata: data,
    );

    notifyNewAdminEvent(appNotif);
  }

  /// Dispatches a new notification to In-App Popup (if foreground) or Desktop/System banner (if background)
  void notifyNewAdminEvent(AppNotification notification) {
    if (notification.isRead || notification.isExcluded) return;
    if (_processedNotificationIds.contains(notification.id)) return;
    _processedNotificationIds.add(notification.id);

    debugPrint(
      '[ADMIN-NOTIFICATION] Firestore notification received: [${notification.type}] "${notification.title}"',
    );

    // 1. On Android mobile: Always show native heads-up banner with sound & vibration
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _showNativeAndroidBanner(notification);
      _foregroundNotificationController.add(notification);
      debugPrint(
        '[ADMIN-NOTIFICATION] Native Android banner & In-app popup triggered: "${notification.title}"',
      );
      return;
    }

    // 2. Web / Desktop fallback
    final isBackground = isTabHidden();

    if (isBackground) {
      // Desktop / Browser Notification when minimized / tab inactive
      showBrowserNotification(
        notification.title,
        notification.description,
        targetPage: notification.targetPage ?? notification.type,
      );
      debugPrint(
        '[ADMIN-NOTIFICATION] Desktop notification displayed: "${notification.title}"',
      );
    } else {
      // In-App Floating Toast Popup when Admin Panel is open & focused
      _foregroundNotificationController.add(notification);
      debugPrint(
        '[ADMIN-NOTIFICATION] Popup displayed: "${notification.title}"',
      );
    }
  }

  /// Display native Android heads-up banner on mobile devices
  Future<void> _showNativeAndroidBanner(AppNotification notification) async {
    try {
      final channelId = notification.type.contains('attend')
          ? kAttendanceChannelId
          : kAdminChannelId;

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelId == kAttendanceChannelId
            ? kAttendanceChannelName
            : kAdminChannelName,
        channelDescription: channelId == kAttendanceChannelId
            ? kAttendanceChannelDescription
            : kAdminChannelDescription,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        channelShowBadge: true,
        icon: '@mipmap/ic_launcher',
        styleInformation: BigTextStyleInformation(
          notification.description,
          contentTitle: notification.title,
          summaryText: notification.type,
        ),
      );

      final notifDetails = NotificationDetails(
        android: androidDetails,
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      final id = notification.id.hashCode.remainder(100000);
      await _localNotifications.show(
        id,
        notification.title,
        notification.description,
        notifDetails,
        payload: jsonEncode({
          'targetPage': notification.targetPage ?? notification.type,
          'type': notification.type,
          'id': notification.id,
        }),
      );
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error showing native banner: $e');
    }
  }

  /// Retrieve FCM token and save to admin tokens collection.
  /// Only persists to Firestore if there is an authenticated user.
  Future<void> _fetchAndPersistToken() async {
    final msg = _messaging;
    if (msg == null) return;

    try {
      if (kIsWeb) {
        final vapidKey = AppConstants.webVapidKey.trim();
        if (vapidKey.isEmpty ||
            vapidKey.toLowerCase().contains('placeholder')) {
          debugPrint(
            '[ADMIN-NOTIFICATION] Web FCM token cannot be generated: valid VAPID key is missing.',
          );
          return;
        }
        _fcmToken = await msg.getToken(vapidKey: vapidKey);
      } else {
        _fcmToken = await msg.getToken();
      }

      if (_fcmToken != null && _fcmToken!.isNotEmpty) {
        final masked = _fcmToken!.length > 10
            ? '${_fcmToken!.substring(0, 10)}...'
            : _fcmToken!;
        debugPrint('[ADMIN-NOTIFICATION] FCM token received: $masked');

        // Only persist to Firestore when the user is authenticated.
        // Unauthenticated writes are rejected by Firestore security rules.
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          await _saveAdminToken(_fcmToken!, user.uid);
        } else {
          debugPrint(
            '[ADMIN-NOTIFICATION] Token cached locally; will persist after authentication.',
          );
        }
      }
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Could not retrieve FCM token: $e');
    }
  }

  /// Persist admin token in Firestore across admin_users/{adminUid}/fcm_tokens, admin_tokens, and users.
  /// Requires a valid authenticated UID — never writes with a placeholder UID.
  Future<void> _saveAdminToken(String token, [String? explicitUid]) async {
    final fs = _firestore;
    if (fs == null) return;

    try {
      final user = FirebaseAuth.instance.currentUser;
      final uid = explicitUid ?? user?.uid;

      // Guard: never write tokens without a real authenticated UID.
      // Firestore security rules require authentication.
      if (uid == null || uid.isEmpty) {
        debugPrint(
          '[ADMIN-NOTIFICATION] Skipping token save: no authenticated user.',
        );
        return;
      }

      final tokenId = token.replaceAll('/', '_').replaceAll(':', '_');
      final platformStr = kIsWeb ? 'web' : defaultTargetPlatform.name;

      final tokenData = {
        'token': token,
        'uid': uid,
        'platform': platformStr,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // 1. Save to admin_users/{adminUid}/fcm_tokens/{tokenId}
      await fs
          .collection(AppConstants.colAdminUsers)
          .doc(uid)
          .collection(AppConstants.colFcmTokens)
          .doc(tokenId)
          .set(tokenData, SetOptions(merge: true));

      // Also save in users/{uid}/fcm_tokens/{tokenId}
      await fs
          .collection(AppConstants.colUsers)
          .doc(uid)
          .collection(AppConstants.colFcmTokens)
          .doc(tokenId)
          .set(tokenData, SetOptions(merge: true));

      // 2. Save to global admin_tokens collection
      await fs
          .collection(AppConstants.colAdminTokens)
          .doc(tokenId)
          .set(tokenData, SetOptions(merge: true));

      // 3. Save in user's profile document
      await fs.collection(AppConstants.colUsers).doc(uid).set({
        'fcmToken': token,
        'fcmTokens': FieldValue.arrayUnion([token]),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      final masked = token.length > 10 ? '${token.substring(0, 10)}...' : token;
      debugPrint('[ADMIN-NOTIFICATION] Token saved for UID: $uid ($masked)');
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error saving FCM token: $e');
    }
  }

  /// Sync currently active FCM token with the logged-in admin user.
  /// Called after authentication to ensure the token is associated with the correct UID.
  Future<void> syncTokenWithUser(String uid) async {
    if (uid.isEmpty) return;

    if (_fcmToken != null && _fcmToken!.isNotEmpty) {
      debugPrint('[ADMIN-NOTIFICATION] Syncing cached token with UID: $uid');
      await _saveAdminToken(_fcmToken!, uid);
    } else {
      // Token not yet available — fetch and persist with the authenticated UID
      debugPrint('[ADMIN-NOTIFICATION] No cached token, fetching for UID: $uid');
      await _fetchAndPersistToken();
    }
  }

  void _handlePayloadTap(String payload) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        _handleMessageTap(decoded);
      } else {
        _handleMessageTap({'targetPage': payload});
      }
    } catch (_) {
      _handleMessageTap({'targetPage': payload});
    }
  }

  void _handleMessageTap(Map<String, dynamic> data) {
    final targetPage = (data['targetPage'] ?? data['type'] ?? 'notifications')
        .toString();
    debugPrint(
      '[ADMIN-NOTIFICATION] Notification clicked -> routing to: $targetPage',
    );
    onNotificationTapped?.call(targetPage, data);
  }


  Future<void> recordAdminNotification({
    required String id,
    required String type,
    String? eventType,
    required String title,
    required String message,
    String? userId,
    String? employeeId,
    String? employeeName,
    String? employeeEmail,
    String? profileImageUrl,
    String? targetPage,
    String? dateKey,
    Map<String, dynamic>? metadata,
  }) async {
    if (AppConstants.isExcludedEmployeeId(employeeId) ||
        AppConstants.isExcludedEmployeeId(userId) ||
        AppConstants.isExcludedEmployeeId(id)) {
      debugPrint(
        '[ADMIN-NOTIFICATION] Skipped recording excluded employee ($employeeId / $userId): $id',
      );
      return;
    }
    for (final exc in AppConstants.excludedEmployeeIds) {
      if (title.toUpperCase().contains(exc) || message.toUpperCase().contains(exc)) {
        debugPrint(
          '[ADMIN-NOTIFICATION] Skipped recording excluded employee in text ($exc): $id',
        );
        return;
      }
    }

    final fs = _firestore;
    if (fs == null) return;

    try {
      final docRef = fs.collection(AppConstants.colAdminNotifications).doc(id);

      final notifData = {
        'notificationId': id,
        'type': type,
        'eventType': eventType ?? type,
        'title': title.trim(),
        'message': message.trim(),
        'description': message.trim(),
        'userId': userId,
        'employeeId': employeeId,
        'employeeName': employeeName,
        'employeeEmail': employeeEmail,
        'profileImageUrl': profileImageUrl,
        'targetPage': targetPage ?? type,
        'isRead': false,
        'read': false,
        if (dateKey != null && dateKey.isNotEmpty) 'dateKey': dateKey,
        'createdAt': FieldValue.serverTimestamp(),
        'metadata': ?metadata,
      };

      await docRef.set(notifData, SetOptions(merge: true));

      debugPrint(
        '[ADMIN-NOTIFICATION] Recorded admin notification: [$type/${eventType ?? type}] $title ($id)',
      );
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error recording admin notification: $e');
    }
  }

  /// Dispatch an in-app notification to a specific employee's user subcollection
  Future<void> sendNotificationToUser({
    required String targetUid,
    required String title,
    required String message,
    required String type,
    Map<String, dynamic>? data,
  }) async {
    final fs = _firestore;
    if (fs == null) return;

    try {
      final notifRef = fs
          .collection(AppConstants.colUsers)
          .doc(targetUid)
          .collection(AppConstants.colNotifications)
          .doc();

      await notifRef.set({
        'id': notifRef.id,
        'title': title.trim(),
        'message': message.trim(),
        'type': type,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'data': data ?? {},
      });

      debugPrint(
        '[ADMIN-NOTIFICATION] Dispatched notification to user $targetUid: $title',
      );
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error sending notification to user: $e');
      rethrow;
    }
  }

  /// Dispatch a system broadcast announcement to all employees
  Future<int> sendBroadcastNotification({
    required String title,
    required String message,
    required String senderName,
    Map<String, dynamic>? data,
  }) async {
    final fs = _firestore;
    if (fs == null) return 0;

    try {
      final usersSnap = await fs.collection(AppConstants.colUsers).get();
      if (usersSnap.docs.isEmpty) return 0;

      final batch = fs.batch();
      int count = 0;
      final now = FieldValue.serverTimestamp();

      for (final userDoc in usersSnap.docs) {
        final uid = userDoc.id;
        final notifRef = fs
            .collection(AppConstants.colUsers)
            .doc(uid)
            .collection(AppConstants.colNotifications)
            .doc();

        batch.set(notifRef, {
          'id': notifRef.id,
          'title': title.trim(),
          'message': message.trim(),
          'type': 'system',
          'isRead': false,
          'createdAt': now,
          'data': {'broadcast': true, 'sender': senderName, ...?data},
        });
        count++;
      }

      await batch.commit();

      // Also record in admin notifications
      await recordAdminNotification(
        id: 'broadcast_${DateTime.now().millisecondsSinceEpoch}',
        type: 'system',
        title: 'Broadcast: $title',
        message: message,
        employeeName: senderName,
        targetPage: 'notifications',
        metadata: {'broadcast': true, 'count': count},
      );

      debugPrint(
        '[ADMIN-NOTIFICATION] Successfully broadcast to $count users.',
      );
      return count;
    } catch (e) {
      debugPrint('[ADMIN-NOTIFICATION] Error sending broadcast: $e');
      rethrow;
    }
  }

  /// Stream unread notifications for admin excluding DDRP145 and DDUS111
  Stream<int> streamAdminUnreadCount() {
    final fs = _firestore;
    if (fs == null) return Stream.value(0);
    return fs
        .collection(AppConstants.colAdminNotifications)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => AppNotification.fromFirestore(doc))
            .where((n) => !n.isExcluded)
            .length);
  }
}
