import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dot_shot_admin/app/bindings/initial_binding.dart';
import 'package:dot_shot_admin/app/routes/app_routes.dart';
import 'package:dot_shot_admin/app/routes/auth_middleware.dart';
import 'package:dot_shot_admin/app/theme/theme_controller.dart';
import 'package:dot_shot_admin/core/services/auth_service.dart';
import 'package:dot_shot_admin/core/services/firestore_service.dart';
import 'package:dot_shot_admin/core/services/logger_service.dart';
import 'package:dot_shot_admin/core/services/push_dispatch_service.dart';
import 'package:dot_shot_admin/core/utils/string_utils.dart';
import 'package:dot_shot_admin/data/providers/shared_firestore_streams.dart';
import 'package:dot_shot_admin/models/user_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(Get.reset);

  group('UserModel Security & Serialization', () {
    test('defaults missing or empty role to employee (fail-closed)', () {
      final missingRole = UserModel.fromMap({'name': 'No Role User'}, 'uid-1');
      expect(missingRole.role, 'employee');
      expect(missingRole.hasAdminAccess, isFalse);
      expect(missingRole.isAdmin, isFalse);

      final emptyRole = UserModel.fromMap({'name': 'Blank Role', 'role': '   '}, 'uid-2');
      expect(emptyRole.role, 'employee');
      expect(emptyRole.hasAdminAccess, isFalse);
    });

    test('grants admin access only for admin or manager roles', () {
      expect(UserModel.fromMap({'role': 'admin'}, 'u1').hasAdminAccess, isTrue);
      expect(UserModel.fromMap({'role': 'super_admin'}, 'u2').hasAdminAccess, isTrue);
      expect(UserModel.fromMap({'role': 'manager'}, 'u3').hasAdminAccess, isTrue);
      expect(UserModel.fromMap({'role': 'employee'}, 'u4').hasAdminAccess, isFalse);
      expect(UserModel.fromMap({'role': 'guest'}, 'u5').hasAdminAccess, isFalse);
    });

    test('toJson produces valid JSON without Firestore sentinels', () {
      final user = UserModel(
        id: 'uid-json',
        name: 'Asha Verma',
        email: 'asha@dotshot.example',
        phoneNumber: '+91 90000 00000',
        employeeId: 'DS-01',
        department: 'Engineering',
        designation: 'Lead',
        joiningDate: '2026-01-01',
        initials: 'AV',
        role: 'admin',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      final encoded = jsonEncode(user.toJson());
      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      expect(decoded['uid'], 'uid-json');
      expect(decoded['role'], 'admin');
      expect(decoded['createdAt'], '2026-01-01T00:00:00.000Z');
    });
  });

  group('AuthService Hardening', () {
    test('login fails closed when Firebase is uninitialized (no offline bypass)', () async {
      final auth = AuthService.unauthenticated();
      final result = await auth.login(
        email: 'admin@dotshot.com',
        password: 'any-password',
      );
      expect(result, isFalse);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.currentUser, isNull);
      expect(auth.errorMessage, isNotNull);
    });
  });

  group('PushDispatchService Payload Compatibility', () {
    test('builds Spark-compatible payload for fcm_dispatcher.js', () {
      final longTitle = 'A' * 250;
      final longBody = 'B' * 1200;
      final payload = PushDispatchService.buildJobPayload(
        senderUid: 'admin-123',
        targetScope: 'user',
        targetUserId: 'emp-456',
        title: longTitle,
        body: longBody,
        data: {'taskId': 't1', 'priority': 2},
        createdAt: 'SERVER_TS_PLACEHOLDER',
      );

      expect(payload['senderUid'], 'admin-123');
      expect(payload['isAdmin'], isTrue);
      expect(payload['targetScope'], 'user');
      expect(payload['targetUserId'], 'emp-456');
      expect((payload['title'] as String).length, PushDispatchService.maxTitleLength);
      expect((payload['body'] as String).length, PushDispatchService.maxBodyLength);
      expect(payload['status'], 'pending');
      expect(payload['data'], {'taskId': 't1', 'priority': '2'});
    });
  });

  group('Utilities', () {
    test('StringUtils.generateInitials handles single, multi, and blank names', () {
      expect(StringUtils.generateInitials('Aditya Sharma'), 'AS');
      expect(StringUtils.generateInitials('Ritik'), 'RI');
      expect(StringUtils.generateInitials('A'), 'A');
      expect(StringUtils.generateInitials('   '), 'DS');
    });

    test('StringUtils.isExcludedEmployee detects excluded IDs and doc prefixes', () {
      expect(StringUtils.isExcludedEmployee(employeeId: 'ddrp145'), isTrue);
      expect(StringUtils.isExcludedEmployee(docId: 'DDUS111_2026-12-25'), isTrue);
      expect(StringUtils.isExcludedEmployee(employeeId: 'DDVP203'), isFalse);
    });

    test('LoggerService.redact masks sensitive identifiers', () {
      expect(LoggerService.redact('abcdef123456'), 'abcd***');
      expect(LoggerService.redact('ab'), '***');
      expect(LoggerService.redact(null), '<empty>');
    });
  });

  group('GetX Core Architecture (Bindings, Theme, AuthMiddleware)', () {
    test('InitialBinding registers all permanent core services', () {
      InitialBinding(authServiceOverride: AuthService.unauthenticated()).dependencies();

      expect(Get.isRegistered<LoggerService>(), isTrue);
      expect(Get.isRegistered<ThemeController>(), isTrue);
      expect(Get.isRegistered<PushDispatchService>(), isTrue);
      expect(Get.isRegistered<FirestoreService>(), isTrue);
      expect(Get.isRegistered<SharedFirestoreStreams>(), isTrue);
      expect(Get.isRegistered<AuthService>(), isTrue);
    });

    test('ThemeController toggles and persists preference', () async {
      final prefs = await SharedPreferences.getInstance();
      final controller = ThemeController(prefs: prefs);
      controller.onInit();

      expect(controller.themeMode, ThemeMode.dark);
      await controller.toggleTheme();
      expect(controller.themeMode, ThemeMode.light);
      expect(prefs.getString('app_theme_mode'), 'light');

      await controller.setThemeMode(ThemeMode.dark);
      expect(controller.isDark, isTrue);
      expect(prefs.getString('app_theme_mode'), 'dark');
    });

    test('AuthMiddleware redirects unauthenticated or employee sessions to login', () {
      final middleware = AuthMiddleware();

      // Unregistered AuthService -> login
      expect(middleware.redirect(AppRoutes.shell)?.name, AppRoutes.login);

      // Unauthenticated -> login
      Get.put<AuthService>(AuthService.unauthenticated(), permanent: true);
      expect(middleware.redirect(AppRoutes.shell)?.name, AppRoutes.login);

      // Employee role -> login
      Get.replace<AuthService>(
        AuthService.authenticated(
          user: UserModel.fromMap({'role': 'employee', 'name': 'Emp'}, 'emp-1'),
        ),
      );
      expect(middleware.redirect(AppRoutes.shell)?.name, AppRoutes.login);

      // Admin role -> allowed (null redirect)
      Get.replace<AuthService>(
        AuthService.authenticated(
          user: UserModel.fromMap({'role': 'admin', 'name': 'Admin'}, 'adm-1'),
        ),
      );
      expect(middleware.redirect(AppRoutes.shell), isNull);
    });
  });
}
