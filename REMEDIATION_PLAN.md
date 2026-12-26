# DotShot Admin – Complete Remediation & GetX Migration Plan

**Created:** 25 December 2026  
**Phase:** Phase 0 – Project Inspection & Remediation Planning  
**Workspace Root:** `c:\Users\Admin\StudioProjects\dot_shot_admin`  
**Flutter App Root:** `c:\Users\Admin\StudioProjects\dot_shot_admin\dot_shot_admin`  
**Companion Employee App:** `c:\Users\Admin\StudioProjects\dot_shot_digital_attendance_new\dot_shot_digital_attendance`  
**Firebase Project:** `dotshot-digital-attendance`  
**Source Branch:** `virendra_admin` (`de4ed98`) — *note: `main` was untouched*  
**Remediation Branch:** `refactor/getx-security-remediation`  

---

## 0. Git State & Preserved User Changes

- **Recent Commits:**
  - `de4ed98` — Add gitignore configuration
  - `47323ce` — Initial commit - DotShot Admin
- **Branches:** `main`, `virendra_admin` (current HEAD before branching), remotes `origin/main`, `origin/virendra_admin`.
- **Preserved Uncommitted Changes (NOT modified or discarded):**
  - Modified (unstaged): `dot_shot_admin/analysis_options.yaml` (excludes `build/**`, `android/**`, `ios/**`, `web/**`, `windows/**`, `macos/**`, `linux/**`)
  - Modified (unstaged): `dot_shot_admin/pubspec.lock`
  - Untracked: `.gitignore`
  - Untracked: `DOTSHOT_ADMIN_COMPLETE_AUDIT_REPORT.md`
- **Local Tooling Constraints Observed:**
  - `flutter` (`C:\src\flutter\bin\flutter.bat`), `dart`, `git`, and JDK 17 are available.
  - `node`, `npm`, and `firebase` CLI are **NOT found in PATH** — local Firebase Emulator rules testing and Cloud Functions testing/deployment will require installing Node.js + Firebase CLI (or running in CI / on a developer machine with those tools).

---

## 1. Existing Architecture Overview

### Actual vs. Expected Documentation Discrepancies
| Area | Expected / Target | Actual Current State |
|---|---|---|
| `PROJECT_CONTEXT.md` | Present and up to date | **Does not exist** anywhere in the repo (only boilerplate `README.md`). |
| State Management | GetX (`GetxController`, `Obx`, bindings, named routes) | **GetX is NOT installed or used.** Uses `ChangeNotifier` (10 classes: 8 repos + `AuthService` + `ThemeProvider`) + `ListenableBuilder` wired manually in `_DotShotAdminAppState`. |
| Navigation | Centralized GetX routes | Imperative `_selectedIndex` (0–9) + `_navigationHistory` list in `AdminPanelShell` (`lib/app/app.dart`) and **81** direct `Navigator.of()` / `showDialog()` calls. |
| Design Tokens | Bg `#090A0F`, Surface `#131620`, Accent `#FF6508` | Actual `AppColors`: `darkBackground = #0B0F19`, `darkCard = #101726`, `primary = #FF7A00`. |
| Repo Layout | Flat Flutter project | Nested folder: Git root `dot_shot_admin/` contains Flutter app subfolder `dot_shot_admin/dot_shot_admin/`. |
| Companion App Location | `dotshot_attendance` | Located at `c:\Users\Admin\StudioProjects\dot_shot_digital_attendance_new\dot_shot_digital_attendance`. |

### Existing `dot_shot_admin/lib/` Structure (97 Dart Files)
```text
lib/
├── main.dart (37)                       # App startup, orientation, Firebase init, FCM bg handler
├── firebase_options.dart (82)           # Web, Android, iOS, macOS, Windows (no Linux)
├── app/
│   ├── app.dart (661)                   # DotShotAdminApp (manual DI/repo sync) + AdminPanelShell
│   └── theme/ (5 files)                 # app_colors, app_dimensions, app_text_styles, app_theme, theme_provider (ChangeNotifier)
├── core/
│   ├── constants/app_constants.dart (107)
│   ├── responsive/ (2 files)            # responsive_layout (UNUSED), screen_type
│   ├── services/ (10 files)             # auth_service (547, ChangeNotifier), fcm_sender_service (200, CRITICAL SECRET),
│   │                                    # firestore_service (290), notification_service (702), notification_permission_handler (UNUSED),
│   │                                    # storage_service (159), attendance_export_service (556), platform_notification/* (dart:html)
│   └── utils/ (4 files)                 # date_formatter (test-only), universal_file_saver{,_io,_web} (dart:html)
├── features/ (11 modules, 35 files)
│   ├── auth/screens/ (4)                # auth_gate, login, signup, forgot_password
│   ├── dashboard/ (5)                   # screen + attendance_chart (1481), recent_activity_card (1456), quick_action_card, team_attendance_table
│   ├── employees/ (5)                   # screen + add_employee_dialog, employee_card, employee_profile_dialog (887), employee_table
│   ├── attendance/ (8)                  # screen (2669) + 7 widgets/dialogs
│   ├── leave_requests/ (2)              # screen + leave_action_dialog
│   ├── tasks/ (2)                       # screen (1097) + add_task_dialog
│   ├── eod_reports/ (2)                 # screen + eod_detail_dialog
│   ├── chat/ (1)                        # screen (930)
│   ├── notifications/ (2)               # screen (1258) + send_notification_dialog
│   ├── settings/ (1)                    # screen (787)
│   └── profile/ (2)                     # profile_screen (1021), edit_profile_screen (508)
├── models/ (10 files)                   # admin_leave, app_notification, attendance_record, chat_conversation_model,
│                                        # chat_message_model, employee, eod_report, leave_request, task_item, user_model
├── repositories/ (8 ChangeNotifier)     # admin_leave (380), attendance (1409), chat (501), employee (326),
│                                        # eod (202), leave (278), notification (1268), task (291)
└── widgets/
    ├── chat/ (6)                        # chat_header, chat_input (672, FocusNode leak), chat_list, chat_list_item, chat_message_bubble, online_status
    ├── common/ (10)                     # action_button, employee_avatar, empty_state, notification_toast_overlay (UNUSED),
    │                                    # search_input, shimmer_loading (1164), skeleton_loader (UNUSED), stat_card, status_badge, user_avatar (UNUSED)
    └── navigation/ (4)                  # app_header (600), desktop_sidebar (378), mobile_bottom_nav (182), tablet_sidebar (254)
```

### Existing Dependency Flow
```text
DotShotAdminApp (_DotShotAdminAppState)
  ├── ThemeProvider (ChangeNotifier)
  ├── AuthService (ChangeNotifier) ──► FirebaseAuth + users/{uid} snapshot
  └── On Auth: manually instantiates 8 ChangeNotifier Repositories
        ├── EmployeeRepository ──► addListener(_syncEmployeeNames) ──► pushes maps to 5 other repos
        ├── LeaveRepository    ──► addListener(_syncLeavesToAttendance)
        ├── AdminLeaveRepo     ──► addListener(_syncAdminLeavesToAttendance)
        ├── AttendanceRepo     (5 .snapshots() listeners)
        ├── TaskRepository     (1 .snapshots() listener)
        ├── EodRepository      (1 .snapshots() listener)
        ├── NotificationRepo   (7 .snapshots() listeners + client-side event sync writes!)
        └── ChatRepository     (2 .snapshots() listeners)
  └── Total: 22 .snapshots() call sites across lib/
  └── AdminPanelShell: ListenableBuilder(merge: [leave, notif, chat, auth]) rebuilds entire shell
```

### Existing Dependencies (`pubspec.yaml`)
- **Active Firebase:** `firebase_core ^4.15.0`, `firebase_auth ^6.7.0`, `cloud_firestore ^6.10.0`, `firebase_storage ^13.6.0`, `firebase_messaging ^16.7.0`
- **Active UI/Utils:** `flutter_local_notifications ^19.0.0`, `shared_preferences ^2.5.5`, `intl ^0.20.3`, `google_fonts ^8.2.1`, `image_picker ^1.2.3`, `pdf ^3.11.1`, `printing ^5.13.2`, `path_provider ^2.1.5`, `file_saver` (unpinned)
- **To REMOVE:** `googleapis_auth ^2.3.4` (CRITICAL — only used by `fcm_sender_service.dart`), `csv` (unpinned, 0 imports), `share_plus ^10.1.4` (0 imports), `http ^1.6.0` (0 imports)
- **To ADD:** `get` (for GetX state management, DI, routing), `package:web` (if migrating `dart:html`), `file_picker` (if implementing real non-image chat attachments), dev deps `mockito`/`mocktail` or `fake_cloud_firestore` (optional for unit tests).

---

## 2. Summary of Previous Audit & Newly Verified Findings

### Baseline Scores (from `DOTSHOT_ADMIN_COMPLETE_AUDIT_REPORT.md`)
| Category | Baseline | Target |
|---|---:|---:|
| Security | 22 / 100 | 90–95 |
| Firebase Integration | 48 / 100 | 90–95 |
| Functionality | 52 / 100 | 90–95 |
| Performance | 58 / 100 | 90–95 |
| Code Quality | 55 / 100 | 90–95 |
| UI / UX | 74 / 100 | 95 |
| Testing | 42 / 100 | 90–95 |
| **Overall Health** | **50 / 100** | **90–95** |

### Critical Security & Architectural Findings (Verified)
1. **SEC-01 (CRITICAL):** `lib/core/services/fcm_sender_service.dart` embeds the full RSA private key for `firebase-adminsdk-fbsvc@dotshot-digital-attendance.iam.gserviceaccount.com` (key ID `f589...442`) and is **tracked in Git** (`47323ce`). The companion employee app's `backend/fcm_dispatcher/README.md` **already documents** this leaked key and replaces it with `push_dispatch_queue` + server-side dispatcher!
2. **SEC-02 (CRITICAL):** Admin repo `firestore.rules` differs dangerously from the companion employee app's `firestore.rules`:
   - Admin `firestore.rules` allows self-assigned `role: 'manager'` on `users/{userId}` create.
   - Admin `firestore.rules` sets `admin_tokens` to `allow read, write: if isAuthenticated()`.
   - Admin `firestore.rules` allows `create: if isAuthenticated()` on `users/{uid}/notifications` and `admin_notifications`.
   - Admin `firestore.rules` allows unrestricted employee writes on `attendance` and `tasks`.
   - **Conversely**, the employee app's `firestore.rules` is MUCH stricter and covers `notifications` (global), `push_dispatch_queue`, `support_tickets`, `today_notes`, and `admin_tokens` — **but omits `admin_leaves`!**
3. **SEC-03 (CRITICAL — Storage Rules Mismatch!):** Employee app `storage.rules` ONLY allows `profile_images/${request.auth.uid}.jpg` (max 5 MB). Meanwhile, Admin `StorageService.uploadProfileImage()` writes to `profile_images/${uid}_${timestamp}.jpg`! That causes Storage uploads to fail and fall back to **base64 data URLs written into 9 Firestore keys** (risking the 1 MiB document limit). `chat_attachments/` and `exports/` are also denied by `storage.rules`.
4. **SEC-04 (HIGH):** `UserModel.fromMap()` defaults missing `role` to `'admin'` (fail-open client-side access).
5. **SEC-05 (HIGH):** `AuthService` auto-provisions `admin` if email contains `'admin'` and allows offline mock login with any password when `Firebase.apps.isEmpty`.
6. **SEC-06 (MEDIUM):** `android/app/build.gradle.kts` uses `applicationId = "com.example.dot_shot_admin"` and debug signing for `release`. `google-services.json` lists both `com.example.dot_shot_admin` and `com.example.dot_shot_digital_attendance`.
7. **SEC-07 (LOW):** 207 raw `debugPrint()` statements across `lib/`. `web/index.html` retains default title/description.
8. **INFRA-01 (IMPORTANT):** Companion app reveals project operates on **Firebase Spark (Free) tier** using:
   - `backend/fcm_dispatcher` (reads `push_dispatch_queue`)
   - `backend/auto_checkout` (GitHub Actions cron at 22:00 / 22:30 IST)
   - Admin repo's `functions/package.json` targets EOL **Node 18**. Confirm Spark vs Blaze tier before deciding whether push sending uses `push_dispatch_queue` or Cloud Functions!

### Critical Functional & Data-Integrity Bugs
- **Employees:** `EmployeesScreen` passes `employee.id` (e.g. `DDVP203`) instead of `employee.uid` to `toggleEmployeeStatus()` / `deleteEmployee()`; `AddEmployeeDialog` ignores role & `tempPassword`; `EmployeeProfileDialog` missing toggle button; edit dialog lacks validation.
- **Auth:** `LoginScreen` swallows errors (`login()` returns `false` without throwing); `SignUpScreen` creates orphaned Auth accounts (`role: 'admin'` rejected by rules); `ForgotPasswordScreen` ignores new-password fields and displays misleading success text; `Change Password` UI missing.
- **Attendance:** `AttendanceRecord.fromFirestore()` adds **+5h 30m** to live working hours on IST devices (`nowIst` minus local `checkInDt`) and hardcodes `faceVerified: ... || true`; `updateAttendanceTimes()` sets `< 60 min` to `FULL DAY`; `AttendanceCorrectionDialog` doesn't update `Timestamp`s and crashes on certain statuses; inconsistent shift cutoff rules; cross-month blind spot in 7-day chart; `daySummary` conflates holidays with employee leaves.
- **Leaves:** `processLeaveDecision()` writes notification to `.doc(userId.trim())` instead of `targetUid` and overwrites existing check-ins as `Absent` on rejection; `pendingCount` uses filtered list instead of `allRequests`.
- **Notifications:** `_syncAdminNotification()` resets `isRead: false` on refresh/login and duplicates Cloud Functions; double broadcast write; unchunked `WriteBatch` (>500 docs); commented-out date filter row; `NotificationToastOverlay` never mounted.
- **Tasks:** Silent `debugPrint`-only error swallowing; hardcoded fallback employee (`Ritik Pawar` / `DDVP204`); giant empty bottom spacer; free-text due date.
- **EOD Reports:** Month dropdown never filters; `employeeId` mapped to `uid`; `reviewReport()` unwired; unbounded stream; giant bottom spacer.
- **Chat:** Fake attachment picker (3 hardcoded files); unread count always `0`; `isOnline` always `true`; `FocusNode` leak inside `ChatInput.build()`; dead simulation menu items; lastMessage not synced on edit/delete; no push notification sent on admin reply.
- **Settings & Shell:** `SettingsScreen._saveSettings()` is a fake `Future.delayed(300ms)`; global `AppHeader` Export button shows a fake SnackBar; `DesktopSidebar` omits Messages item; mobile header hardcodes `'September 2026 Records'`; sidebars fail to render network/base64 avatars.

---

## 3. Proposed Final GetX Architecture

```text
lib/
├── main.dart                           # Firebase init, FCM bg handler, runApp(DotShotAdminApp)
├── firebase_options.dart
├── app/
│   ├── app.dart                        # GetMaterialApp, initialBinding, getPages, theme, textScaler
│   ├── bindings/
│   │   ├── initial_binding.dart        # Permanent core services + theme + auth + shared data streams
│   │   ├── auth_binding.dart
│   │   ├── shell_binding.dart          # ShellController + Dashboard/Employees/Attendance/etc. controllers
│   │   └── feature_bindings.dart       # Route-scoped bindings (lazyPut) for modal/sub-pages
│   ├── routes/
│   │   ├── app_routes.dart             # Route name constants (/login, /dashboard, /employees, ...)
│   │   ├── app_pages.dart              # List<GetPage> + bindings + transitions
│   │   └── auth_middleware.dart        # GetMiddleware guarding admin/manager routes
│   └── theme/
│       ├── app_colors.dart             # Brand tokens (#090A0F, #131620, #FF6508 + light theme)
│       ├── app_dimensions.dart
│       ├── app_text_styles.dart
│       ├── app_theme.dart
│       └── theme_controller.dart       # GetxController replacing ThemeProvider (SharedPreferences)
├── core/
│   ├── constants/
│   │   └── app_constants.dart          # Collections, statuses, shift policy, excluded IDs
│   ├── exceptions/
│   │   └── app_exception.dart          # Typed auth/firestore/storage/validation errors
│   ├── responsive/
│   │   └── screen_type.dart
│   ├── services/
│   │   ├── auth_service.dart           # GetxService wrapping FirebaseAuth + currentUser Rxn<UserModel>
│   │   ├── firestore_service.dart      # GetxService wrapper, date/IST utils, atomic batch helpers
│   │   ├── storage_service.dart        # GetxService (profile images, chat attachments, exports)
│   │   ├── notification_service.dart   # GetxService (FCM tokens, local banners, foreground stream)
│   │   ├── push_dispatch_service.dart  # GetxService queuing pushes via push_dispatch_queue (NO secret key!)
│   │   ├── attendance_export_service.dart
│   │   ├── logger_service.dart         # kDebugMode-guarded structured logger (replaces 207 debugPrints)
│   │   └── platform_notification/      # Migrated off deprecated dart:html to package:web
│   ├── utils/
│   │   ├── date_formatter.dart         # Single IST-safe date/time & working-hours calculator
│   │   ├── string_utils.dart           # Shared generateInitials(), exclusion helpers
│   │   ├── batch_utils.dart            # Chunked WriteBatch helper (<= 450 ops)
│   │   └── universal_file_saver*.dart  # Migrated to package:web
│   └── widgets/                        # Reusable UI primitives (moved from lib/widgets/common/)
│       ├── action_button.dart
│       ├── employee_avatar.dart
│       ├── empty_state.dart
│       ├── error_state.dart            # Standard retryable error view
│       ├── notification_toast_overlay.dart
│       ├── search_input.dart           # Fixed clear icon + controller sync
│       ├── shimmer_loading.dart        # Split/trimmed reusable skeletons
│       ├── stat_card.dart
│       └── status_badge.dart
├── data/
│   ├── models/                         # Pure Dart models (10 existing + SettingsModel)
│   │   ├── admin_leave.dart
│   │   ├── app_notification.dart
│   │   ├── attendance_record.dart
│   │   ├── chat_conversation_model.dart
│   │   ├── chat_message_model.dart
│   │   ├── employee.dart
│   │   ├── eod_report.dart
│   │   ├── leave_request.dart
│   │   ├── settings_model.dart
│   │   ├── task_item.dart
│   │   └── user_model.dart
│   ├── providers/
│   │   └── shared_firestore_streams.dart  # Single source of truth streams (users, leaves, adminLeaves, attendance)
│   └── repositories/                   # Pure data-access layer (NO ChangeNotifier, NO UI state!)
│       ├── employee_repository.dart
│       ├── attendance_repository.dart
│       ├── leave_repository.dart
│       ├── admin_leave_repository.dart
│       ├── task_repository.dart
│       ├── eod_repository.dart
│       ├── chat_repository.dart
│       ├── notification_repository.dart
│       └── settings_repository.dart
└── features/
    ├── auth/ (controllers/, views/)
    ├── shell/ (controllers/shell_controller.dart, views/admin_shell_view.dart, widgets/ sidebars + header + bottom nav)
    ├── dashboard/ (controllers/, views/, widgets/ — split oversized chart & recent activity)
    ├── employees/ (controllers/, views/, widgets/)
    ├── attendance/ (controllers/, views/, widgets/ — split 2,669-line screen)
    ├── leaves/ (controllers/, views/, widgets/)
    ├── tasks/ (controllers/, views/, widgets/)
    ├── eod_reports/ (controllers/, views/, widgets/)
    ├── chat/ (controllers/, views/, widgets/)
    ├── notifications/ (controllers/, views/, widgets/)
    ├── settings/ (controllers/, views/)
    └── profile/ (controllers/, views/)
```

### Proposed GetX Dependency & Data Flow
```text
InitialBinding (Get.put permanent: true)
  ├── ThemeController (SharedPreferences)
  ├── FirestoreService, StorageService, LoggerService, PushDispatchService
  ├── AuthService (FirebaseAuth.authStateChanges + users/{uid} stream)
  └── AdminNotificationService (initialized AFTER authenticated)

ShellBinding (on entering authenticated shell, disposed on logout!)
  ├── SharedFirestoreStreams (single listener per shared collection!)
  │     ├── usersStream        (1 listener instead of 4!)
  │     ├── leaveRequestsStream (1 listener instead of 3!)
  │     └── adminLeavesStream  (1 listener instead of 2!)
  ├── Pure Repositories (lazyPut, stateless/stream-backed)
  └── Feature GetxControllers (lazyPut, fenix: false, clean onClose() subscription cancel)
        ├── ShellController (selectedIndex, badges via derived RxInt, navigation, export)
        ├── DashboardController
        ├── EmployeesController
        ├── AttendanceController (split: calendar, corrections, admin leave sub-state)
        ├── LeavesController
        ├── TasksController
        ├── EodReportsController
        ├── ChatController
        ├── NotificationsController
        ├── SettingsController
        └── ProfileController

UI Widgets (Obx scoped tightly around reactive leaves — NO top-level full-shell rebuilds!)
```
**Expected Listener Reduction:** From **22 `.snapshots()` call sites** down to **~9 unique active listeners** (eliminating >55% of redundant Firestore reads/listeners on launch!).

---

## 4. Firebase & Companion App Compatibility Matrix

| Collection / Path | Admin App | Employee App (`dot_shot_digital_attendance`) | Unified Security Rule Strategy |
|---|---|---|---|
| `users/{uid}` | Read all, create/edit/delete | Read own (or matching email), create `role=='employee'`, update except `role`/`status` | Keep employee app's `userCreateRoleSafe` / `userSelfUpdateSafe`; require `isAdmin()` for `role` changes & deletes. |
| `users/{uid}/notifications` | Create on leave/task/broadcast | Read/update/delete own | Restrict `create` to `isAdmin() \|\| isManager() \|\| isOwner(uid)` (tighter than admin repo's open `isAuthenticated()`). |
| `users/{uid}/fcm_tokens` | Write/delete on admin login/logout | Read/write/delete own | `isAdmin() \|\| isOwner(uid)`. |
| `attendance/{id}` | Read all, correct, write/delete admin leaves | Create/update own punch (blocked from `isAutoCheckout`, `checkoutType: auto_checkout`, `Forgot Checkout`, company events); read company events | Keep employee app's strict rules + `isAdmin() \|\| isManager()` full access. |
| `admin_leaves/{id}` | Full CRUD | Not yet referenced in employee rules (reads dual-written `attendance` docs) | **ADD rule:** `allow read: if isAuthenticated(); allow write: if isAdmin() \|\| isManager();`. |
| `leave_requests/{id}` | Read all, approve/reject | Read/create/update/delete own while `Pending` | Keep employee app's `ownsRecord` + `Pending` constraints. |
| `tasks/{id}` | Full CRUD | Read/create assigned/own; update except ownership keys | Keep employee app's `affectedKeys` lock; fix admin writing `assignedEmployeeId` = `empId` (not `uid`) while retaining `assignedToUid`. |
| `eod_reports/{id}` | Read (month-bounded), review | Full CRUD own | Keep employee app's `ownsRecord` rules. |
| `chats/{uid}` & `messages` | Read all, send admin msg, edit/soft-delete | Read/create own (`isAdmin == false`) | Keep employee app's rules; verify if employee needs message edit/delete. |
| `notifications` (top-level) | *(Currently unused by admin)* | Global announcements read | Keep rule from employee app; wire admin broadcast optionally if shared. |
| `admin_notifications` | Read, update, delete, broadcast | Create only when `userId == request.auth.uid` | Keep employee app's stricter create rule; stop client-side event sync overwriting `isRead`. |
| `push_dispatch_queue` | **Create jobs** (replaces `FcmSenderService`) | Create restricted jobs (`targetScope: admins` or self) | Keep employee app rule; allow `isAdmin() \|\| isManager()` to create user/broadcast jobs. |
| `today_notes` & `support_tickets` | Future admin view (do not break!) | Active in employee app | Preserve exact rules from employee app. |
| `admin_tokens` & `admin_users` | Read/write on admin login/logout | None | **Strict `isAdmin()` only** (and `isOwner(adminUid)` for `admin_users`). |
| `settings/{docId}` *(new)* | Read/write shift & org rules | Optional future read | `allow read: if isAuthenticated(); allow write: if isAdmin();`. |
| **Storage:** `profile_images/` | Upload admin & employee photos | Upload own `{uid}.jpg` (max 5 MB) | **Extend:** keep owner `{uid}.jpg` rule AND allow `isAdmin()` write/delete on `profile_images/{fileName}`. |
| **Storage:** `chat_attachments/` | Upload attachments | Read/upload in own `{uid}/` | **Add:** `allow read, write` for `isOwner(uid) \|\| isAdmin() \|\| isManager()`, size/type validated. |

**CRITICAL:** Never deploy `firestore.rules`, `storage.rules`, or Cloud Functions without explicit user approval AND Firebase Emulator verification. Never remove legacy multi-key reads in models until `dot_shot_digital_attendance` migrates to canonical field names.

---

## 5. Module-Wise Implementation Sequence

| Step | Phase / Module | Key Work | Verification Gate |
|---:|---|---|---|
| 1 | **Prep & Security Blocker Removal** | Add `get`, remove `googleapis_auth`/`csv`/`share_plus`/`http`, delete `fcm_sender_service.dart`, add `PushDispatchService` (queuing `push_dispatch_queue`), add `LoggerService`, extract `string_utils.dart` / `batch_utils.dart` / `date_formatter.dart`. | `flutter pub get`, `flutter analyze`, unit tests for utils & push payload. |
| 2 | **App Core, Theme & GetX Bootstrap** | Create `app/bindings/`, `app/routes/`, `app/theme/theme_controller.dart` (align tokens), `core/exceptions/`, `GetMaterialApp` in `app.dart`. Migrate `AuthService` to `GetxService` (fix fail-open `UserModel` role, remove email-substring auto-admin, gate offline mock behind test flag). | `flutter analyze`, auth unit & widget tests. |
| 3 | **Data Layer & Shared Streams** | Create `data/models/` (fix `UserModel` default role, `AttendanceRecord` TZ math & `faceVerified`, `EodReport` `employeeId`, `toJson()` serialization), `SharedFirestoreStreams`, and pure stateless `data/repositories/`. | Model & repository unit tests. |
| 4 | **Auth Feature (GetX)** | `AuthController` + `AuthBinding` + views: fix `LoginScreen` error display, fix `ForgotPasswordScreen` copy/fields, gate `SignUpScreen` (disable open admin self-signup or pending approval flow). | `login_flow_test`, `forgot_password_test`, `signup_flow_test`. |
| 5 | **Shell & Navigation (GetX)** | `ShellController` + `AdminShellView` + updated sidebars/header/mobile nav: add Messages to `DesktopSidebar`, reuse `EmployeeAvatar`, fix dynamic mobile subtitle, mount `NotificationToastOverlay`, replace fake Export SnackBar with real module export routing. | Navigation & shell widget tests (mobile/tablet/desktop). |
| 6 | **Dashboard Feature (GetX)** | `DashboardController` + views/widgets: wire `StatCard.onTap`, fix `daySummary` holiday separation, fix 7-day cross-month chart, split `attendance_chart.dart` & `recent_activity_card.dart`. | `dashboard_screen_test` (expanded). |
| 7 | **Employees Feature (GetX)** | `EmployeesController` + views/widgets: fix `employee.uid` bug on toggle/delete, add status toggle to profile dialog, add edit validation, fix random Emp ID regeneration on keystroke, document Auth provisioning requirement (Spark vs Blaze). | Employee unit & widget tests. |
| 8 | **Attendance Feature (GetX)** | `AttendanceController` + split 2,669-line `attendance_screen.dart` into modular widgets: fix `< 60m => FULL DAY`, fix `_updateLocalRecord`, fix `AttendanceCorrectionDialog` Timestamps/status/faceVerified, unify shift cutoffs, ensure `admin_leaves` rule readiness. | Attendance math, TZ, correction & export tests. |
| 9 | **Leave Requests Feature (GetX)** | `LeavesController` + views: fix `pendingCount` from `allRequests`, fix `processLeaveDecision` `targetUid` & non-destructive rejection, pass `photoUrl`, complete `typeFilter`. | Leave approval/rejection unit & widget tests. |
| 10 | **Tasks & EOD Reports Features (GetX)** | `TasksController` + `EodReportsController`: surface task SnackBars/errors, remove hardcoded `'Ritik Pawar'`, add DatePicker, remove giant bottom spacers, bind EOD month filter to Firestore query, wire `reviewReport()`. | Task & EOD unit & widget tests. |
| 11 | **Chat Feature (GetX)** | `ChatController` + views: deduplicate `_MobileChatViewScreen`, fix `FocusNode` leak, subscribe to `chats/{uid}` for real `unreadCount`/`lastMessage`, real attachment upload via `StorageService`, push on reply, remove simulation stubs, sync `lastMessage` on edit/delete. | Chat unread, send/edit/delete & widget tests. |
| 12 | **Notifications, Settings & Profile (GetX)** | `NotificationsController` (remove `isRead`-resetting client sync, fix double broadcast, restore date filters, chunk batches), `SettingsController` (real Firestore persistence or explicit read-only), `ProfileController` (add Change Password UI with re-auth, remove `defaultAdmin` fallback). | Notification, settings & profile tests. |
| 13 | **Unified Rules, Platform & Build Hardening** | Draft unified `firestore.rules` + `storage.rules` (DO NOT deploy without approval), update `firestore.indexes.json`, upgrade `functions/package.json` to Node 20/22 (if used), update `web/index.html`, migrate `dart:html` → `package:web`, remove all old `ChangeNotifier` / dead files, verify Android `applicationId` & release signing config notes. | `flutter clean && flutter pub get && flutter analyze && flutter test && flutter build apk --release` (noting signing status). |
| 14 | **Final Reports & Documentation** | Generate all 9 required reports (`GETX_MIGRATION_REPORT.md`, `SECURITY_HARDENING_REPORT.md`, `FIREBASE_AUDIT_REPORT.md`, `FUNCTIONALITY_TEST_REPORT.md`, `PERFORMANCE_OPTIMIZATION_REPORT.md`, `UI_UX_IMPROVEMENT_REPORT.md`, `COMPLETE_TEST_RESULTS.md`, `PROJECT_CONTEXT.md`, `FINAL_APPLICATION_HEALTH_REPORT.md`) with evidence-based scores. | Cross-checked against actual files & command outputs. |

---

## 6. Testing & Verification Strategy

1. **Pure Dart Unit Tests (`test/unit/`):**
   - `user_model_test.dart` (fail-closed default role, multi-key parsing, safe `toJson()`)
   - `attendance_record_test.dart` (IST working-hour math, no +5h 30m shift, `faceVerified` not hardcoded)
   - `date_formatter_test.dart`, `string_utils_test.dart`, `batch_utils_test.dart`
   - `attendance_rules_test.dart` (`< 60m`, half-day, full-day, shift cutoff consistency)
   - `leave_decision_test.dart` (`targetUid` fallback, rejection preserves existing check-in)
   - `notification_sync_test.dart` (read-state preservation, exclusions, dedup, date filters)
   - `chat_model_test.dart` (unread counts, `lastMessage` sync, soft-delete)
2. **GetX Controller Tests (`test/controllers/`):**
   - Auth, Employees (`uid` vs `id`), Attendance, Leaves (`pendingCount` invariant), Tasks (error surfacing), EOD (month filter), Chat, Notifications, Settings, Profile, Theme.
   - Verify `Get.reset()` isolation and `onClose()` subscription disposal.
3. **Widget & Integration Tests (`test/widgets/`):**
   - Login error banner, ForgotPassword accurate UX, Signup gating, Dashboard responsive (390/800/1920), Employees toggle/delete/edit, Profile logout & Change Password, Shell navigation & badges.
4. **Firebase Rules & Functions Tests (Requires Node.js + Firebase CLI):**
   - Reconciled `firestore.rules` + `storage.rules` emulator suite testing BOTH employee and admin personas.
   - Fix stale `scratch/test_cloud_functions.js` export names (`onAttendanceWritten`, etc.).
5. **CLI Quality Gate:**
   - `flutter analyze` (0 errors, 0 warnings)
   - `flutter test` (all passing)
   - `flutter build apk --release` (with explicit check on signing config & `applicationId`).

---

## 7. High-Impact Files Requiring Modification / Creation / Removal

- **DELETE (Security / Dead Code):**
  - `lib/core/services/fcm_sender_service.dart` (**CRITICAL secret removal**)
  - `lib/core/responsive/responsive_layout.dart`
  - `lib/core/services/notification_permission_handler.dart`
  - `lib/widgets/common/skeleton_loader.dart`
  - `lib/widgets/common/user_avatar.dart`
- **MAJOR REWRITE / SPLIT:**
  - `lib/app/app.dart` (GetMaterialApp + bindings + routes)
  - `lib/core/services/auth_service.dart` (`GetxService`, remove mock bypass & substring auto-admin)
  - `lib/core/services/firestore_service.dart` (fix `processLeaveDecision`, remove `FcmSenderService`, add `PushDispatchService`)
  - `lib/core/services/storage_service.dart` (fix path convention, eliminate 9-field base64 bloat)
  - `lib/repositories/*` (all 8 converted from `ChangeNotifier` to stateless repositories + `SharedFirestoreStreams`)
  - `lib/features/attendance/screens/attendance_screen.dart` (2,669 lines → split widgets + `AttendanceController`)
  - `lib/features/dashboard/widgets/attendance_chart.dart` (1,481 lines → split)
  - `lib/features/dashboard/widgets/recent_activity_card.dart` (1,456 lines → split)
  - `lib/features/notifications/screens/notifications_screen.dart` (1,258 lines → split + restore date filter)
  - `lib/features/chat/screens/chat_screen.dart` & `lib/widgets/chat/chat_input.dart` (FocusNode leak, real attachments, deduplicate mobile view)
  - `lib/models/user_model.dart`, `attendance_record.dart`, `eod_report.dart`, `employee.dart`
  - `firestore.rules`, `storage.rules` *(unified copy staged for review — NOT deployed without approval)*
  - `pubspec.yaml`, `web/index.html`, `android/app/build.gradle.kts` (report/template for release keystore & package ID), `functions/package.json` & `functions/index.js`

---

## 8. Critical Risks, Blockers & Decisions Needed Before Phase 1

1. **Key Compromise (Immediate Human Action Required):**
   - The service account private key in Git commit `47323ce` (`firebase-adminsdk-fbsvc@...`, key ID `f589...442`) must be **revoked/deleted in Google Cloud Console** by an authorized operator, and Git history rewritten (`git filter-repo`) with team coordination. Code removal alone does **not** revoke the leaked credential.
2. **Firebase Plan Confirmation (Spark vs. Blaze):**
   - Companion app docs state **Firebase Spark (Free) tier** using `push_dispatch_queue` + GitHub Actions (`auto_checkout`), while `dot_shot_admin` contains `functions/index.js` (Node 18). **Decision needed:** Should admin-to-employee pushes enqueue `push_dispatch_queue` (Spark-compatible) or use Cloud Functions?
3. **Production Android Package ID & Release Keystore:**
   - `build.gradle.kts` uses `com.example.dot_shot_admin` and debug signing. **Decision needed:** What final `applicationId` and keystore setup should be used for production release? (Changing `applicationId` requires updating `google-services.json` and Firebase Console.)
4. **Employee Provisioning (Admin Creating Login Accounts):**
   - Creating Firebase Auth accounts for new employees without signing out the admin requires either a trusted backend/Cloud Function OR a secondary `FirebaseApp` instance. Confirm preferred approach given Spark vs. Blaze.
5. **Local Node.js / Firebase CLI Missing:**
   - `node`, `npm`, and `firebase` are not installed in this environment, blocking local Firestore rules emulator tests and Cloud Functions checks until installed.
6. **Color Palette Alignment:**
   - Prompt specifies `#090A0F` / `#131620` / `#FF6508`; existing `AppColors` uses `#0B0F19` / `#101726` / `#FF7A00`. **Confirm** whether to switch tokens to `#090A0F` / `#131620` / `#FF6508` during Phase 6 (UI/UX).
7. **Unified `firestore.rules` & `storage.rules`:**
   - Reconciling both repos requires care because both apps write to shared collections (`users`, `attendance`, `leave_requests`, `tasks`, `eod_reports`, `chats`, `admin_notifications`, `push_dispatch_queue`). No rules will be deployed without approval.
8. **Admin Self-Signup Policy:**
   - Recommend disabling open public admin self-signup on `LoginScreen` (invite-only / existing admin creates accounts). Confirm before removing the UI link.
9. **Settings Schema & Shift Rules:**
   - Confirm authoritative shift rules (`10:30 AM` start, `10:45 AM` late cutoff, `07:00 PM` end, `480` min vs `510` min, half-day threshold) before persisting `settings` to Firestore.

---

## 9. Phase 0 Completion Checklist

- [x] Inspected full project structure and all 97 Dart files (with line counts)
- [x] Read `DOTSHOT_ADMIN_COMPLETE_AUDIT_REPORT.md` completely; confirmed `PROJECT_CONTEXT.md` does not exist
- [x] Inspected `pubspec.yaml`, `firebase.json`, `firestore.rules`, `firestore.indexes.json`, `functions/package.json`, `functions/index.js`, `android/app/build.gradle.kts`, `web/index.html`
- [x] Inspected Git status, branches, commits, and preserved all uncommitted changes
- [x] Created dedicated remediation branch `refactor/getx-security-remediation` (without modifying `main`)
- [x] Inspected companion employee app (`dot_shot_digital_attendance_new/dot_shot_digital_attendance`): `firestore.rules`, `storage.rules`, `pubspec.yaml`, `backend/fcm_dispatcher/README.md`, `backend/auto_checkout/README.md`
- [x] Mapped exact `ChangeNotifier`/`ListenableBuilder` usages and all 22 `.snapshots()` listeners
- [x] Created `REMEDIATION_PLAN.md`
- [ ] **Awaiting user approval & decisions on Section 8 before modifying source code in Phase 1**
