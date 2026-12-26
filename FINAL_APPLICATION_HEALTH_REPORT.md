# DotShot Admin – Final Remediation & Production-Readiness Audit Report

**Branch:** `refactor/getx-security-remediation` (`main` untouched)  
**Date:** 26 December 2026  
**Overall Readiness Status:** **Codebase Refactoring & Security Hardening Complete — NOT YET Production-Ready** due to external operator/infrastructure blockers listed below.

---

## 1. Completed Modules (12 / 12 Migrated to Pure GetX)

| Module | Data Layer | Controller | Binding | Tests | Status |
|---|---|---|---|---|---|
| Core Security & GetX | `SharedFirestoreStreams`, `PushDispatchService`, `LoggerService` | `AuthService`, `ThemeController` | `InitialBinding`, `ShellBinding` | `core_security_and_getx_test.dart` | **Completed** |
| Authentication | `AuthService` | `AuthController` | `AuthBinding` | `auth_module_test.dart`, `signup_flow_test.dart` | **Completed** |
| Shell & Navigation | `AdminNotificationService` | `ShellController` | `ShellBinding` | `shell_module_test.dart` | **Completed** |
| Dashboard | `DashboardRepository` | `DashboardController` | `DashboardBinding` | `dashboard_module_test.dart`, `dashboard_screen_test.dart` | **Completed** |
| Employees | `EmployeeDataRepository` | `EmployeeController` | `EmployeeBinding` | `employee_module_test.dart` | **Completed** |
| Attendance & Monthly Salary Calculator | `AttendanceDataRepository`, `AttendanceCalculator`, `SalaryDataRepository`, `SalaryCalculator` | `AttendanceController`, `SalaryController` | `AttendanceBinding`, `SalaryBinding` | `attendance_module_test.dart`, `forgot_checkout_calendar_test.dart`, `salary_calculator_test.dart`, `salary_repository_test.dart`, `monthly_salary_widget_test.dart` | **Completed** |
| Leave Requests | `LeaveDataRepository` | `LeaveController` | `LeaveBinding` | `leave_module_test.dart` | **Completed** |
| Tasks | `TaskDataRepository` | `TaskController` | `TaskBinding` | `task_module_test.dart` | **Completed** |
| EOD Reports | `EodDataRepository` | `EodReportController` | `EodReportBinding` | `eod_module_test.dart` | **Completed** |
| Chat / Messaging | `ChatDataRepository` | `ChatController` | `ChatBinding` | `chat_module_test.dart` | **Completed** |
| Notifications | `NotificationDataRepository` | `NotificationController` | `NotificationBinding` | `notification_module_test.dart`, `notifications_test.dart` | **Completed** |
| Settings | `SettingsDataRepository` | `SettingsController` | `SettingsBinding` | `settings_and_profile_module_test.dart` | **Completed** |
| Profile | `ProfileDataRepository` | `ProfileController` | `ProfileBinding` | `settings_and_profile_module_test.dart`, `logout_loading_test.dart` | **Completed** |

---

## 2. GetX Architecture & Legacy Cleanup Verification

- **Recursive scan of `dot_shot_admin/lib/`:**
  - `ListenableBuilder` references: **0**
  - `package:provider` references: **0**
  - `ChangeNotifier` runtime references: **0** (only retained unmounted file `lib/repositories/notification_repository.dart`, kept strictly to preserve the 38 existing regression tests in `test/notifications_test.dart`)
  - Local `setState` calls remain **only** for legitimate ephemeral widget UI state (hover animations, password visibility/form validation feedback, dialog pickers, local submitting indicator).
- **Removed 7 confirmed dead legacy repositories** (eliminating 7 redundant Firestore listeners per authenticated session):
  - `admin_leave_repository.dart`
  - `attendance_repository.dart`
  - `chat_repository.dart`
  - `employee_repository.dart`
  - `eod_repository.dart`
  - `leave_repository.dart`
  - `task_repository.dart`
- **Removed `ShellSessionCoordinator`** from `lib/app/bindings/shell_binding.dart` and removed all legacy repository parameters and `ListenableBuilder` wrappers from `lib/app/app.dart`.
- **Deleted obsolete files** earlier in remediation:
  - `lib/core/services/fcm_sender_service.dart` (compromised RSA private key removed from active source)
  - `lib/app/theme/theme_provider.dart` (replaced by `ThemeController`)
  - `lib/features/auth/screens/signup_screen.dart` (public admin self-signup UI eliminated)
- **Lifecycle safety:** `ShellBinding.disposeSession()` cancels `SharedFirestoreStreams` and deletes every session-scoped controller and repository cleanly on logout. All `Worker`s, `StreamSubscription`s, `TextEditingController`s, `ScrollController`s, and `FocusNode`s are disposed in `onClose()`/`dispose()` (including the previously leaked `KeyboardListener(focusNode: FocusNode())` in `ChatInput`).

---

## 3. Security Audit Findings by Severity

### Critical (External Human Action Still Required)
1. **Exposed Firebase Admin SDK RSA Private Key in Git History (Commit `47323ce`, key ID `f589...442`):** Removed from active code (`fcm_sender_service.dart` deleted), replaced with Spark-compatible `PushDispatchService` (`push_dispatch_queue`). **Key must still be revoked/deleted in Google Cloud Console.** Git history was NOT rewritten.

### High (Staged / Awaiting Approval — Do Not Deploy Without Review)
2. **Legacy `dot_shot_admin/firestore.rules` is overly permissive:** Allows any authenticated user to read/write `/admin_tokens`, create `/tasks` or spoof `/chats`, and lacks `/admin_leaves` and `/settings`. Unified stricter rules staged at `dot_shot_admin/rules_staging/firestore.rules` (NOT deployed).
3. **Android Release Signing uses Debug Keystore & Placeholder Package ID:** `android/key.properties` does not exist; `android/app/build.gradle.kts` sets `applicationId = "com.example.dot_shot_admin"` (matching `google-services.json`) and `signingConfig = signingConfigs.getByName("debug")`. **Release APK build intentionally NOT claimed as production-ready.**

### Medium (Resolved in Code / Pending Rules Decision)
4. **Chat Attachment Storage Rules:** Companion app `storage.rules` denies `chat_attachments/*` by default (`allow read, write: if false`). Staged `rules_staging/storage.rules` keeps `chat_attachments/*` denied; UI surfaces an honest restriction notice with zero fake attachments or base64 fallbacks.
5. **Legacy `StorageService.uploadProfileImage` fallback:** `lib/core/services/storage_service.dart` retains a legacy base64 Data URL fallback in an unused helper method. `ProfileDataRepository.uploadProfileImage()` bypasses it completely, uploads strictly to `profile_images/{uid}.jpg`, and throws honest `permissionDenied` / `network` errors.
6. **Hardcoded `admin@dotshot.com` fallback in companion app `firestore.rules`:** Removed from staged `rules_staging/firestore.rules` in favor of role claim / Firestore doc role check (verify custom claims before deploying).

### Resolved Security Vulnerabilities
- Fail-closed `UserModel` default role (`'employee'`), removed `UserModel.defaultAdmin`.
- Removed offline mock login bypass & email-substring auto-admin.
- Disabled public admin self-signup (`AuthService.signUp` throws `featureDisabled`).
- Added re-authentication on password change and live privilege-revocation sign-out.
- Enforced `employee.uid` identity across Employees, Attendance, Leave, Tasks, Chat, and Profile.
- Blocked sender impersonation in Chat (`senderUid` verified from auth, removed `senderId.contains('admin')` bypass).
- Deterministic `leave_decision_{requestId}_{decision}` & transactional `createNotificationIfAbsent` preserve `isRead`.
- Strict allowlist in `ProfileDataRepository.updateOwnProfile` strips `role`, `permissions`, `email`, `employeeId`, `status`, `joiningDate`, `uid`.
- Removed fake `Future.delayed(300ms)` Settings save, fake `AddTaskDialog` fallback `'Ritik Pawar'`, fake `ChatInput` attachment picker, and fake `ChatHeader` `onSimulateReply`.
- Secrets scan across `dot_shot_admin/lib/`: **0 private keys or backend secrets** (only standard public Firebase client config in `firebase_options.dart`).

---

## 4. Firebase Rules Staging Status
- **Created (NOT deployed):**
  - `dot_shot_admin/rules_staging/firestore.rules` (unified admin + companion employee app rules covering `users`, `attendance`, `admin_leaves`, `leave_requests`, `tasks`, `eod_reports`, `chats`, `notifications`, `admin_notifications`, `push_dispatch_queue`, `support_tickets`, `today_notes`, `settings`, `admin_tokens`, `admin_users`, strictly admin-only `payroll_records` + immutable `revisions` subcollection, plus default deny).
  - `dot_shot_admin/rules_staging/storage.rules` (owner-only `profile_images/{uid}.jpg` `<= 5 MB`, `image/*`; `chat_attachments/*` intentionally denied pending explicit approval; default deny).
- **Emulator testing:** **Blocked** — `node`, `npm`, and `firebase` CLI are not installed in PATH on this machine.

---

## 5. Android Release Verification
- `namespace`: `com.example.dot_shot_admin`
- `applicationId`: `com.example.dot_shot_admin` (matches `android/app/google-services.json`; companion app is `com.example.dot_shot_digital_attendance`)
- `compileSdk` / `targetSdk` / `minSdk`: inherited from `flutter.*SdkVersion` with `multiDexEnabled = true`, Java/Kotlin 17, core library desugaring (`desugar_jdk_libs:2.1.4`).
- `android/key.properties`: **Missing (`False`)**
- `buildTypes.release.signingConfig`: **`signingConfigs.getByName("debug")`**
- **`flutter build apk --release` status:** **Blocked for production release** — skipped intentionally so debug-signed artifacts are not misrepresented as production releases. Requires confirmed production `applicationId` and release keystore first.

---

## 6. Verification Commands & Actual Results

| Command | Result |
|---|---|
| `flutter analyze --no-pub` | **Exit 0 — `No issues found! (ran in 15.2s)`** |
| `flutter test --no-pub test/salary_calculator_test.dart test/salary_repository_test.dart test/monthly_salary_widget_test.dart test/attendance_module_test.dart test/forgot_checkout_calendar_test.dart test/leave_module_test.dart` | **Exit 0 — `+37: All tests passed!`** |
| `flutter test --no-pub` | **Exit 0 — `+178: All tests passed!`** |
| Recursive legacy scan (`lib/`) | **0 `ListenableBuilder`, 0 `package:provider`, 0 active `ChangeNotifier`** (only unmounted `notification_repository.dart` kept for `test/notifications_test.dart`) |
| Secrets scan (`lib/`) | **0 private keys or backend secrets** |

---

## 7. External Blockers & Human Actions Required
1. **Revoke compromised GCP key (`f589...442` in commit `47323ce`)** in Google Cloud Console (and decide separately if Git history should ever be rewritten).
2. **Install Node.js / Firebase CLI** to run Firebase Emulator security rules tests against both apps using `rules_staging/`.
3. **Review & approve `rules_staging/firestore.rules` and `rules_staging/storage.rules`** before deploying to Firebase (and explicitly decide whether to enable `chat_attachments/*`).
4. **Confirm final production Android `applicationId` & release keystore** (`android/key.properties`), update `google-services.json` accordingly, and run a properly signed `flutter build apk --release`.
5. **Admin account provisioning / employee Auth provisioning:** Keep invite-only; evaluate Spark-compatible trusted workflow before adding Auth account creation UI.
