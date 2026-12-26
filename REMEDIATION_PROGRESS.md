# DotShot Admin – Remediation Progress Tracker

**Branch:** `refactor/getx-security-remediation` (from `virendra_admin` `de4ed98`; `main` untouched)  
**Last Updated:** 25 December 2026  

---

## Overall Status

| Priority / Module | Status | Notes |
|---|---|---|
| Phase 0 – Inspection & Planning | **Completed** | `REMEDIATION_PLAN.md` created; remediation branch active; uncommitted user changes preserved. |
| Priority 1 – Security Blocker Removal | **Completed** | Leaked `fcm_sender_service.dart` deleted; `googleapis_auth`/`csv`/`share_plus`/`http` removed; `PushDispatchService` added; fail-closed `UserModel` & `AuthService` hardened. *(Human action still required to revoke GCP key & approve future rules deployment.)* |
| Priority 2 – GetX Core Architecture | **Completed** | `get ^4.7.2` (resolved `4.7.3`) installed; `GetMaterialApp`, `InitialBinding`, `ShellBinding`, `AppRoutes`, `AppPages`, `AuthMiddleware`, `ThemeController`, `SharedFirestoreStreams` implemented. |
| Priority 3.1 – Authentication | **Completed** | `AuthController` + `AuthBinding` migrated to GetX; public `signup_screen.dart` deleted; invite-only `LoginScreen`; fixed `ForgotPasswordScreen` (email-only reset link); 68/68 tests green. |
| Priority 3.2 – Shell & Navigation | **Completed** | `ShellController` migrated to GetX; centralized `AppRoutes`/`AppPages` modal routes; Messages + badge added to `DesktopSidebar`; `EmployeeAvatar` in desktop & tablet sidebars; dynamic mobile Attendance subtitle; `NotificationToastOverlay` mounted & stream disposed cleanly. |
| Priority 3.3 – Dashboard | **Completed** | Pure GetX `DashboardRepository`, `DashboardController`, `DashboardBinding`; ZERO legacy `ChangeNotifier` deps in `lib/features/dashboard/`; official DotShot brand tokens (`#090A0F`, `#131620`, `#FF6508`) applied; `StatCard.onTap` fixed & wired; cross-month 7-day chart & holiday separation fixed; 75/75 tests green. |
| Priority 3.4 – Employees | **Completed** | Pure GetX `EmployeeDataRepository`, `EmployeeController`, `EmployeeBinding`; ZERO legacy `ChangeNotifier` deps in `lib/features/employees/`; `employee.uid` enforced on update/toggle/delete; role escalation blocked; Activate/Deactivate button added; mobile & dialog overflow bugs fixed; 83/83 tests green. |
| Priority 3.5 – Attendance | **Completed** | Pure GetX `AttendanceDataRepository`, `AttendanceController`, `AttendanceBinding` + `AttendanceCalculator`; ZERO legacy `ChangeNotifier` deps in `lib/features/attendance/`; IST +5h 30m duration bug fixed; `< 60m => FULL DAY` fixed; `faceVerified` never forged; dropdown crash fixed; 390px overflow fixed; 93/93 tests green. |
| Priority 3.6 – Leave Requests | **Completed** | Pure GetX `LeaveDataRepository`, `LeaveController`, `LeaveBinding`; ZERO legacy `ChangeNotifier` deps in `lib/features/leave_requests/`; `pendingCount` from `allRequests`; dynamic leave types; `photoUrl` on avatar; deterministic notification ID preserving `isRead`; role & transition guards; 99/99 tests green. |
| Priority 3.7 – Tasks | **Completed** | Pure GetX `TaskDataRepository`, `TaskController`, `TaskBinding`; ZERO legacy `ChangeNotifier` deps in `lib/features/tasks/`; error swallowing removed; hardcoded `'Ritik Pawar'` fallback removed; UID validation & role gating; duplicate submission lock; overdue badge; 117/117 tests green. |
| Priority 3.8 – EOD Reports | **Completed** | Pure GetX `EodDataRepository`, `EodReportController`, `EodReportBinding`; ZERO legacy `ChangeNotifier` deps in `lib/features/eod_reports/`; nonfunctional month filter fixed via bounded month-range stream; daily date filter; `employeeId` vs `uid` fixed; `reviewReport` wired preserving original fields; `photoUrl` avatars; 117/117 tests green. |
| Priority 3.9 – Chat | **Completed** | Pure GetX `ChatDataRepository`, `ChatController`, `ChatBinding`; ZERO legacy `ChangeNotifier` deps in `lib/features/chat/` & `lib/widgets/chat/`; `FocusNode()` leak fixed; sender impersonation blocked; fake attachment picker & `onSimulateReply` removed; honest Storage rule restriction; paginated message stream; deep-link routing; 14/14 Chat tests & 0 analyzer issues. *(5 pre-existing `notifications_test.dart` time-of-day IST double-offset failures observed after 18:30 IST; left for Notifications migration.)* |
| Priority 3.10 – Notifications | **Completed** | Pure GetX `NotificationDataRepository`, `NotificationController`, `NotificationBinding`; ZERO legacy `ChangeNotifier`/`ListenableBuilder`/`Provider` deps in `lib/features/notifications/`; IST double-offset & null/future timestamp bugs fixed; `isRead` preserved via existence-check transaction; chunked bulk operations; optimistic rollback; 38/38 `notifications_test.dart` & 144/144 full suite green. |
| Priority 3.11 – Settings | **Completed** | Pure GetX `SettingsDataRepository`, `SettingsController`, `SettingsBinding`; fake `Future.delayed` save & dead geofence controllers removed; real `settings/organization` persistence with validation, admin-only gating, duplicate lock & rollback; read-only verified shift rules from `AppConstants`; 157/157 full suite green. |
| Priority 3.12 – Profile | **Completed** | Pure GetX `ProfileDataRepository`, `ProfileController`, `ProfileBinding`; auth-UID ownership enforcement; strict field allowlist stripping `role`/identity fields; Storage upload strictly to `profile_images/{uid}.jpg` with NO base64 fallback; custom department preservation; duplicate save/logout guards; `/admin/profile/edit` route wired; 157/157 full suite green. |
| Final Phase – Cleanup, Audit & Staged Rules | **Completed (with External Blockers)** | 7 dead legacy repositories + `ShellSessionCoordinator` deleted (`notification_repository.dart` retained solely for `test/notifications_test.dart`); unified `rules_staging/firestore.rules` & `rules_staging/storage.rules` created (not deployed); Android release verified as blocked on keystore/`applicationId`; `FINAL_APPLICATION_HEALTH_REPORT.md` generated; **0 analyzer issues, 157/157 tests green**. |
| Bug Fix – Attendance: Forgot Checkout Calendar | **Completed** | Fixed model parsing (`isAutoCheckout`, `checkoutType`, `'forgot'`), IST `Timestamp` date key formatting, `AttendanceDayStatus.forgotCheckout`, UID/`employeeId` matching, calendar dot/tooltip/legend, `StatusBadge`, and detail/dialog warning callouts; **0 analyzer issues, 16/16 targeted & 163/163 full tests green**. |
| Priority 4 – Monthly Employee Salary Calculator | **Completed** | Pure GetX `SalaryCalculator` (exact `BigInt` paise math), `SalaryRecord` (`{employeeUid}_{YYYY_MM}`), admin-only `SalaryDataRepository` (finalized immutability + immutable `revisions` audit trail), `SalaryController`, `SalaryBinding`, responsive `MonthlySalaryWidget`, staged `/payroll_records` Firestore rules (not deployed); **0 analyzer issues, 37/37 targeted & 178/178 full tests green**. |
| Unified Rules (`firestore.rules` / `storage.rules`) | **Blocked** | `node`, `npm`, and `firebase` CLI not installed in PATH; cannot run Firebase Emulator rules tests yet. |

---

## Completed Section Log: Priority 1 & Priority 2 (Core Security & GetX Architecture)

### Files Inspected
- `dot_shot_admin/pubspec.yaml`, `dot_shot_admin/pubspec.lock`
- `dot_shot_admin/lib/core/services/auth_service.dart`
- `dot_shot_admin/lib/core/services/firestore_service.dart`
- `dot_shot_admin/lib/core/services/fcm_sender_service.dart`
- `dot_shot_admin/lib/models/user_model.dart`
- `dot_shot_admin/lib/app/app.dart`
- `dot_shot_admin/lib/app/theme/theme_provider.dart`, `app_theme.dart`
- `dot_shot_admin/lib/features/auth/screens/{auth_gate,login_screen,signup_screen,forgot_password_screen}.dart`
- `dot_shot_admin/lib/features/profile/screens/profile_screen.dart`
- `dot_shot_admin/lib/features/settings/screens/settings_screen.dart`
- `dot_shot_admin/lib/widgets/navigation/app_header.dart`
- Companion app `backend/fcm_dispatcher/fcm_dispatcher.js` (to match exact `push_dispatch_queue` schema)
- `dot_shot_admin/test/{dashboard_screen_test,logout_loading_test,signup_flow_test}.dart`

### Files Created
- `dot_shot_admin/lib/core/exceptions/app_exception.dart`
- `dot_shot_admin/lib/core/services/logger_service.dart`
- `dot_shot_admin/lib/core/services/push_dispatch_service.dart`
- `dot_shot_admin/lib/core/utils/string_utils.dart`
- `dot_shot_admin/lib/core/utils/batch_utils.dart`
- `dot_shot_admin/lib/app/theme/theme_controller.dart`
- `dot_shot_admin/lib/app/routes/app_routes.dart`
- `dot_shot_admin/lib/app/routes/app_pages.dart`
- `dot_shot_admin/lib/app/routes/auth_middleware.dart`
- `dot_shot_admin/lib/app/bindings/initial_binding.dart`
- `dot_shot_admin/lib/app/bindings/shell_binding.dart`
- `dot_shot_admin/lib/data/providers/shared_firestore_streams.dart`
- `dot_shot_admin/test/core_security_and_getx_test.dart`

### Files Modified
- `dot_shot_admin/pubspec.yaml` (added `get: ^4.7.2`, pinned `file_saver: ^0.4.0`, removed `googleapis_auth`, `csv`, `share_plus`, `http`)
- `dot_shot_admin/lib/core/constants/app_constants.dart` (added `colPushDispatchQueue`, `colTodayNotes`, `colSupportTickets`, `colSettings`)
- `dot_shot_admin/lib/models/user_model.dart` (fail-closed default role `'employee'`, JSON-safe `toJson()`, shared `StringUtils.generateInitials`, removed `UserModel.defaultAdmin`)
- `dot_shot_admin/lib/core/services/auth_service.dart` (migrated to `GetxService`, removed offline mock login bypass & email-substring auto-admin, disabled self-signup, added re-auth on `changePassword`, live privilege-revocation sign-out, `LoggerService`)
- `dot_shot_admin/lib/core/services/firestore_service.dart` (migrated to `GetxService`, replaced `FcmSenderService` with `PushDispatchService`, fixed `processLeaveDecision` `targetUid` path, prevented rejection from overwriting existing check-ins, added `assignedToUid` on task creation)
- `dot_shot_admin/lib/app/app.dart` (`GetMaterialApp`, `InitialBinding`, `AppPages`, `ever` auth lifecycle for `ShellBinding`, removed fake CSV export success message)
- `dot_shot_admin/lib/widgets/navigation/app_header.dart` (`ThemeProvider` → `ThemeController`)
- `dot_shot_admin/lib/features/auth/screens/auth_gate.dart` (`ThemeProvider` → `ThemeController`)
- `dot_shot_admin/lib/features/auth/screens/login_screen.dart` (`ThemeController`, displays `authService.errorMessage` when `login()` returns `false`)
- `dot_shot_admin/lib/features/auth/screens/signup_screen.dart` (`ThemeController`)
- `dot_shot_admin/lib/features/auth/screens/forgot_password_screen.dart` (`ThemeController`, removed ignored second arg to `resetPassword()`)
- `dot_shot_admin/lib/features/settings/screens/settings_screen.dart` (`ThemeController`, `Obx`)
- `dot_shot_admin/lib/features/profile/screens/profile_screen.dart` (`Obx`, removed `UserModel.defaultAdmin` mock fallback)
- `dot_shot_admin/test/logout_loading_test.dart` (updated for GetX `AuthService`, no `defaultAdmin`)
- `dot_shot_admin/test/signup_flow_test.dart` (updated to verify invite-only / disabled self-signup policy)

### Files Removed
- `dot_shot_admin/lib/core/services/fcm_sender_service.dart` (**removed leaked Firebase Admin SDK private key from active code**)
- `dot_shot_admin/lib/app/theme/theme_provider.dart` (replaced by `ThemeController`)

### Tests Actually Executed & Results
| Command | Result | Notes |
|---|---|---|
| `flutter pub get` | **Exit 0** | Added `get 4.7.3`; removed 14 obsolete/unused packages including `googleapis_auth`. |
| `flutter analyze --no-pub` | **Exit 0** | `No issues found! (ran in 4.9s)` |
| `flutter test --no-pub` | **Exit 0** | `+61: All tests passed!` (50 existing updated + 11 new core security & GetX tests) |

---

## Completed Section Log: Priority 3.1 – Authentication Module

### Files Created / Modified / Removed
- **Created:** `lib/features/auth/controllers/auth_controller.dart`, `lib/features/auth/bindings/auth_binding.dart`, `test/auth_module_test.dart`
- **Modified:** `lib/features/auth/screens/auth_gate.dart`, `lib/features/auth/screens/login_screen.dart`, `lib/features/auth/screens/forgot_password_screen.dart`, `test/signup_flow_test.dart`
- **Removed:** `lib/features/auth/screens/signup_screen.dart` (public self-signup UI eliminated)

### Architecture, Security & Functionality Improvements
- Invite-only authentication flow enforced across UI and `AuthService` (no public signup link or screen).
- `AuthController` manages reactive `currentView`, `obscurePassword`, `isSubmitting`, `errorMessage`, `resetEmailSent`, and `resetSentEmail` with duplicate-submission guards.
- `LoginScreen` supports Enter-key submit (`onFieldSubmitted`), inline error banner from `AuthService.errorMessage`, password visibility toggle, and clears errors on input change.
- `ForgotPasswordScreen` removes fake *New Password* / *Confirm New Password* fields and shows accurate *"Password Reset Link Sent"* confirmation with the recipient email.
- `AuthBinding` registers `AuthController`; `ShellBinding` deletes `AuthController` when entering the authenticated shell.

### Verification Results (Authentication)
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 6.5s)`**
- `flutter test --no-pub`: **Exit 0 — `+68: All tests passed!`** (includes `auth_module_test.dart` & updated `signup_flow_test.dart`).

---

## Completed Section Log: Priority 3.2 – Shell & Navigation Module

### Files Created / Modified
- **Created:** `lib/features/shell/controllers/shell_controller.dart`, `test/shell_module_test.dart`
- **Modified:** `lib/app/routes/app_routes.dart`, `lib/app/routes/app_pages.dart`, `lib/app/bindings/shell_binding.dart`, `lib/app/app.dart`, `lib/widgets/navigation/desktop_sidebar.dart`, `lib/widgets/navigation/tablet_sidebar.dart`, `lib/widgets/navigation/app_header.dart`

### Architecture & UX Improvements
- `ShellController` (`GetxController`) centralizes `selectedIndex`, `navigationHistory`, `activeToast`, page titles/subtitles, dynamic mobile subtitle, back navigation, and notification deep-link routing.
- `AppRoutes` adds `forIndex(int)` / `indexForRoute(String)` roundtrip helpers; `AppPages` defines `AuthMiddleware`-guarded named routes for `/login`, `/forgot-password`, `/admin`, `/admin/chat`, `/admin/leaves`, `/admin/eod-reports`, `/admin/notifications`, and `/admin/settings`.
- Replaced raw `Navigator.of(context).push(MaterialPageRoute(...))` calls in the shell with centralized `Get.toNamed(...)`.
- Added **Messages** (index 6) with unread badge count to `DesktopSidebar`.
- Replaced custom `_buildAvatar` helpers in `DesktopSidebar` and `TabletSidebar` with reusable `EmployeeAvatar` (supporting network, base64, local file, and initials consistently).
- Replaced hardcoded `'September 2026 Records'` mobile Attendance subtitle with dynamic `DateFormat('MMMM yyyy').format(now)` in both `ShellController` and `AppHeader`.
- Mounted `NotificationToastOverlay` inside the shell `Stack`, subscribed to `AdminNotificationService().onForegroundNotification`, and cancelled the `StreamSubscription` cleanly in `ShellController.onClose()`.

### Verification Results (Shell & Navigation)
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 6.5s)`**
- `flutter test --no-pub`: **Exit 0 — `+68: All tests passed!`** (includes `shell_module_test.dart`).

---

## Completed Section Log: Priority 3.3 – Dashboard Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/dashboard_repository.dart`
  - `lib/features/dashboard/controllers/dashboard_controller.dart`
  - `lib/features/dashboard/bindings/dashboard_binding.dart`
  - `test/dashboard_module_test.dart`
- **Modified:**
  - `lib/app/theme/app_colors.dart` (official DotShot tokens: `#090A0F`, `#131620`, `#FF6508`)
  - `lib/features/dashboard/screens/dashboard_screen.dart` (pure GetX `Obx`, pull-to-refresh, error/retry banner, wired `StatCard.onTap`)
  - `lib/features/dashboard/widgets/attendance_chart.dart` (removed legacy repo refs & listeners; pure data props + brand tokens)
  - `lib/features/dashboard/widgets/recent_activity_card.dart` (removed `NotificationRepository` ref; accepts `onMarkNotificationRead` callback)
  - `lib/widgets/common/stat_card.dart` (wired `onTap` to `GestureDetector` with pointer cursor)
  - `lib/app/bindings/shell_binding.dart` (registers & disposes `DashboardBinding`)
  - `lib/app/app.dart` (passes `DashboardController` only to `DashboardScreen`)
  - `test/dashboard_screen_test.dart` (migrated to `DashboardController`)
  - `test/notifications_test.dart` (passed `onMarkNotificationRead: repo.markAsRead` to `RecentActivityCard`)

### Verification Results (Dashboard)
- Legacy dependency scan on `lib/features/dashboard/`: **0 references** to `ChangeNotifier`, `ListenableBuilder`, `addListener`, `removeListener`, or legacy `lib/repositories/`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 12.4s)`**
- `flutter test --no-pub`: **Exit 0 — `+75: All tests passed!`** (including `dashboard_module_test.dart` & responsive 390/800/1920 `dashboard_screen_test.dart`).

---

## Completed Section Log: Priority 3.4 – Employees Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/employee_data_repository.dart` (stateless Firestore repo reusing `SharedFirestoreStreams`; validates inputs; enforces `uid` identity and role authorization)
  - `lib/features/employees/controllers/employee_controller.dart` (`GetxController`)
  - `lib/features/employees/bindings/employee_binding.dart` (`Bindings` + `dispose()`)
  - `test/employee_module_test.dart`
- **Modified:**
  - `lib/features/employees/screens/employees_screen.dart` (pure GetX `Obx`, pull-to-refresh, search/department/sort controls, retryable error banner, honest feedback)
  - `lib/features/employees/widgets/add_employee_dialog.dart` (forces `'employee'` role, clear directory-only notice, stops regenerating Emp ID after manual edit, `LoggerService`)
  - `lib/features/employees/widgets/employee_profile_dialog.dart` (added missing Activate/Deactivate button, replaced unverified AES-256 copy, added `Form` validation in edit dialog, preserved unknown departments, gated role/delete controls, fixed header overflow, `LoggerService`)
  - `lib/features/employees/widgets/employee_table.dart` (`ListView.builder` virtualization, `AppColors.darkCardHover`)
  - `lib/features/employees/widgets/employee_card.dart` (fixed 83px mobile 3-column row overflow at 390px)
  - `lib/app/bindings/shell_binding.dart` & `lib/app/app.dart` (registered & disposed `EmployeeBinding`; shell Add Employee routes through `EmployeeController`)

### Verification Results (Employees)
- Legacy dependency scan on `lib/features/employees/`: **0 references** to `ChangeNotifier`, `ListenableBuilder`, `addListener`, `removeListener`, or legacy `repositories/employee_repository`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 7.0s)`**
- `flutter test --no-pub`: **Exit 0 — `+83: All tests passed!`** (includes `employee_module_test.dart`).

---

## Completed Section Log: Priority 3.5 – Attendance Module

### Files Created / Modified
- **Created:**
  - `lib/core/utils/attendance_calculator.dart` (pure UTC-safe duration math, overnight handling, `FULL DAY` / `HALF DAY` / `Absent` classification, 10:45 AM late check, 12h/24h parser)
  - `lib/data/repositories/attendance_data_repository.dart` (stateless Firestore repository reusing `SharedFirestoreStreams`; preserves existing check-in fields; never hardcodes `faceVerified`; chunked `admin_leaves` dual-writes)
  - `lib/features/attendance/controllers/attendance_controller.dart` (`GetxController` + `AttendanceDayStatus` enum)
  - `lib/features/attendance/bindings/attendance_binding.dart` (`Bindings` + `dispose()`)
  - `test/attendance_module_test.dart`
- **Modified:**
  - `lib/models/attendance_record.dart` (fixed +5h 30m live working-hours TZ bug via UTC differencing; removed `|| true` on `faceVerified`)
  - `lib/features/attendance/screens/attendance_screen.dart` (pure GetX `Obx` + `AttendanceController`; fixed mobile `Export` 18px overflow; removed bogus `await` on sync month getter)
  - `lib/features/attendance/widgets/attendance_correction_dialog.dart` (preserves `faceVerified`, saves proper `Timestamp`-backed `checkInTime`/`checkOutTime`, supports all statuses including `Office Leave`/`Public Holiday`/`Forgot Checkout`, uses `AttendanceCalculator`)
  - `lib/features/attendance/widgets/{admin_leave_detail_dialog,admin_leave_dialog,attendance_calendar,attendance_detail_card,daily_attendance_record_dialog}.dart` (migrated to `AttendanceController`; `Flexible` labels prevent calendar overflow)
  - `lib/app/bindings/shell_binding.dart` & `lib/app/app.dart` (registered & disposed `AttendanceBinding`)

### Business Rule Decisions
- Preserved existing verified thresholds (`>= 300` min = `FULL DAY`, `>= 60` min = `HALF DAY`, `< 60` min with checkout = `Absent` instead of the buggy `FULL DAY`). No thresholds were invented.
- Late arrival cutoff uses `AppConstants.lateCutoffHour:lateCutoffMinute` (`10:45 AM`).
- Live/completed duration calculations always compare UTC instants (eliminating IST double-shift).
- Companion employee app dual-write compatibility preserved (`admin_leaves` + `WEEK_OFF_`/`COMPANY_LEAVE_` docs in `attendance`).

### Verification Results (Attendance)
- Legacy dependency scan on `lib/features/attendance/`: **0 references** to `ChangeNotifier`, `ListenableBuilder`, or legacy `repositories/(attendance|employee|admin_leave)_repository`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 7.4s)`**
- `flutter test --no-pub`: **Exit 0 — `+93: All tests passed!`** (includes `attendance_module_test.dart` verifying responsive layouts at `390px`, `800px`, and `1920px`).

---

## Completed Section Log: Priority 3.6 – Leave Requests Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/leave_data_repository.dart` (stateless Firestore repository reusing `SharedFirestoreStreams`; validates role & status transitions)
  - `lib/features/leave_requests/controllers/leave_controller.dart` (`GetxController`)
  - `lib/features/leave_requests/bindings/leave_binding.dart` (`Bindings` + `dispose()`)
  - `test/leave_module_test.dart`
- **Modified:**
  - `lib/core/services/firestore_service.dart` (deterministic `leave_decision_{requestId}_{decision}` notification ID + checks existing doc so `isRead` is never reset to `false`)
  - `lib/features/leave_requests/screens/leave_requests_screen.dart` (pure GetX `Obx`, dynamic leave type dropdown, `photoUrl` passed to `EmployeeAvatar`, pull-to-refresh, retryable error banner, processing state guard, role-gated approve/reject buttons)
  - `lib/app/bindings/shell_binding.dart`, `lib/app/routes/app_pages.dart`, `lib/app/app.dart` (registered & disposed `LeaveBinding`; sidebar badge uses `LeaveController.pendingCount`)

### Verification Results (Leave Requests)
- Legacy dependency scan on `lib/features/leave_requests/`: **0 references** to `ChangeNotifier`, `ListenableBuilder`, `addListener`, `removeListener`, or legacy `repositories/leave_repository`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 17.0s)`**
- `flutter test --no-pub`: **Exit 0 — `+99: All tests passed!`** (includes `leave_module_test.dart` at `390px`, `800px`, and `1920px`).

### Remaining Issues / Blockers
- **GCP Key Revocation (Human Action):** Compromised service account key (`f589...442` in Git commit `47323ce`) must be revoked/deleted in Google Cloud Console by an authorized operator. Source removal alone does not revoke it. Git history was NOT rewritten.
- **Firebase Emulator Tests (Blocked):** `node`, `npm`, and `firebase` CLI are not installed in PATH on this machine.
- **Brand Color Tokens:** Applied (`#090A0F` background, `#131620` surface/card, `#FF6508` accent) in `lib/app/theme/app_colors.dart`.
- **Android `applicationId` & Release Signing:** Awaiting confirmation of production package ID and keystore before modifying `build.gradle.kts`.
- **Feature Migrations (Priority 3):** **ALL 12/12 feature modules migrated to pure GetX!** (Next: final legacy repository cleanup, unified rules staging once Emulator CLI available, release APK build verification, and final audit reports.)

---

## Completed Section Log: Priority 3.11 – Settings Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/settings_data_repository.dart` (`OrganizationSettings` model + stateless Firestore repository for `settings/organization`; admin-only write gating; verified `actorUid`; strict name & email validation; `LoggerService`)
  - `lib/features/settings/controllers/settings_controller.dart` (`GetxController` separate from `ProfileController`; real load/save/revert; optimistic rollback on failure; duplicate save lock; delegates theme to `ThemeController`)
  - `lib/features/settings/bindings/settings_binding.dart` (`Bindings` + `dispose()`)
  - `test/settings_and_profile_module_test.dart`
- **Modified:**
  - `lib/features/settings/screens/settings_screen.dart` (pure GetX `Obx`, removed fake `Future.delayed(300ms)` save and dead `_geofenceRadiusController` / `_gracePeriodController`, read-only shift rules sourced from `AppConstants`, validated Organization form, honest SnackBars, DotShot tokens, responsive `390px`/`800px`/`1920px`)
  - `lib/app/bindings/shell_binding.dart`, `lib/app/app.dart`, `lib/app/routes/app_pages.dart`

---

## Completed Section Log: Priority 3.12 – Profile Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/profile_data_repository.dart` (stateless repository deriving acting UID from Firebase Auth; blocks editing any other user's doc; strict allowlist stripping `role`, `permissions`, `email`, `employeeId`, `status`, `joiningDate`, `uid`; uploads profile image strictly to `profile_images/{uid}.jpg` matching `storage.rules` with **no** base64 fallback; phone/name/image validation)
  - `lib/features/profile/controllers/profile_controller.dart` (`GetxController` separate from `SettingsController`; duplicate save & logout guards; preserves role; surfaces honest errors)
  - `lib/features/profile/bindings/profile_binding.dart` (`Bindings` + `dispose()`)
- **Modified:**
  - `lib/features/profile/screens/profile_screen.dart` (pure GetX `Obx`, backward-compatible with `test/logout_loading_test.dart`, routes to `/admin/profile/edit`, responsive `390px`/`800px`/`1920px`, DotShot tokens)
  - `lib/features/profile/screens/edit_profile_screen.dart` (uses `ProfileController`, preserves custom departments instead of replacing with `Development`, inline error banner, immutable identity/email/role lock box, fixed 43px 390px overflow)
  - `lib/app/bindings/shell_binding.dart`, `lib/app/app.dart`, `lib/app/routes/app_pages.dart` (wired `ProfileBinding`, `ProfileController`, and `/admin/profile/edit` route)

### Verification Results (Settings & Profile)
- Legacy & fake-delay scan (`lib/features/settings/` & `lib/features/profile/`): **0 matches** for `ChangeNotifier`, `ListenableBuilder`, `package:provider`, or `Future.delayed`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 4.6s / 6.7s)`**
- `flutter test --no-pub test/settings_and_profile_module_test.dart`: **Exit 0 — `+13: All tests passed!`**
- `flutter test --no-pub` (full suite): **Exit 0 — `+157: All tests passed!`**

---

## Completed Section Log: Priority 3.10 – Notifications Module & IST Date Fix

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/notification_data_repository.dart` (stateless repository; admin/manager read & mark-read gating, admin-only delete/clear-all; transactional `createNotificationIfAbsent` preserving existing `isRead` status; chunked `BatchUtils.commitChunked` for bulk read & clear-all; validated `sendNotification`; `LoggerService`)
  - `lib/features/notifications/controllers/notification_controller.dart` (`GetxController` consuming `SharedFirestoreStreams.usersSnapshot` + single bounded `admin_notifications` stream with unordered fallback; optimistic rollback on failed read/toggle/delete/clear/bulk; `busyIds`/`isBulkBusy`/`isSending` duplicate guards; deterministic `isTodayAt`/`isYesterdayAt` IST comparisons; `loadMore()` pagination; clean disposal in `onClose()`)
  - `lib/features/notifications/bindings/notification_binding.dart` (`Bindings` + `dispose()`)
  - `test/notification_module_test.dart` (13 unit & widget tests including IST midnight boundary regression tests)
- **Modified:**
  - `lib/models/app_notification.dart` (added `toIstWallClock`, `nowIst`, `formatIstDateKey`, `formatRelativeTime`, `isTodayAt`, `isYesterdayAt`, `dateGroupLabelAt`, `hasValidDate`; fixed null `createdAt` falsely reporting `Today`; fixed future timestamps reporting `"Just now"` beyond 60s skew)
  - `lib/features/notifications/screens/notifications_screen.dart` (pure GetX `Obx`, restored responsive Date filter chips + Pick Date, `RefreshIndicator`, retryable error state, real backend-awaited SnackBars, role-gated delete/clear-all, DotShot tokens, responsive `390px`/`800px`/`1920px`)
  - `lib/features/notifications/widgets/send_notification_dialog.dart` (typed `({bool ok, String message})` callback, inline error banner, duplicate-submit guard, responsive scrollable layout)
  - `lib/app/bindings/shell_binding.dart`, `lib/app/app.dart`, `lib/app/routes/app_pages.dart` (registered & disposed `NotificationBinding`; unread counts and `/admin/notifications` use `NotificationController`)
  - `test/notifications_test.dart` (fixed 3 pre-shifted `nowIst` test fixtures to genuine `DateTime.now().toUtc()`; zero assertions weakened)

### IST Date Bug Root Cause & Fix
- `test/notifications_test.dart` passed `nowIst = DateTime.now().toUtc().add(Duration(hours: 5, minutes: 30))` (a UTC-flagged `DateTime` already shifted +05:30). `AppNotification.istCreatedAt` then shifted it a second time (+11:00 total), flipping events after 18:30 IST into "tomorrow".
- Hardened `AppNotification` with canonical `toIstWallClock()` / `isTodayAt(ref)` / `isYesterdayAt(ref)` / `formatIstDateKey()` helpers, stopped defaulting null `createdAt` to `DateTime.now()`, and fixed future relative times. Fixed the 3 shifted test fixtures to real UTC instants without weakening any assertion.

### Verification Results (Notifications)
- Legacy dependency scan (`lib/features/notifications/`): **0 references** to `ChangeNotifier`, `ListenableBuilder`, `package:provider`, or `repositories/notification_repository`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 8.1s)`**
- `flutter test --no-pub test/notifications_test.dart`: **Exit 0 — `+38: All tests passed!`**
- `flutter test --no-pub` (full suite): **Exit 0 — `+144: All tests passed!`** (includes 13 new tests in `notification_module_test.dart` covering `19:11 IST`, `18:29:59Z`/`18:30:00Z` midnight boundary, null/future timestamps, role gating, rollback, duplicate guards, `SendNotificationDialog` errors, and responsive layouts at `390px`, `800px`, and `1920px`).

---

## Completed Section Log: Priority 3.9 – Chat / Messaging Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/chat_data_repository.dart` (stateless repository; admin/manager role gating; verified `actorUid` sender requirement; bounded `streamChatSummaries(limit: 200)` & paginated `streamMessages(limit: 50)` descending; chunked `BatchUtils.commitChunked` read receipts; strict `validateAttachment` — 5 MB max & allowed MIME allowlist; honest `permissionDenied` error for Storage `chat_attachments/*` with NO base64 fallback; explicit field updates preserving unrelated fields)
  - `lib/features/chat/controllers/chat_controller.dart` (`GetxController` consuming `SharedFirestoreStreams.usersSnapshot` + single active paginated message stream with stale-token guard; `isSending` & `_deletingMessageIds` duplicate locks; thread-scoped `markAsRead` re-verifying active conversation before mutating; `loadOlderMessages()` pagination; real `errorMessage`/`messagesError` retryable states; cleans up streams & workers in `onClose()`)
  - `lib/features/chat/bindings/chat_binding.dart` (`Bindings` + `dispose()`)
  - `test/chat_module_test.dart` (14 unit & widget tests)
- **Modified:**
  - `lib/models/chat_message_model.dart` (added `senderUid`, `isAdmin`; removed spoofable `senderId.contains('admin')` bypass; preserves companion-app schema)
  - `lib/features/chat/screens/chat_screen.dart` (pure GetX `Obx`, unified `_ConversationPane`, `"Load older messages"` pagination, retryable error banners, honest SnackBars, responsive `390px`/`800px`/`1920px`)
  - `lib/widgets/chat/chat_input.dart` (fixed `KeyboardListener(focusNode: FocusNode())` leak by attaching `onKeyEvent` directly to the single disposed `_focusNode`; removed hardcoded fake attachments `attendance_guidelines.pdf`, `punch_in_geofence_map.png`, `eod_template_v2.docx`; replaced with honest Storage-rules restriction notice; surfaces error SnackBars)
  - `lib/widgets/chat/chat_header.dart` (removed fake `onSimulateReply` / `auto_reply` scaffolding; `Wrap` badge row avoids overflow)
  - `lib/widgets/chat/chat_list.dart` (pure GetX `Obx` using `ChatController`, error/retry state, `Wrap` header avoids overflow, DotShot tokens)
  - `lib/widgets/chat/chat_message_bubble.dart` (fixed 26px overflow at 800px tablet width via `LayoutBuilder` `constraints.maxWidth * 0.78`)
  - `lib/app/bindings/shell_binding.dart`, `lib/app/app.dart`, `lib/app/routes/app_pages.dart` (registered & disposed `ChatBinding`, removed legacy `ChatRepository` from shell & routes)
  - `lib/features/shell/controllers/shell_controller.dart` (deep-link routing reads `conversationId`/`chatId`/`senderId`/`employeeUid`/`userId` and selects the target thread on `ChatController`)

### Security & Storage Findings
- Companion app `storage.rules` allows **only** `profile_images/{uid}.jpg` and denies `chat_attachments/*` by default (`allow read, write: if false`). Rules were **not** weakened; uploads surface an honest `permissionDenied` notice with zero base64 fallback.
- `ChatMessageModel.isFromAdmin` previously matched any `senderId.contains('admin')` — tightened to explicit `isAdmin == true`, `role in {admin, manager, super_admin}`, or exact legacy `'admin'`.
- Hardcoded `'admin'` senderId replaced with verified authenticated `actorUid` (fails closed when empty).

### Verification Results (Chat)
- Legacy & leak scan (`lib/features/chat/` & `lib/widgets/chat/`): **0 matches** for `ChangeNotifier`, `ListenableBuilder`, `repositories/(chat|employee)_repository`, `FocusNode()`, `attendance_guidelines`, or `onSimulateReply`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 6.0s)`**
- `flutter test --no-pub test/chat_module_test.dart`: **Exit 0 — `+14: All tests passed!`**
- Full suite `flutter test --no-pub` (run prior to the `ChatMessageBubble` layout fix): **125 passed, 6 failed** — 1 Chat 800px overflow (subsequently fixed and verified passing 14/14 in `chat_module_test.dart`), and **5 pre-existing failures in untouched `test/notifications_test.dart`** caused by double IST `+05:30` offset in `AppNotification.isToday` triggering after 18:30 IST (to be fixed during Notifications migration).

---

## Completed Section Log: Priority 3.7 – Tasks Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/task_data_repository.dart` (stateless bounded `limit(300)` stream without excluding legacy docs missing `createdAt`; role-gated CRUD; validates title/dueDate/assignee UID; preserves `assignedTo`, `assignedToUid`, `assignedEmployeeId`; never changes `assignedByUid` on edit or deletes unrelated records; uses `LoggerService`)
  - `lib/features/tasks/controllers/task_controller.dart` (`GetxController` consuming `SharedFirestoreStreams.usersSnapshot` + single task stream; `busyIds`/`isSubmitting` locks; search/status/priority/sort; structured `({bool ok, String message})` results)
  - `lib/features/tasks/bindings/task_binding.dart` (`Bindings` + `dispose()`)
  - `test/task_module_test.dart`
- **Modified:**
  - `lib/models/task_item.dart` (reads `assignedToUid` first, writes `assignedTo`/`assignedToUid`/`assignedEmployeeId`, adds `isOverdueAt`/`isOverdue`, reuses `StringUtils.generateInitials`)
  - `lib/features/tasks/screens/tasks_screen.dart` (pure GetX `Obx`, real success/error SnackBars, retryable error banner, `RefreshIndicator`, removed giant bottom spacer, priority & sort dropdowns, overdue pill, role-gated actions, official DotShot theme colors)
  - `lib/features/tasks/widgets/add_task_dialog.dart` (removed hardcoded `'Ritik Pawar'` / `'DDVP204'` fallback, graceful empty-employee guard, safe dropdown key matching, `showDatePicker` button, inline error banner, duplicate-submit guard)
  - `lib/app/bindings/shell_binding.dart` & `lib/app/app.dart` (registered & disposed `TaskBinding`; case 4 uses `TaskController`)

### Verification Results (Tasks)
- Legacy dependency scan on `lib/features/tasks/`: **0 references** to `ChangeNotifier`, `ListenableBuilder`, or `repositories/(task|eod|employee)_repository`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 7.7s)`**
- `flutter test --no-pub`: **Exit 0 — `+117: All tests passed!`** (includes `task_module_test.dart`: lifecycle, role gating, UID validation, duplicate submission guard, error surfacing, overdue detection, filtering/sorting, empty-employee `AddTaskDialog`, and responsive layouts at `390px`, `800px`, and `1920px`).

---

## Completed Section Log: Priority 3.8 – EOD Reports Module

### Files Created / Modified
- **Created:**
  - `lib/data/repositories/eod_data_repository.dart` (stateless month-bounded stream `date >= YYYY-MM-01` & `<= YYYY-MM-31`, `limit(500)`; role-gated `reviewReport()` updating only `reviewedBy`, `reviewedByUid`, `reviewedAt` to preserve all employee-submitted content; uses `LoggerService`)
  - `lib/features/eod_reports/controllers/eod_report_controller.dart` (`GetxController` consuming `SharedFirestoreStreams.usersSnapshot` + single month-scoped stream that re-subscribes on month change; `previousMonth`, `nextMonth`, `selectMonth`, optional daily `selectedDateFilter`, search/sort, `reviewReport` guard)
  - `lib/features/eod_reports/bindings/eod_report_binding.dart` (`Bindings` + `dispose()`)
  - `test/eod_module_test.dart`
- **Modified:**
  - `lib/models/eod_report.dart` (reads `employeeId`/`empId`/`employee_id` before falling back to `uid`, preserving `userId: uid`; adds `isReviewed`; reuses `StringUtils.generateInitials`)
  - `lib/features/eod_reports/screens/eod_reports_screen.dart` (pure GetX `Obx`, working month `< dropdown >` selector, daily date filter chip, `ListView.builder`, removed `SizedBox(height: 460)`, `photoUrl` on `EmployeeAvatar`, `Reviewed` pill badge, retryable error banner + `RefreshIndicator`)
  - `lib/features/eod_reports/widgets/eod_detail_dialog.dart` (scrollable responsive dialog, `photoUrl` on `EmployeeAvatar`, displays `project`, `remark`, `tomorrow`, `reviewedBy`, and wires `Mark as Reviewed` button with loading/error handling)
  - `lib/app/bindings/shell_binding.dart`, `lib/app/app.dart`, `lib/app/routes/app_pages.dart` (registered & disposed `EodReportBinding`; case 5 & `/admin/eod-reports` use `EodReportController`)

### Verification Results (EOD Reports)
- Legacy dependency scan on `lib/features/eod_reports/`: **0 references** to `ChangeNotifier`, `ListenableBuilder`, or `repositories/(task|eod|employee)_repository`.
- `flutter analyze --no-pub`: **Exit 0 — `No issues found! (ran in 7.7s)`**
- `flutter test --no-pub`: **Exit 0 — `+117: All tests passed!`** (includes `eod_module_test.dart`: lifecycle, month/daily filtering & navigation, role-gated `reviewReport` preserving original fields, repeat-review guard, `EodDetailDialog` review flow, and responsive layouts at `390px`, `800px`, and `1920px`).

---

## Bug Fix Log: Attendance – Forgot Checkout Not Showing in Employee Calendar

### Root Cause
1. **`AttendanceRecord.fromFirestore()`** (`lib/models/attendance_record.dart`) ignored `isAutoCheckout: true`, `checkoutType: 'auto_checkout'`, and `'forgot'` status strings; lacked an `isForgotCheckout` getter and missing-checkout detection for prior IST days; and formatted `Timestamp` date values using device local timezone instead of IST (`UTC+05:30`).
2. **`AttendanceController.getStatusForDay()`** (`lib/features/attendance/controllers/attendance_controller.dart`) had no `AttendanceDayStatus.forgotCheckout` status, causing Forgot Checkout records (and prior-day missing checkouts) to fall through to `AttendanceDayStatus.absent`. Employee matching also compared raw `r.uid == empId || r.employeeId == empId` without resolving both `uid` and `employeeId` from the selected `Employee`.
3. **`AttendanceCalendar`** (`lib/features/attendance/widgets/attendance_calendar.dart`) had no warning styling, indicator dot, tooltip, or legend item for `AttendanceDayStatus.forgotCheckout`.
4. **`StatusBadge.fromStatus()`** (`lib/widgets/common/status_badge.dart`) had no case for `'forgot checkout'`, `'forgot-checkout'`, or `'auto checkout'`, falling through to muted gray.
5. **`AttendanceDetailCard` & `DailyAttendanceRecordDialog`** displayed no warning callout directing admins to correct missing or auto-closed checkouts.

### Firestore Fields Involved (Companion App Schema Preserved)
Verified against `dotshot_attendance/backend/auto_checkout/README.md` with **zero schema changes**:
- `status` (`'Forgot Checkout'`), `isAutoCheckout` (`bool`), `checkoutType` (`'auto_checkout'`)
- `checkInTime`, `checkOutTime` (auto-closed timestamp or `null`)
- `date` (`Timestamp` or `YYYY-MM-DD` string, normalized in IST `UTC+05:30`)
- `uid` / `userId`, `employeeId` / `empId`
- `workingHours` (and preserved companion fields `extraTimeMinutes`, `overtimeMinutes`, `extraTime`)

### Files Created / Modified
- **Modified (6 source files):**
  - `dot_shot_admin/lib/models/attendance_record.dart` — added `isAutoCheckout`, `checkoutType`, `isForgotCheckout`, and `isMissedCheckoutBefore(String todayIstKey)`; normalized `Timestamp` dates in IST (`UTC+05:30`); mapped `'forgot'`, `isAutoCheckout == true`, and `checkoutType == 'auto_checkout'` to `'Forgot Checkout'`; ensured `isPresent`/`isFullDay`/`isHalfDay`/`isAbsent` return `false` for Forgot Checkout; preserved `isAutoCheckout`/`checkoutType` in `toFirestore()` and `copyWith()`.
  - `dot_shot_admin/lib/features/attendance/controllers/attendance_controller.dart` — added `AttendanceDayStatus.forgotCheckout`, `_todayIstKey`, and `_recordMatchesEmployeeId()` (matching both `uid` and `employeeId` consistently across `filteredTodayRecords`, `selectedEmployeeRecord`, and `getStatusForDay()`); checked `isMissedCheckoutBefore(todayKey)` before `isWorking`/`isPresent`/`absent`; added `'forgot checkout'`/`'forgot'` filter support and Forgot Checkout counts to `selectedDayStats` and `daySummary`.
  - `dot_shot_admin/lib/features/attendance/widgets/attendance_calendar.dart` — added `AttendanceDayStatus.forgotCheckout` warning styling, amber indicator dot (`Key('forgot_checkout_dot_${widget.day}')`), tooltip, and `'Forgot Checkout'` legend entry.
  - `dot_shot_admin/lib/widgets/common/status_badge.dart` — added `'forgot checkout'`, `'forgot-checkout'`, and `'auto checkout'` mapped to `AppColors.warning`.
  - `dot_shot_admin/lib/features/attendance/widgets/attendance_detail_card.dart` — added amber Forgot Checkout / missing-checkout callout directing admin to Edit Check-Out without inventing checkout times.
  - `dot_shot_admin/lib/features/attendance/widgets/daily_attendance_record_dialog.dart` — added matching amber Forgot Checkout / missing-checkout warning callout.
- **Created (1 regression test file):**
  - `dot_shot_admin/test/forgot_checkout_calendar_test.dart` (6 tests)

### Exact Fix Summary
- No fake or automatic checkout times are generated, and existing Firestore attendance records are not modified or overwritten.
- Forgot Checkout records (explicit `status`, `isAutoCheckout == true`, or `checkoutType == 'auto_checkout'`) and prior IST-day records with a check-in and missing/null checkout are now consistently surfaced on the correct IST calendar date with amber warning indicators and detail callouts while preserving Full Day, Half Day, Present, Absent, Late, Holiday, and Week Off behaviors.

### Regression Tests Added (`test/forgot_checkout_calendar_test.dart`)
1. Normal check-in and check-out record parsing and status preservation.
2. Explicit `Forgot Checkout` and `auto_checkout` (`isAutoCheckout: true`, `checkoutType: 'auto_checkout'`) parsing and status mapping.
3. Null checkout handling on a prior IST day (classified as Forgot Checkout) vs current IST day (remains working/in-progress).
4. Employee UID and `employeeId` cross-matching with multi-employee isolation.
5. UTC-to-IST date boundary (`2026-12-22T18:30:00Z` → `2026-12-23`) and preservation of Half Day, Holiday, Week Off, and Absent statuses.
6. Widget test verifying `AttendanceCalendar` legend, `Key('forgot_checkout_dot_18')` indicator, and `AttendanceDetailCard` warning callout.

### Verification Results (Forgot Checkout Bug Fix)
| Command | Result | Notes |
|---|---|---|
| `flutter analyze --no-pub` | **Exit 0** | `No issues found! (ran in 8.6s)` |
| `flutter test --no-pub test/forgot_checkout_calendar_test.dart test/attendance_module_test.dart` | **Exit 0** | `+16: All tests passed!` |
| `flutter test --no-pub` | **Exit 0** | `+163: All tests passed!` |

### Remaining External Blockers (Unchanged)
- GCP service account key revocation (`f589...442` in commit `47323ce`) requires human action in Google Cloud Console.
- `node`, `npm`, and `firebase` CLI are not installed in PATH (Firebase Emulator rules tests remain blocked).
- Android `android/key.properties` is absent and `build.gradle.kts` retains `com.example.dot_shot_admin` with debug signing pending production confirmation.
- `chat_attachments/*` remains denied in `storage.rules` / `rules_staging/storage.rules` pending explicit approval.

---

## Priority 4 Log: Monthly Employee Salary Calculator in Attendance Module

### Files Created / Modified
- **Created:**
  - `dot_shot_admin/lib/features/attendance/models/salary_calculation.dart` — pure Dart calculation engine (`SalaryCalculator`, `SalaryCalculationInput`, `SalaryCalculationResult`, `SalaryDayResolution`, `SalaryDayBreakdown`) using exact integer paise + `BigInt` half-away-from-zero division.
  - `dot_shot_admin/lib/features/attendance/models/salary_record.dart` — `SalaryRecordStatus` (`Draft`, `Calculated`, `Finalized`) and `SalaryRecord` snapshot model with deterministic ID `{employeeUid}_{YYYY_MM}`.
  - `dot_shot_admin/lib/data/repositories/salary_data_repository.dart` — stateless Firestore repository enforcing admin-only access, Firebase Auth acting UID, deterministic doc ID check, zero salary logging, transactional finalized immutability, and controlled revision archiving to `payroll_records/{id}/revisions`.
  - `dot_shot_admin/lib/features/attendance/controllers/salary_controller.dart` — pure GetX controller consuming `AttendanceController` reactive datasets (zero duplicate attendance/user/leave listeners), single payroll doc subscription cleaned up on switch/disposal, validation, duplicate-save lock, Forgot Checkout resolution map, and reactive role gating on `AuthService.to.currentUserRx`.
  - `dot_shot_admin/lib/features/attendance/bindings/salary_binding.dart` — registers & disposes `SalaryDataRepository` and `SalaryController`.
  - `dot_shot_admin/lib/features/attendance/widgets/monthly_salary_widget.dart` — DotShot-branded (`#090A0F`, `#131620`, `#FF6508`) responsive (`390px`, `800px`, `1920px`) Monthly Salary panel with live calculation, complete reconciliation breakdown, Forgot Checkout admin review panel, confirmation dialogs, controlled revision dialog, and admin-only restriction card.
  - `dot_shot_admin/test/salary_calculator_test.dart` (9 pure engine unit tests covering scenarios 1–15).
  - `dot_shot_admin/test/salary_repository_test.dart` (3 repository/controller/binding/security tests covering scenarios 16–19).
  - `dot_shot_admin/test/monthly_salary_widget_test.dart` (3 widget/responsive/workflow tests covering scenario 20, Forgot Checkout blocking, and manager restriction).
- **Modified:**
  - `dot_shot_admin/lib/core/constants/app_constants.dart` — added `colPayroll = 'payroll_records'` and `colPayrollRevisions = 'revisions'`.
  - `dot_shot_admin/lib/features/attendance/bindings/attendance_binding.dart` — registers and disposes `SalaryBinding`.
  - `dot_shot_admin/lib/features/attendance/screens/attendance_screen.dart` — embeds `MonthlySalaryWidget` when a specific employee is selected.
  - `dot_shot_admin/rules_staging/firestore.rules` — staged strict admin-only `/payroll_records/{recordId}` and immutable `/revisions/{revisionId}` rules (NOT deployed).

### Salary Policy & Formula Decisions
- **Exact formula (decimal-safe integer paise + `BigInt`):**
  - `payableHalfUnits = (fullDays * 2) + halfDays` (`payableDayEquivalents = payableHalfUnits / 2.0`)
  - `perDaySalaryPaise = roundDiv(monthlySalaryPaise, totalWorkingDays)`
  - `finalSalaryPaise = roundDiv(monthlySalaryPaise * payableHalfUnits, totalWorkingDays * 2)` (avoids rounding drift such as `26 * 384.62 = 10000.12`)
  - `totalDeductionsPaise = monthlySalaryPaise - finalSalaryPaise` (exact reconciliation when `totalWorkingDays > 0`; `0` when `totalWorkingDays == 0`).
- **Working days:** Excludes configured `weeklyOffWeekdays` (default `{DateTime.sunday}` matching existing `AttendanceController`), `admin_leaves` (`Week Off`, `Public Holiday`, `Office Leave`), dates before `joiningDate`, and dates after `employmentEndDate` (when provided).
- **Leave handling:** Approved leaves are unpaid (`0.0`); pending leaves are displayed separately and never auto-deducted; rejected leaves defer to actual attendance. Actual attendance is checked first to eliminate double deduction on overlapping dates.
- **Forgot Checkout:** Never auto-classified as absent and never invents checkout times. Flagged for explicit admin-reviewed resolution (`Full Day` / `Half Day` / `Absent`) and blocks Finalize until all unresolved dates are reviewed. Underlying attendance records remain untouched.
- **Zero schema changes** to companion employee app collections.

### Security Implementation
- Strictly admin-only (`admin` / `super_admin`); managers and employees are blocked in UI, controller, repository, and staged `rules_staging/firestore.rules`.
- Acting UID is derived from Firebase Authentication; never trusted from UI forms.
- Salary amounts are never logged or sent in notifications.
- Finalized records cannot be overwritten directly; revisions require a reason (`>= 5` chars), increment `revisionNumber`, and immutably archive the prior snapshot in `/payroll_records/{id}/revisions/rev_{N}`.
- Staged rules were **not deployed**.

### Verification Results (Priority 4)
| Command | Result | Notes |
|---|---|---|
| `flutter analyze --no-pub` | **Exit 0** | `No issues found! (ran in 15.2s)` |
| `flutter test --no-pub test/salary_calculator_test.dart test/salary_repository_test.dart test/monthly_salary_widget_test.dart test/attendance_module_test.dart test/forgot_checkout_calendar_test.dart test/leave_module_test.dart` | **Exit 0** | `+37: All tests passed!` |
| `flutter test --no-pub` | **Exit 0** | `+178: All tests passed!` |
