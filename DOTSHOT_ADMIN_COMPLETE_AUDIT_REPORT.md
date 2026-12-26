# DotShot Admin App — Complete End-to-End Audit Report

**Audit Date:** 25 December 2026  
**Project Path:** `c:\Users\Admin\StudioProjects\dot_shot_admin\dot_shot_admin`  
**Firebase Project:** `dotshot-digital-attendance`  
**Git Branch:** `main` (tracking `origin/main`)  
**Recent Commits:**
- `de4ed98` — Add gitignore configuration
- `47323ce` — Initial commit - DotShot Admin

**Working-Tree Status (before this audit report):**
- Modified (unstaged): `dot_shot_admin/analysis_options.yaml` (excludes `build/**`, `android/**`, `ios/**`, `web/**`, `windows/**`, `macos/**`, `linux/**` from analyzer)
- Modified (unstaged): `dot_shot_admin/pubspec.lock`
- Untracked: `.gitignore`

**Audit Constraint Compliance:** No application source code or existing files were modified or deleted. All findings below are verified against actual source files. Secret values (RSA private key, API keys, service account key material) are **never** printed in this report.

---

## Executive Summary

**DotShot Admin** is a multi-platform Flutter admin panel (targeting Web, Android, iOS, Windows, macOS) backed by Firebase (`firebase_auth`, `cloud_firestore`, `firebase_storage`, `firebase_messaging`, and Node.js Cloud Functions). While the visual UI is largely polished, responsive, and passes `flutter analyze --no-pub` (0 issues) and `flutter test --no-pub` (50/50 tests passing), **the application is NOT ready for production release** due to **critical security vulnerabilities, silent data-integrity bugs, broken/mocked core flows, and missing Firestore security rules**.

### Top 5 Production Blockers (Fix Before Any Release)
1. **CRITICAL — Firebase Admin SDK Service Account Private Key Embedded in Client Code & Committed to Git:** `lib/core/services/fcm_sender_service.dart` embeds the full RSA private key for `firebase-adminsdk-fbsvc@dotshot-digital-attendance.iam.gserviceaccount.com` directly inside the Flutter client app, and it is tracked in Git commit `47323ce` pushed to `origin/main`.
2. **CRITICAL — Privilege Escalation & Open Token Exposure in `firestore.rules`:**
   - Any user can self-create a profile with `role: 'manager'` (`request.resource.data.role != 'admin'` fails to block `'manager'`), gaining full read access to all users, attendance, leaves, EOD reports, chats, and write access to tasks/leave approvals.
   - `admin_tokens/{tokenId}` allows `read, write: if isAuthenticated()` — any employee can read, modify, or delete all admin FCM tokens.
   - `admin_leaves` collection has **no rule at all** in `firestore.rules` (defaults to **DENY ALL**).
   - `UserModel.fromMap()` defaults a missing `role` field to `'admin'`, granting client-side admin panel access to any user doc without a role.
3. **CRITICAL — Broken Admin Sign-Up & Password Reset Flows:**
   - `SignUpScreen` allows open self-registration with `role: 'admin'`, which Firestore rules block — creating orphaned Firebase Auth accounts with no Firestore profile.
   - `ForgotPasswordScreen` asks users to type a *New Password* and *Confirm Password*, then **ignores both** and sends a reset email while falsely displaying *"Your account password has been updated securely."*
4. **CRITICAL — Broken Employee Status Toggle & Delete (`employee.id` vs `employee.uid`):** `EmployeesScreen` passes `employee.id` (e.g. `DDVP203`) instead of Firestore document ID `employee.uid` to `toggleEmployeeStatus()` and `deleteEmployee()`, causing `NOT_FOUND` failures.
5. **CRITICAL — Silent Data Corruption & Read-State Reset Bugs:**
   - `AttendanceRecord.fromFirestore()` subtracts local-timezone `checkInDt` from shifted `FirestoreService.nowIst`, adding **+5h 30m** to live working hours on IST devices, and hardcodes `faceVerified: ... || true`.
   - `AttendanceRepository.updateAttendanceTimes()` assigns **`FULL DAY`** when net worked minutes `< 60`.
   - `NotificationRepository._syncAdminNotification()` writes `'isRead': false, 'read': false` with `merge: true` on every refresh/login, **resetting read notifications back to unread** and duplicating work already done by Cloud Functions.
   - `FirestoreService.processLeaveDecision()` writes notifications to `.doc(userId.trim())` instead of resolved `targetUid` and overwrites existing attendance docs as `Absent` when rejecting a leave.

---

## A. Project Overview

### Documentation & Architecture Discrepancy (Important)
| Audit Expectation | Actual Repository State |
|---|---|
| `PROJECT_CONTEXT.md` | **Does NOT exist** anywhere in the repository. Only the default Flutter boilerplate `dot_shot_admin/README.md` exists. |
| GetX state management & controllers | **GetX is NOT used at all.** There is no `get` dependency in `pubspec.yaml` and no `controllers/` directory. The app uses `ChangeNotifier` repositories + `ListenableBuilder` wired manually in `_DotShotAdminAppState` (`lib/app/app.dart`). |
| Design tokens: Bg `#090A0F`, Surface `#131620`, Accent `#FF6508` | Actual tokens in `lib/app/theme/app_colors.dart`: `darkBackground = #0B0F19`, `darkCard = #101726`, `primary = #FF7A00`. |
| Standard spacing 16/12, Title 16px, Subtitle 11px | `AppDimensions` has 2/4/6/8/12/16/20/24/32/40; `AppTextStyles.h1()` is 24px, `h2()` 18px, `h3()` 15px, `body()` 14px, `caption()` 11px. Mobile header uses 16px title / 11px subtitle. |
| Nested directory layout | Root repo contains another `dot_shot_admin/` subfolder where the actual Flutter project lives (`c:\Users\Admin\StudioProjects\dot_shot_admin\dot_shot_admin\`). |

### Folder Structure (`dot_shot_admin/lib/`)
```text
lib/
├── main.dart                     # App startup, orientation, Firebase.initializeApp, FCM bg handler
├── firebase_options.dart         # FlutterFire config for web, android, ios, macos, windows (no linux)
├── app/
│   ├── app.dart                  # DotShotAdminApp (root DI/lifecycle) + AdminPanelShell (navigation shell)
│   └── theme/                    # app_colors.dart, app_dimensions.dart, app_text_styles.dart, app_theme.dart, theme_provider.dart
├── core/
│   ├── constants/app_constants.dart
│   ├── responsive/               # responsive_layout.dart (UNUSED), screen_type.dart
│   ├── services/                 # auth_service, fcm_sender_service, firestore_service, notification_service,
│   │                             # notification_permission_handler (UNUSED), storage_service, attendance_export_service
│   │   └── platform_notification/# Conditional stub/web imports (uses deprecated dart:html)
│   └── utils/                    # date_formatter.dart (only used in test), universal_file_saver{,_io,_web}.dart
├── features/
│   ├── auth/screens/             # auth_gate, login_screen, signup_screen, forgot_password_screen
│   ├── dashboard/                # dashboard_screen + attendance_chart, quick_action_card, recent_activity_card, team_attendance_table
│   ├── employees/                # employees_screen + add_employee_dialog, employee_card, employee_profile_dialog, employee_table
│   ├── attendance/               # attendance_screen (2,791 lines) + 7 widgets/dialogs
│   ├── leave_requests/           # leave_requests_screen + leave_action_dialog
│   ├── tasks/                    # tasks_screen + add_task_dialog
│   ├── eod_reports/              # eod_reports_screen + eod_detail_dialog
│   ├── chat/                     # chat_screen
│   ├── notifications/            # notifications_screen + send_notification_dialog
│   ├── settings/                 # settings_screen
│   └── profile/                  # profile_screen, edit_profile_screen
├── models/                       # 10 models: admin_leave, app_notification, attendance_record, chat_conversation_model,
│                                 # chat_message_model, employee, eod_report, leave_request, task_item, user_model
├── repositories/                 # 8 ChangeNotifier repos: admin_leave, attendance, chat, employee, eod, leave, notification, task
└── widgets/
    ├── chat/                     # chat_header, chat_input, chat_list, chat_list_item, chat_message_bubble, online_status
    ├── common/                   # action_button, employee_avatar, empty_state, notification_toast_overlay (UNUSED),
    │                             # search_input, shimmer_loading, skeleton_loader (UNUSED), stat_card, status_badge, user_avatar (UNUSED)
    └── navigation/               # app_header, desktop_sidebar, mobile_bottom_nav, tablet_sidebar
```

### Dependencies (`pubspec.yaml`, SDK `^3.12.0`)
| Package | Version | Status / Audit Note |
|---|---|---|
| `firebase_core` / `firebase_auth` / `cloud_firestore` / `firebase_storage` / `firebase_messaging` | `^4.15.0` / `^6.7.0` / `^6.10.0` / `^13.6.0` / `^16.7.0` | Active core backend integration. |
| `flutter_local_notifications` | `^19.0.0` | Active (Android/iOS local banners & channels). |
| `shared_preferences` | `^2.5.5` | Used only by `ThemeProvider`. |
| `intl` | `^0.20.3` | Active date/time formatting. |
| `google_fonts` | `^8.2.1` | Active (`Manrope`, `Inter`). Fetches fonts over HTTP on first load unless bundled locally (risk on offline/low-end Android). |
| `image_picker` | `^1.2.3` | Active in profile & employee dialogs. |
| `pdf` / `printing` / `path_provider` / `file_saver` | `^3.11.1` / `^5.13.2` / `^2.1.5` / **unpinned** | Active in `AttendanceExportService` & `UniversalFileSaver`. `file_saver` should be pinned. |
| `googleapis_auth` | `^2.3.4` | **CRITICAL RISK** — used exclusively by `FcmSenderService` with hardcoded service-account private key. Must be removed after migrating push sending to Cloud Functions / backend. |
| `csv` | **unpinned** | **UNUSED** direct dependency (`AttendanceExportService` hand-rolls CSV escaping). |
| `share_plus` | `^10.1.4` | **UNUSED** direct dependency. |
| `http` | `^1.6.0` | **UNUSED** direct dependency (zero `package:http/` imports in `lib/`). |

### Firebase & Platform Integration
- **Project ID:** `dotshot-digital-attendance` (`firebase.json`, `android/app/google-services.json`, `lib/firebase_options.dart`, `web/firebase-messaging-sw.js`).
- **Configured Platforms:** Android, iOS, macOS, Web, Windows. **Linux throws `UnsupportedError`.**
- **Android Build (`android/app/build.gradle.kts`):**
  - `applicationId = "com.example.dot_shot_admin"` (default placeholder; `google-services.json` also lists `com.example.dot_shot_digital_attendance`).
  - `release` build uses `signingConfigs.getByName("debug")` (debug signing key for release!).
- **Cloud Functions (`functions/package.json`, `functions/index.js`):**
  - Targets **Node.js 18** (`"engines": { "node": "18" }`), which is EOL/deprecated on Firebase Cloud Functions.
  - Exports 7 triggers: `sendAdminNotification`, `sendUserNotification`, `onAttendanceWritten`, `onLeaveRequestWritten`, `onEodReportWritten`, `onTaskWritten`, `onUserWritten`.
  - No HTTPS callable functions exist for admin user creation/deletion, settings persistence, or push broadcasts.

### Navigation & Routing
- Imperative index-based state navigation (`_selectedIndex` 0–9 + `_navigationHistory` list) in `AdminPanelShell` (`lib/app/app.dart`). No named routes or `go_router`.
- `ChatScreen` (index 6) and profile sub-sections (3, 5, 7, 8) are pushed via `Navigator.of(context).push(MaterialPageRoute(...))`.
- **Navigation Discrepancies:**
  - `DesktopSidebar` omits the **Messages** item (only accessible via `AppHeader` icon or Profile screen), whereas `TabletSidebar` includes it.
  - Mobile `MobileBottomNav` shows only 5 tabs: Dashboard (0), Employees (1), Tasks (4), Attendance (2), Profile (9). Other modules (Leaves, EOD, Messages, Notifications, Settings) are accessed from Profile/Header/Quick Actions.
  - `NotificationToastOverlay` is **never mounted** in `AdminPanelShell` or `DotShotAdminApp`, so foreground toast events pushed to `AdminNotificationService.onForegroundNotification` are dropped silently.
  - Clicking **Export** in the top `AppHeader` on ANY screen triggers `_exportCurrentView()` which shows a **fake success SnackBar** without exporting any file!

---

## B. Screen-by-Screen Review

| Screen | File | Existing Functionality | UI Condition | Working Features | Broken Features | Missing Features | Recommendations |
|---|---|---|---|---|---|---|---|
| **AuthGate** | `lib/features/auth/screens/auth_gate.dart` | Switches between Login, SignUp, ForgotPassword with fade animation. | Clean, minimal. | Smooth view switching. | None in view switcher itself. | No route persistence / deep linking. | Keep; remove self-signup route if admin accounts are invite-only. |
| **LoginScreen** | `lib/features/auth/screens/login_screen.dart` | Email/password login + theme toggle + links to SignUp & ForgotPassword. | Good responsive card layout, dark/light support, animated entry. | Form validation, password toggle, loading spinner. | **Confirmed bug:** `_handleLogin()` catches exceptions from `widget.authService.login()`, yet `AuthService.login()` returns `false` and stores error in `_errorMessage` **without throwing** — so login error banner **never displays**! Also offline fallback accepts any email with `admin`/`dotshot` when Firebase is uninitialized. | "Remember Me" UI control; Enter-key submit (`onFieldSubmitted`). | Read `widget.authService.errorMessage` when `login()` returns `false`; remove offline mock fallback in production builds. |
| **SignUpScreen** | `lib/features/auth/screens/signup_screen.dart` | Admin registration form (name, email, phone, password, confirm). | Clean responsive form. | Validation, loading state, password visibility toggles. | **Confirmed bug:** Public self-signup requests `role: 'admin'`, which `firestore.rules` blocks (`PERMISSION_DENIED`), leaving orphaned Firebase Auth users. `_designationController` initialized to `'Admin Manager'` is never rendered. | Admin invite / approval mechanism; phone format validation. | Restrict admin account creation to existing admins / Cloud Function, or create pending accounts requiring root approval. |
| **ForgotPasswordScreen** | `lib/features/auth/screens/forgot_password_screen.dart` | Email + "New Password" + "Confirm New Password" form. | Clean card layout, success state. | Sends Firebase password reset email. | **Confirmed bug (Severe UX):** Collects `newPassword` & `confirmPassword`, completely ignores them in `AuthService.resetPassword()`, and falsely tells the user *"Your account password has been updated securely."* | Accurate copy explaining reset link email delivery; resend cooldown. | Remove the new-password inputs and update success copy to tell the user to check their email inbox. |
| **DashboardScreen** | `lib/features/dashboard/screens/dashboard_screen.dart` | Quick Actions, 8 KPI StatCards, `AttendanceChart` (60%), `RecentActivityCard` (40%), `TeamAttendanceTable`. | Well-structured, responsive across mobile/tablet/desktop; passes widget tests at 390px, 800px, 1920px. | Real-time KPI cards, skeleton loader, quick action bottom sheet (mobile). | `dueTodayCount` check fails for non-`YYYY-MM-DD` due dates; `AttendanceChart` & `RecentActivityCard` rely on `daySummary` which mixes admin leaves into `Leave` count; cross-month 7-day chart drops adjacent month data. | Pull-to-refresh on mobile; tap navigation on KPI cards (`StatCard.onTap` is never wired!). | Wire `StatCard.onTap` to navigate to filtered views; fix `AttendanceChart` & `daySummary` logic; split 1,615-line `attendance_chart.dart` and 1,540-line `recent_activity_card.dart`. |
| **EmployeesScreen** | `lib/features/employees/screens/employees_screen.dart` | Search, department filter, Add Employee, view/edit/toggle/delete employee. | Good table (desktop) & card (mobile) layouts; skeleton & error states present. | Real-time Firestore listing, search, dept filter, profile modal, photo upload (when Storage works). | **Confirmed bugs:** (1) `toggleEmployeeStatus(employee.id, ...)` and `deleteEmployee(employee.id)` pass `employee.id` instead of Firestore doc ID `employee.uid`! (2) `AddEmployeeDialog` lets user pick `manager`/`admin` role, but `addEmployee()` silently forces `role: 'employee'` and ignores `tempPassword` (so added employees **cannot log in**). (3) `EmployeeProfileDialog` never renders a button for `onToggleStatus`! (4) `_onNameChanged` regenerates random Emp ID on every keystroke. (5) `_EditEmployeeDialog` has no input validation. | Creating Firebase Auth credentials for new employees (via Cloud Function); cascading cleanup on delete; excluding `DDRP145`/`DDUS111` if intended. | Pass `employee.uid` for status toggle/delete; add status toggle button in dialog; add form validation in edit dialog; implement callable Cloud Function for provisioning/deleting Auth users. |
| **AttendanceScreen** | `lib/features/attendance/screens/attendance_screen.dart` | Daily/monthly attendance calendar, KPI cards, search/filter, manual correction, admin leave declaration, real CSV/PDF export. | Feature-rich, responsive, but file is **2,791 lines**. | Real CSV & PDF daily/monthly exports via `AttendanceExportService`; date picker; calendar; detail modal. | **Confirmed bugs:** (1) `admin_leaves` collection missing from `firestore.rules` (DENY ALL if deployed). (2) `AttendanceCorrectionDialog` hardcodes `faceVerified: true`, fails to update `checkInTime`/`checkOutTime` Timestamps, and crashes if `status` is `'Office Leave'`, `'Public Holiday'`, `'Emergency Leave'`, `'Custom Leave'`, or `'Not Checked In'`. (3) `AttendanceRecord.fromFirestore()` adds +5h 30m to live work hours on IST devices and hardcodes `faceVerified: ... \|\| true`. (4) `updateAttendanceTimes()` sets `< 60m` to `FULL DAY` and `_updateLocalRecord()` overwrites wrong date's row in `_todayRecords`. (5) Mobile header subtitle hardcodes `'September 2026 Records'`. | Real pagination/chunking for large teams; consistent shift cutoff enforcement matching Settings. | Decompose `attendance_screen.dart` into smaller widgets; fix timestamp/status bugs; add `admin_leaves` rule to `firestore.rules`. |
| **LeaveRequestsScreen** | `lib/features/leave_requests/screens/leave_requests_screen.dart` | Search, status filter, leave type filter, approve/reject with remarks dialog. | Clean cards, responsive filters, loading/error/empty states. | Real-time Firestore list, atomic batch approval/rejection dialog, remarks saved. | **Confirmed bugs:** (1) `LeaveRepository.pendingCount` uses filtered `requests` instead of `allRequests`, breaking sidebar badge when filtering! (2) `typeFilter` dropdown misses `'Sick Leave'`, `'Emergency Leave'`, `'Half Day Leave'`. (3) `EmployeeAvatar` omits `photoUrl: req.photoUrl`. (4) `processLeaveDecision()` writes notification to `.doc(userId.trim())` instead of `targetUid` and marks attendance `Absent` on rejection even if employee checked in! | Pull-to-refresh; dynamic leave type filter populated from records; cancel/undo decision audit log. | Fix `pendingCount`, `targetUid`, and rejection attendance behavior; pass `photoUrl` to `EmployeeAvatar`. |
| **TasksScreen** | `lib/features/tasks/screens/tasks_screen.dart` | Search, status filter, create/edit/delete tasks, toggle completion, status dropdown, task detail modal. | Modern card design, responsive 2-col (desktop) / 1-col (mobile) layout. | Task CRUD calls hit Firestore; detail modal handles narrow screens well. | **Confirmed bugs:** (1) `addTask`, `updateTask`, `deleteTask` catch errors with `debugPrint` only — **no error or success SnackBars**! (2) No error state UI when `repo.errorMessage != null`. (3) Giant empty spacer `SizedBox(height: isMobile ? 600 : 490)` at bottom of scroll view. (4) `AddTaskDialog` falls back to hardcoded employee `'Ritik Pawar'` (`DDVP204`) if employee list is empty, and can crash `DropdownButton` if edited assignee isn't in `items`. | Real date picker for due date (currently plain text `'Today, 6:00 PM'`); notification on task reassignment/edit. | Remove bottom spacer; show SnackBars & error view; replace free-text due date with date picker; handle empty employee list cleanly. |
| **EodReportsScreen** | `lib/features/eod_reports/screens/eod_reports_screen.dart` | Search, month dropdown, desktop table / mobile cards, detail dialog. | Clean table/card layout. | Listing, search, and detail dialog work. | **Confirmed bugs:** (1) Month dropdown calls `repo.setSelectedMonth()`, **which NEVER filters reports**! (2) `EodReport.fromFirestore()` sets `employeeId: uid` instead of reading `employeeId`/`empId`. (3) Giant empty spacer `SizedBox(height: 460)` at bottom. (4) `EmployeeAvatar` omits `photoUrl`. (5) No error state UI; streams entire `eod_reports` collection forever with no limit/date range. | Actual month-based Firestore query; admin "Mark as Reviewed" button (repository method `reviewReport()` exists but is **never wired to UI**!). | Filter `EodRepository` by `_selectedMonth` in Firestore; wire `reviewReport()` in `EodDetailDialog`; fix `employeeId` mapping; remove bottom spacer. |
| **ChatScreen** | `lib/features/chat/screens/chat_screen.dart` | Two-panel chat (desktop/tablet), push-navigation mobile chat, edit & soft-delete messages, canned responses. | Polished bubbles and layout. | Real-time message send/edit/soft-delete for text messages; date separators; animations. | **Confirmed bugs:** (1) **Fake attachments:** `ChatInput._showAttachmentPicker()` displays 3 hardcoded fake filenames and **never picks/uploads real files** (`attachmentUrl` is always `null`). (2) **Unread badge always 0:** `ChatRepository` never reads `chats/{uid}` parent docs. (3) **Hardcoded `isOnline: true`** for all employees. (4) `sendMessage()` swallows errors and leaves failed optimistic messages in chat; never sends FCM push to employee. (5) `ChatInput` allocates a new `FocusNode()` inside `build()` (**memory leak**). (6) `ChatHeader` shows dead menu items (`Simulate Reply`, `Auto-reply Simulation`, `Clear Chat Messages`) that do nothing. (7) Deleting/editing the last message doesn't update parent `chats/{uid}.lastMessage`. | Real file/image picker + Firebase Storage upload (`uploadChatAttachment` exists but unused); real presence/online tracking; message error retry; attachment preview/open on tap; FCM push on admin reply. | Deduplicate `_MobileChatViewScreen`; fix `FocusNode` leak; integrate real attachment upload + unread count listener; remove simulation stubs from `ChatHeader`. |
| **NotificationsScreen** | `lib/features/notifications/screens/notifications_screen.dart` | Date-grouped notification feed, category chips, unread toggle, search, mark read / mark all read, delete / clear all, broadcast dialog. | Clean grouped cards, rich icons/colors. | Real-time Firestore stream, mark read, delete, clear all, search, category filter, Load More. | **Confirmed bugs:** (1) Entire date filter chip row (Today / Yesterday / Previous / Date Picker) is **commented out** (lines 389–486). (2) `'All Activities'` chip shows `repo.notifications.length` (filtered count) instead of total valid count. (3) `NotificationRepository._syncAdminNotification()` resets `isRead: false` on refresh/login! (4) Double broadcast write: `sendNotification()` writes one admin doc AND `sendBroadcastNotification()` writes a second one. (5) No error feedback on failed delete/clear/mark-read; unchunked `WriteBatch` fails >500 docs. (6) No foreground toast overlay mounted in shell. | Restore date filter UI; allow targeting individual employees in `SendNotificationDialog`; chunk batch deletes/updates. | Remove redundant client-side `_initEventSync()` bridge (let Cloud Functions own `admin_notifications`), restore date filter row, mount `NotificationToastOverlay`, fix double broadcast. |
| **SettingsScreen** | `lib/features/settings/screens/settings_screen.dart` | Dark/Light theme switcher, read-only shift rules card, organization name & admin email fields, Save / Reset buttons. | Very clean card design, responsive. | Theme toggle persists to `SharedPreferences` via `ThemeProvider`. | **Confirmed bug (Fake Save):** `_saveSettings()` simply waits `300ms` (`Future.delayed`) and shows *"System settings and rules saved successfully."* without persisting anything! `_geofenceRadiusController` and `_gracePeriodController` are never rendered. Shift rules are hardcoded strings inconsistent with `AppConstants` & `AttendanceRepository`. | Real Firestore `settings` collection persistence shared with Employee App; editable shift rules, grace period, and geofence radius; form validation. | Persist settings to Firestore (or remove fake Save button & label as read-only until backend schema is agreed with Employee App). |
| **ProfileScreen** | `lib/features/profile/screens/profile_screen.dart` | Admin avatar/banner, quick links to Leaves/EOD/Messages/Notifications/Settings, Personal & Work Details grid, Logout confirmation dialog with loading spinner. | Clean, polished, responsive. Passes 3 logout widget tests. | Profile display, real-time Firestore profile sync, logout with FCM token cleanup & loading state. | Minor: falls back to `UserModel.defaultAdmin` mock if `currentUser` is null; Logout doesn't confirm before clearing token if offline (errors silently swallowed in `AuthService.logout()`). | Change Password UI (`AuthService.changePassword()` exists but is **never exposed in UI**!); active session/device info. | Add "Change Password" dialog with re-authentication; remove mock `defaultAdmin` fallback from production UI. |
| **EditProfileScreen** | `lib/features/profile/screens/edit_profile_screen.dart` | Edit name, phone, department, designation, upload profile photo. | Clean centered form. | Real Firestore update + photo picking + Storage upload (with base64 fallback). | **Confirmed risk:** If existing department isn't in `AppConstants.departments`, silently resets it to `'Development'`! Storage fallback writes raw base64 data URLs into **9 duplicated fields** in Firestore (can easily blow past the 1 MiB doc limit!). | Phone validation; image compression/size limit enforcement before base64 fallback; keeping unknown department option. | Fix Storage bucket configuration so base64 fallback isn't needed; reduce redundant fields written; validate phone & preserve existing department. |

---

## C. Feature-by-Feature End-to-End Audit

Trace: **UI → Repository/State → Service → Firebase/Backend → UI Response**

| Feature | End-to-End Status | Flow Verification Summary |
|---|---|---|
| Admin Login | **Partially Working (Buggy Error Display)** | `LoginScreen` → `AuthService.login()` → Firebase Auth + `users/{uid}` check. Works on valid creds, **never shows error banner** on invalid creds because `login()` returns `false` instead of throwing. |
| Admin Self-Signup | **Broken** | `SignUpScreen` → `AuthService.signUp()` → Firebase Auth succeeds, then Firestore write with `role: 'admin'` fails against `firestore.rules` (unless already admin), creating orphaned Auth accounts. |
| Forgot Password | **Misleading / Partially Broken** | `ForgotPasswordScreen` → `AuthService.resetPassword()` sends reset email while ignoring new-password fields and falsely reporting password updated. |
| Logout & Token Cleanup | **Working** | `ProfileScreen` → `AuthService.logout()` deletes FCM token from `admin_tokens`, `admin_users/{uid}/fcm_tokens`, `users/{uid}/fcm_tokens`, `fcmTokens` array, calls `deleteToken()`, signs out. Good UX loader. |
| Theme Toggle (Dark/Light) | **Working** | `AppHeader` / `SettingsScreen` / Auth screens → `ThemeProvider` → `SharedPreferences`. Persists cleanly across restarts. |
| Dashboard KPI Cards | **Partially Working** | Reads live repos, but `daySummary` counts company holidays/week offs under `Leave`, `dueTodayCount` format mismatch, `StatCard.onTap` unwired. |
| Dashboard Attendance Chart | **Partially Working** | Uses `AttendanceRepository.getWeekOverviewData()` which drops cross-month days and uses `monthRecords` only for the selected month. |
| Dashboard Recent Activity | **Working (Inflated by Sync Bug)** | Reads `NotificationRepository.validNotifications` (filtered to today IST), which is subject to duplicate/resetting writes from client-side `_initEventSync()`. |
| Add Employee | **Partially Working (Cannot Log In)** | Writes Firestore `users/{docId}` only; ignores `tempPassword` and doesn't create Firebase Auth account. Overrides chosen role to `'employee'`. |
| Edit Employee | **Partially Working** | Updates Firestore doc via `employee.uid`, but no form validation and writes 9 duplicate photo fields. |
| Toggle Employee Active/Inactive | **Broken** | `EmployeesScreen` passes `employee.id` instead of `employee.uid` to `toggleEmployeeStatus()`. No toggle button inside `EmployeeProfileDialog`. |
| Delete Employee | **Broken** | `EmployeesScreen` passes `employee.id` instead of `employee.uid` to `deleteEmployee()`. Also leaves Auth account & related collections orphaned. |
| Attendance Read / Calendar | **Working (TZ & Rule Issues)** | Live streams work in tests/schema, but live working hours have +5h 30m bug on IST devices; `faceVerified` always `true`. |
| Admin Leave / Holiday Declaration | **Blocked by Rules** | Writes to `admin_leaves` and dual-writes to `attendance`. **`admin_leaves` has no rule in `firestore.rules`!** |
| Manual Attendance Correction | **Partially Working (Buggy)** | Doesn't update `checkInTime`/`checkOutTime` Timestamps, hardcodes `faceVerified: true`, crashes dropdown on certain statuses. |
| Quick Inline Time Edit | **Partially Working (Buggy)** | `updateAttendanceTimes()` sets `<60m` to `FULL DAY`; `_updateLocalRecord()` overwrites wrong date's row locally. |
| Attendance CSV/PDF Export | **Working** | `AttendanceScreen` → `AttendanceExportService` → `UniversalFileSaver` (daily & monthly CSV + PDF). |
| Global Header Export Button | **Fake / Placeholder** | `AdminPanelShell._exportCurrentView()` shows a fake *"exported successfully to CSV!"* SnackBar on every screen without writing any file. |
| Leave Approve / Reject | **Partially Working (Data Bug)** | Atomic batch works when `userId` is present; breaks notification doc path if `userId` empty (`targetUid` bug); overwrites existing check-ins as `Absent` on rejection. |
| Task Create / Edit / Delete | **Working (No Error/Success UI)** | Firestore CRUD works, notification created on task add, **errors silently swallowed** with no SnackBar; no notification on edit/reassign. |
| EOD Reports View & Search | **Partially Working** | Reads all docs forever (no limit/month filter), `selectedMonth` dropdown does nothing, `employeeId` mapped to `uid`, `reviewReport()` unwired. |
| Admin-to-Employee Chat (Text) | **Partially Working** | Send/edit/soft-delete work for text; unread count always `0`; `isOnline` always `true`; failed sends stay in UI; no push notification sent to employee; lastMessage not synced on delete/edit. |
| Chat Attachments | **Fake / Mocked** | Hardcoded picker with 3 fake filenames; no file upload to Firebase Storage (`attachmentUrl` always `null`). |
| Push Notifications (FCM) | **Working with Critical Security Flaw** | Cloud Functions exist (`sendAdminNotification`, `sendUserNotification`), **AND** client app embeds Admin SDK private key (`FcmSenderService`) to send FCM v1 directly. Foreground toast overlay is unused. |
| Broadcast Notifications | **Partially Working (Duplicate Write)** | Writes duplicate `admin_notifications` docs; unchunked batch fails if >500 users; ignores active/excluded user filters when broadcasting. |
| System Settings Save | **Fake / Placeholder** | `Future.delayed(300ms)` + success SnackBar. Nothing saved to Firestore or local storage. |
| Admin Profile Edit | **Working (Storage Caveat)** | Saves to Firestore with real-time sync. Falls back to base64 in 9 Firestore fields if Storage fails. |

---

## D. Firebase & Database Audit (`dotshot-digital-attendance`)

### Firestore Collections Used by Admin App
| Collection | Pattern / Doc ID | Read/Write in Admin App | Security Rule Status (`firestore.rules`) |
|---|---|---|---|
| `users` | `{uid}` | Read stream (all users), create, update, delete | **Vulnerable:** `create` allows `role != 'admin'`, permitting self-assigned `'manager'`! |
| `users/{uid}/notifications` | Auto ID | Write (leave decisions, task assign, broadcasts) | **Weak:** `allow create: if isAuthenticated()` allows any user to spoof notifications to any user. |
| `users/{uid}/fcm_tokens` | `{tokenId}` | Write/delete on login/logout | OK (`isOwner \|\| isAdmin`). |
| `attendance` | `{employeeId}_{YYYY-MM-DD}` & `{leavePrefix}_{YYYY-MM-DD}` | Read streams (today, month, recent, legacy leaves), write/delete | **Weak:** Employees can create/update ANY field on their own attendance doc (including `status`, `workingHours`, `checkInTime`). |
| `leave_requests` | Auto ID | Read stream (all), update decision | OK-ish, though `manager` self-escalation undermines it. |
| `tasks` | Auto ID | Read stream (all), create, update, delete | **Weak:** Assigned employee can update ANY field on the task (not just `status`). |
| `eod_reports` | `{uid}_{YYYY-MM-DD}` | Read stream (entire collection!), write/review | OK-ish, though `manager` self-escalation undermines it. |
| `chats` & `chats/{uid}/messages` | `{employeeUid}` / `msg_{ms}` | Read/write/soft-delete | OK-ish, though `manager` self-escalation undermines it. |
| `admin_notifications` | Deterministic & timestamp IDs | Read stream, sync write, mark read, delete | **Weak:** `allow create: if isAuthenticated()` lets any employee forge admin alerts. |
| `admin_users/{uid}/fcm_tokens` | `{tokenId}` | Write/delete on login/logout | OK (`isOwner \|\| isAdmin`). |
| `admin_tokens` | `{tokenId}` | Write/delete on login/logout | **CRITICAL:** `allow read, write: if isAuthenticated()` — any employee can read/delete/overwrite all admin tokens! |
| `admin_leaves` | Auto ID | Read stream, create, update, delete | **CRITICAL — MISSING RULE (DENY ALL)!** |

### Employee App (`dotshot_attendance`) Schema Compatibility Analysis
The Admin App clearly expects inconsistent/legacy field names from `dotshot_attendance` (evidenced by defensive fallbacks across models):
- **User Name:** Reads 13 variants (`Username`, `username`, `userName`, `name`, `fullName`, `full_name`, `displayName`, `display_name`, `employeeName`, `employee_name`, `empName`, `Name`, `user_name`). Writes 4 variants simultaneously.
- **Profile Photo:** Reads 14 variants (`photoUrl`, `photoURL`, `profileImage`, `profile_image`, `profilePicture`, `profile_picture`, `profilePic`, `profilePicUrl`, `avatarPath`, `avatarUrl`, `avatar`, `imageUrl`, `image`, `photo`). **Writes 9 variants simultaneously** in `Employee.toFirestore()` and `UserModel.toFirestore()`!
- **Employee ID vs Auth UID Mismatch:**
  - `attendance` uses `{employeeId}_{YYYY-MM-DD}` (and admin leaves dual-write `{leavePrefix}_{YYYY-MM-DD}` into the **same** `attendance` collection — mixing company holiday metadata docs with employee punch docs!).
  - `eod_reports` uses `{uid}_{YYYY-MM-DD}`, and `EodReport.fromFirestore()` wrongly sets `employeeId: uid`.
  - `tasks` writes `assignedTo` = UID and `assignedEmployeeId` = UID (same value!). Meanwhile `firestore.rules` checks `resource.data.assignedEmployeeId == getUserData().employeeId`, which can break employee task updates if `employeeId != uid`!
  - `leave_requests` mixes `userId`, `uid`, `employeeId`, `empId`, `selectedDates`, `dates`, `leaveDates`, `date`.
- **Compatibility Warning:** Do **not** remove legacy field reads or rename collections until coordinating a schema contract with `dotshot_attendance`. Before changing `admin_leaves` dual-writing or task `assignedEmployeeId`, verify how `dotshot_attendance` queries those fields.

### Firestore Performance, Listeners & Index Findings
- **Massive Duplicate Listeners on App Launch:** `_DotShotAdminAppState._initializeRepositories()` creates 8 repositories simultaneously, which collectively open **17+ concurrent `.snapshots()` listeners** on overlapping collections:
  - `users`: 3 listeners (`EmployeeRepository`, `ChatRepository`, `NotificationRepository`) + 1 active admin doc listener (`AuthService`).
  - `attendance`: 5 listeners (`AttendanceRepository` ×3 + `AdminLeaveRepository` legacy + `NotificationRepository`).
  - `leave_requests`: 3 listeners (`LeaveRepository`, `AttendanceRepository`, `NotificationRepository`).
  - `admin_leaves`: 2 listeners (`AdminLeaveRepository`, `AttendanceRepository`).
  - `eod_reports`: 2 listeners (`EodRepository`, `NotificationRepository`).
  - `tasks`: 2 listeners (`TaskRepository`, `NotificationRepository`).
- **Unbounded Queries (Read Cost Risk):** `users`, `leave_requests`, `tasks`, `eod_reports` (entire history!), `admin_leaves`, and `admin_notifications` clear-all all fetch without pagination/date bounds.
- **Unordered `.limit()` Queries:** `NotificationRepository._initEventSync()` runs `.limit(25)` on `leave_requests`/`tasks` and `.limit(50)` on `users` with **no `.orderBy()`**, returning arbitrary docs by document ID instead of newest docs.
- **Missing Cleanup / Leaks:** All repositories properly cancel subscriptions in `dispose()`. However, `ChatInput` leaks a `FocusNode` on every rebuild.
- **Duplicate Event Generation:** Both Cloud Functions (`onAttendanceWritten`, `onLeaveRequestWritten`, `onEodReportWritten`, `onTaskWritten`, `onUserWritten`) AND client-side `NotificationRepository._initEventSync()` write to `admin_notifications`. On every login/refresh, client-side sync overwrites `isRead: false`, erasing admin read state!
- **Index Review (`firestore.indexes.json`):** Contains 13 composite indexes. Note: `AdminLeaveRepository._legacyAttendanceLeaveSub` uses `Filter.or(...)` across 3 fields (`isWeekOff`, `status`, `isCompanyLeave`) which should be verified against Firestore emulator/live index logs. `NotificationRepository` runs `where('isRead', isEqualTo: false)` (in `streamAdminUnreadCount`) and `orderBy('createdAt', descending: true)`.

---

## E. Authentication & Role-Based Access Audit

| Check | Status | Details |
|---|---|---|
| Login / Logout / Persistence | **Works** | Uses Firebase Auth `authStateChanges()`. Persists session properly. |
| Unauthorized Employee Access | **Vulnerable (Fail-Open)** | `UserModel.fromMap()` line 139 defaults missing `role` to `'admin'`! Any user doc lacking `role` passes `profile.hasAdminAccess`. |
| Role-Based Permissions (Server-Side) | **CRITICAL Vulnerability** | `firestore.rules` `users/{userId}` `create` allows `role != 'admin'`, so any user can self-assign `role: 'manager'` and gain broad read/write privileges. |
| Hardcoded Admin Email | **Medium Risk** | `firestore.rules` hardcodes `request.auth.token.email == 'admin@dotshot.com'`. `AuthService` auto-provisions `role: 'admin'` if `email.contains('admin')` and doc is missing. |
| Self-Signup Exposure | **High Risk** | `SignUpScreen` is publicly accessible from `LoginScreen` and tries to create `role: 'admin'` users. |
| Offline Mock Auth Bypass | **High Risk** | `AuthService.login()` logs in as `UserModel.defaultAdmin` with **any password** when `Firebase.apps.isEmpty` and email contains `'admin'` or `'dotshot'`. |
| Login Error Reporting | **Bug** | `LoginScreen` expects `login()` to throw, so invalid credentials / disabled / network errors are silently hidden. |
| Password Change / Session Expiry | **Incomplete** | `AuthService.changePassword()` exists without re-authentication and has no UI entry point. No explicit handling of `requires-recent-login` or token revocation mid-session. |

---

## F. Business Logic Audit

1. **CRITICAL — Live Working Hours Timezone Bug (`lib/models/attendance_record.dart:213`):**
   `endRef = checkOutDt ?? FirestoreService.nowIst`. `checkInDt` comes from `Timestamp.toDate()` (device local TZ, e.g., IST), while `nowIst` returns a **local `DateTime` shifted forward by +5h 30m**! On an IST device, `endRef.difference(checkInDt)` inflates active working hours by **+5h 30m**.
2. **CRITICAL — `< 60 min` Work Time Marked `FULL DAY` (`lib/repositories/attendance_repository.dart:1255`):**
   ```dart
   if (netMins >= 300) newStatus = 'FULL DAY';
   else if (netMins >= 60) newStatus = 'HALF DAY';
   else newStatus = 'FULL DAY'; // BUG: 0–59 mins becomes FULL DAY!
   ```
3. **HIGH — Inconsistent Shift & Half-Day Rules Across Files:**
   - `AppConstants`: Start `10:30 AM`, late cutoff `10:45 AM`, end `07:00 PM`, `standardWorkingMinutes = 480` (8h), `standardShiftFormatted = '08h 30m'`.
   - `SettingsScreen`: States departure `< 07:00 PM` flags Half Day.
   - `AttendanceRepository.updateAttendanceTimes()`: Uses `netMins >= 300` (5 hours!) for `FULL DAY`.
   - `RecentActivityCard`: Hardcodes `10:30` for late arrival check (ignoring the `10:45 AM` grace period!).
4. **HIGH — Leave Rejection Overwrites Existing Attendance (`lib/core/services/firestore_service.dart:152–179`):**
   When rejecting a leave request, `processLeaveDecision()` writes `status: 'Absent'` with `SetOptions(merge: true)` for every requested date — overwriting valid check-in records if the employee actually worked!
5. **MEDIUM — `daySummary` Conflates Company Holidays/Week Offs with Employee Leaves:**
   `AttendanceRepository.daySummary` increments `leave++` for `office leave`, `public holiday`, `week off`, `emergency leave`, and `custom leave`, inflating leave counts on Dashboard/Attendance KPIs.
6. **MEDIUM — Cross-Month Blind Spot in 7-Day Charts:**
   `getWeekOverviewData()` and `chartData` filter only `_monthRecords` (the selected month). During the first 6 days of any month, days from the previous month display as `0`.
7. **MEDIUM — `AttendanceRepository.selectEmployee()` Silent Fallback:**
   Falls back to `_activeEmployees.first` when no match is found, silently showing the wrong employee's data.
8. **MEDIUM — Excluded Employee Filter Inconsistency:**
   `AppConstants.excludedEmployeeIds` (`DDRP145`, `DDUS111`) is enforced in `NotificationRepository`, `AdminNotificationService`, and Cloud Functions, but **not** in `EmployeeRepository`, `AttendanceRepository`, `LeaveRepository`, `TaskRepository`, or `EodRepository`.
9. **LOW — Case-Sensitive Status Query:**
   `AttendanceRepository._initApprovedLeaveStream()` queries `where('status', isEqualTo: 'Approved')`, missing lowercase `'approved'` docs.

---

## G. API & Third-Party Integration Audit

| Integration | Location | Findings |
|---|---|---|
| **FCM HTTP v1 API** | `lib/core/services/fcm_sender_service.dart` | Posts directly to `https://fcm.googleapis.com/v1/projects/dotshot-digital-attendance/messages:send` using `googleapis_auth` service-account credentials embedded in client app (**CRITICAL security flaw**). No timeout, no retry, no stale-token cleanup, and `sendToAllAdmins()` is unused. |
| **Firebase Cloud Functions** | `functions/index.js` | Good deterministic IDs for most triggers, **but** Node 18 is EOL; `onUserWritten` triggers `profile_updated` on unrelated `updatedAt` changes (like FCM token updates) and uses `JSON.stringify()` to compare Firestore `Timestamp`s; `onEodReportWritten` creates timestamped duplicate update alerts. `scratch/test_cloud_functions.js` references **renamed/non-existent exports** (`onAttendanceWrite`, `onUserWrite`, `onLeaveRequestCreate`, `onEodReportCreate`, `onTaskCreate`). |
| **Web Push Service Worker** | `web/firebase-messaging-sw.js` | Loads Firebase compat SDK `10.12.0` from CDN. Works with `AppConstants.webVapidKey`. Handles background click routing via `?targetPage=`. |
| **Unused Packages** | `pubspec.yaml` | `csv`, `share_plus`, `http` have zero imports in `lib/`. `csv` and `file_saver` have unpinned versions. |

---

## H. Security Audit

| ID | Vulnerability | File / Location | Severity | Details |
|---|---|---|---|---|
| SEC-01 | **Firebase Admin SDK Service Account Private Key in Client Code & Git History** | `lib/core/services/fcm_sender_service.dart` (lines 17–29); Git commit `47323ce` on `origin/main` | **Critical** | Full RSA private key for `firebase-adminsdk-fbsvc@...` is hardcoded in Dart client code. Anyone extracting the APK, web JS bundle, or repo gains full admin access to the Firebase project (Firestore bypass, Auth admin, Storage, FCM). *(Key value intentionally redacted.)* |
| SEC-02 | **Self-Escalation to `'manager'` Role in Firestore Rules** | `firestore.rules` (lines 32–36) | **Critical** | `users/{userId}` create rule checks `request.resource.data.role != 'admin'`, failing to block `'manager'`. Any authenticated user can create a doc with `role: 'manager'` and read all users/attendance/leaves/EODs/chats and modify tasks/leaves. |
| SEC-03 | **Open Read/Write on `admin_tokens`** | `firestore.rules` (lines 172–175) | **Critical** | `allow read, write: if isAuthenticated()` lets any employee read, overwrite, or delete all admin FCM push tokens. |
| SEC-04 | **Missing `admin_leaves` Security Rule** | `firestore.rules` | **High** | Collection is completely omitted (default DENY ALL in Firestore rules v2). Breaks admin leave/holiday feature when rules are enforced. |
| SEC-05 | **Fail-Open Default `'admin'` Role in Client Model** | `lib/models/user_model.dart` (line 139) | **High** | Missing `role` field defaults to `'admin'`, bypassing client-side `hasAdminAccess` checks. |
| SEC-06 | **Client-Side Email Substring Admin Auto-Provisioning & Offline Auth Bypass** | `lib/core/services/auth_service.dart` (lines 106, 224, 249) | **High** | Auto-provisions `admin` role if email contains `'admin'`; offline fallback accepts any password when `Firebase.apps.isEmpty`. |
| SEC-07 | **Any Authenticated User Can Forge Notifications** | `firestore.rules` (lines 46–49, 159–162) | **High** | `users/{userId}/notifications` and `admin_notifications` allow `create: if isAuthenticated()` with zero sender/schema validation. |
| SEC-08 | **Unrestricted Self-Write on `attendance` and `tasks`** | `firestore.rules` (lines 67–71, 114–119) | **High** | Employees can overwrite their own `attendance` status/times/hours or alter any field on assigned `tasks` (title, assignee, due date, priority). |
| SEC-09 | **Release APK Signed with Debug Key & Placeholder Package ID** | `android/app/build.gradle.kts` (lines 24, 38) | **Medium** | `applicationId = "com.example.dot_shot_admin"` and `release` uses `signingConfigs.getByName("debug")`. Cannot safely publish to Play Store. |
| SEC-10 | **Public Admin Sign-Up Screen** | `lib/features/auth/screens/signup_screen.dart` | **Medium** | Unauthenticated users can attempt to register admin accounts directly from the login screen. |
| SEC-11 | **207 `debugPrint()` Statements in Production Code** | Across `lib/` | **Low** | Logs UIDs, token prefixes, URLs, document IDs, notification bodies, and full exception messages even in profile/debug runs. |
| SEC-12 | **Misleading Security Claim in UI** | `lib/features/employees/widgets/employee_profile_dialog.dart` (line 428) | **Low** | Claims *"Face embeddings are encrypted at rest with AES-256"* — verify if actually implemented in Employee App before keeping this statement. |
| SEC-13 | **Hardcoded Admin Email in Security Rules** | `firestore.rules` (line 17) | **Low** | `request.auth.token.email == 'admin@dotshot.com'` should be replaced with Firebase Auth Custom Claims (`role == 'admin'`). |

---

## I. Performance Audit

- **Duplicate Firestore Streams:** 17+ active `.snapshots()` listeners on launch across 8 repositories watching overlapping collections. On low-end Android devices and growing teams, this increases memory, CPU, battery drain, and Firebase read billing dramatically.
- **Duplicate Writes / Read-State Thrashing:** Client-side `NotificationRepository._initEventSync()` writes back to `admin_notifications` for every doc in today's attendance, EOD reports, 25 tasks, and 50 users — duplicating Cloud Functions and generating unnecessary write costs.
- **Firestore 1 MiB Document Limit Risk:** `StorageService.uploadProfileImage()` falls back to raw base64 data URLs, and `Employee.toFirestore()` / `UserModel.toFirestore()` write the photo into **9 separate keys**. A 150 KB JPEG becomes ~200 KB base64 × 9 = **1.8 MB**, guaranteeing Firestore write failure and bloating every `users` snapshot download!
- **Memory Leak in `ChatInput`:** Line 465 of `lib/widgets/chat/chat_input.dart` instantiates `FocusNode()` inside `build()` on every rebuild without disposing it.
- **Heavy Widget Files & Rebuilds:** `attendance_screen.dart` (2,791 lines), `attendance_chart.dart` (1,615 lines), `recent_activity_card.dart` (1,540 lines), `shimmer_loading.dart` (1,249 lines). `AdminPanelShell` merges 4 repositories in a top-level `ListenableBuilder`, rebuilding the entire shell (sidebar + header + active page) on any notification/chat/leave/auth change.
- **Non-Virtualized Tables:** `TeamAttendanceTable` and `EodReportsScreen` desktop tables spread all rows with `...records.map(...)` instead of `ListView.builder` (will lag with 100+ rows on low-end Android).
- **Unchunked `WriteBatch`:** `clearAllNotifications()`, `markAllAsRead()`, and `sendBroadcastNotification()` exceed Firestore's 500-operation batch limit at scale.
- **Google Fonts Runtime Fetching:** `google_fonts` downloads `Manrope` / `Inter` over network on first run unless assets are bundled in `pubspec.yaml`.

---

## J. Code Quality Audit

- **Oversized Files (Tech Debt):** 9 files exceed 1,000 lines; largest is `attendance_screen.dart` (2,791 lines).
- **Dead / Unused Code:**
  - `ResponsiveLayout` (`lib/core/responsive/responsive_layout.dart`)
  - `NotificationPermissionHandler` (`lib/core/services/notification_permission_handler.dart`)
  - `NotificationToastOverlay` (`lib/widgets/common/notification_toast_overlay.dart`)
  - `SkeletonLoader` (`lib/widgets/common/skeleton_loader.dart`)
  - `UserAvatar` (`lib/widgets/common/user_avatar.dart` — thin wrapper around `EmployeeAvatar`)
  - `StorageService.uploadChatAttachment()`, `StorageService.uploadExportCsv()`
  - `FcmSenderService.sendToAllAdmins()`
  - `EodRepository.reviewReport()`
  - `AuthService.changePassword()`
  - `SettingsScreen._geofenceRadiusController` & `_gracePeriodController`
  - `SignUpScreen._designationController`
  - Commented-out date filter UI block in `notifications_screen.dart` (lines 389–486)
- **Code Duplication:**
  - `generateInitials()` copy-pasted across 6 models (`Employee`, `AttendanceRecord`, `EodReport`, `LeaveRequest`, `TaskItem`, `UserModel`).
  - `_MobileChatViewScreen` duplicates most of `_ChatScreenState`.
  - `_buildAvatar()` in `DesktopSidebar` and `TabletSidebar` duplicates avatar rendering and fails to load network/base64 URLs (unlike `EmployeeAvatar`).
  - `_isExcludedRaw()` duplicated across `AttendanceRepository`, `LeaveRepository`, `TaskRepository`, `EodRepository`.
- **Minor UI/UX Polish Bugs:**
  - `SearchInput` doesn't call `setState` on typing (clear button doesn't update) and ignores external `initialValue` updates.
  - `web/index.html` retains default `<title>dot_shot_admin</title>` and `"A new Flutter project."` description.
  - `UserModel.toJson()` and `ChatMessageModel.toJson()` emit `FieldValue`/`Timestamp` objects that throw on `jsonEncode()`.
  - Deprecated `dart:html` used in `universal_file_saver_web.dart` and `platform_notification_web.dart` (blocks Dart WASM compilation).
  - `analysis_options.yaml` has unstaged modifications excluding platform folders.

---

## K. Testing Report

### Executed Checks
| Check | Command | Result | Status |
|---|---|---|---|
| Static Analysis | `flutter analyze --no-pub` (in `dot_shot_admin/`) | `No issues found! (ran in 12.7s)` — exit code `0` | **Tested and Passed** |
| Automated Flutter Tests | `flutter test --no-pub` (in `dot_shot_admin/`) | `+50: All tests passed!` (32s) — exit code `0` | **Tested and Passed** |
| Cloud Functions Mock Tests | `node dot_shot_admin\scratch\test_cloud_functions.js` | `node` binary not found in environment. Additionally, script calls stale export names (`onAttendanceWrite`, etc.) that don't match `functions/index.js` (`onAttendanceWritten`, etc.). | **Blocked & Stale Script** |
| Release Build Verification | Not executed | Android release signing uses debug key (`build.gradle.kts`). | **Not Tested** |
| Live Firebase E2E Flows (CRUD, Auth, Rules, Push) | Not executed | Not run against production `dotshot-digital-attendance` to avoid destructive actions. | **Not Tested (Safety Constraint)** |
| Manual Device / Low-End Android Perf Test | Not executed | No physical device / emulator attached during audit. | **Not Tested** |

### Test Coverage Observation
Existing 5 test files (`dashboard_screen_test.dart`, `history_date_format_test.dart`, `logout_loading_test.dart`, `notifications_test.dart`, `signup_flow_test.dart`) test **only** a small subset of UI/model logic (mostly with mock/empty Firestore). **Zero automated tests exist** for:
- `LoginScreen` / `ForgotPasswordScreen` error handling
- `EmployeesScreen` & `EmployeeRepository` (why the `id` vs `uid` bug slipped through!)
- `AttendanceRecord` TZ/working-hour math & `AttendanceRepository.updateAttendanceTimes()`
- `LeaveRepository` & `FirestoreService.processLeaveDecision()`
- `TaskRepository` / `EodRepository` / `ChatRepository`
- `firestore.rules` (using Firebase Rules Unit Testing / Emulator)

---

## L. Issue Priority Table

| Issue | Module | Severity | Impact | Recommended Fix |
|---|---|---|---|---|
| Hardcoded Firebase Admin SDK private key committed in Git | `FcmSenderService` / Git | **Critical** | Full project compromise via APK/web bundle/repo leak | Revoke & rotate key in GCP immediately; move FCM sending to Cloud Functions; purge key from Git history; delete `fcm_sender_service.dart` & remove `googleapis_auth`. |
| `firestore.rules` allows self-assigned `role: 'manager'` on user create | `firestore.rules` | **Critical** | Complete privilege escalation across all employee data | Allow self-create ONLY with `request.resource.data.role == 'employee'` (and use Custom Claims for admin/manager). |
| `admin_tokens` readable/writable by any authenticated user | `firestore.rules` | **Critical** | Any employee can steal, poison, or delete admin push tokens | Restrict `admin_tokens` to `isAdmin()`. |
| `admin_leaves` collection missing from `firestore.rules` | `firestore.rules` / Attendance | **Critical** | All reads/writes fail with `PERMISSION_DENIED` when rules are enforced | Add `match /admin_leaves/{leaveId}` (read: authenticated, write: admin). |
| `UserModel.fromMap()` defaults missing `role` to `'admin'` | Auth / Models | **Critical** | Fail-open client-side admin panel access | Default missing `role` to `'employee'`. |
| `toggleEmployeeStatus` & `deleteEmployee` pass `employee.id` instead of `employee.uid` | Employees | **Critical** | Status toggle and delete fail with `NOT_FOUND` | Pass `employee.uid` (and add a safety fallback in repository). |
| Live work hours inflated by +5h 30m on IST devices (`nowIst` vs `checkInDt`) | Attendance / Models | **Critical** | Wrong working hours displayed & exported | Use UTC or consistent local `DateTime.now()` difference; never subtract local from shifted `nowIst`. |
| `updateAttendanceTimes()` sets `< 60m` work time to `FULL DAY` | Attendance | **Critical** | Corrupts attendance status on edits | Align rules with `AppConstants` (and confirm with Employee App). |
| `NotificationRepository._syncAdminNotification()` resets `isRead: false` | Notifications | **High** | Wipes admin read history on login/refresh + write storm | Stop resetting `isRead` on existing docs and remove redundant client event sync in favor of Cloud Functions. |
| `SignUpScreen` creates orphaned Auth users (`role: 'admin'` blocked by rules) | Auth | **High** | Broken registration & orphaned Auth accounts | Disable open admin self-signup or gate behind admin invite/Cloud Function. |
| `ForgotPasswordScreen` asks for new password but sends email & lies on success | Auth | **High** | Severe user confusion / locked-out users | Remove new-password fields; show email-link sent confirmation. |
| `LoginScreen` swallows auth errors (`login()` returns `false` instead of throwing) | Auth | **High** | Users get no feedback on wrong password/network error | Display `widget.authService.errorMessage` when `login()` returns `false`. |
| `processLeaveDecision()` uses `userId.trim()` instead of `targetUid` & sets `Absent` on rejection | Leave Requests | **High** | Missing notification crash & overwrites valid check-ins on rejection | Use `targetUid`; on rejection only record `leaveStatus: 'Rejected'` without overwriting check-in status. |
| `AddEmployeeDialog` / `addEmployee()` cannot create Auth accounts & ignores role dropdown | Employees | **High** | Added employees cannot log into Employee App | Implement callable Cloud Function using Admin SDK to create Auth user + Firestore doc atomically. |
| `firestore.rules` allows forged notifications & unrestricted `attendance`/`tasks` self-edits | `firestore.rules` | **High** | Data tampering & spoofed admin/employee alerts | Restrict notification creation to Admin SDK/Cloud Functions; constrain employee field updates via `affectedKeys().hasOnly(...)`. |
| `AttendanceRecord.fromFirestore()` & `AttendanceCorrectionDialog` hardcode `faceVerified: true` | Attendance | **High** | Misleading biometric verification status | Remove `\|\| true`; preserve actual `faceVerified` value on edits. |
| `AttendanceCorrectionDialog` ignores updated `checkInTime`/`checkOutTime` Timestamps & can crash dropdown | Attendance | **High** | Time edits partially dropped; runtime crash on admin leave/unmarked rows | Save updated `Timestamp`s; add all possible statuses or fallback safely. |
| Global header Export button is a fake SnackBar | Shell (`app.dart`) | **High** | Users think data was exported when nothing happened | Wire to real CSV exporters or show Export only on screens with real export. |
| `SettingsScreen._saveSettings()` is a fake `Future.delayed(300ms)` | Settings | **High** | Admins believe shift/org settings saved when nothing persisted | Persist to Firestore `settings` collection (coordinate schema with Employee App) or mark read-only. |
| `ChatInput` attachment picker uses 3 fake hardcoded files & leaks `FocusNode` | Chat | **High** | Broken attachment feature & memory leak | Use `file_picker`/`image_picker` + `StorageService.uploadChatAttachment()`; move `FocusNode` to State. |
| `ChatRepository` unread count always `0`, `isOnline` always `true`, no FCM on reply | Chat | **High** | Missed employee messages & misleading presence | Stream `chats/{uid}` docs for real `unreadCount`/`lastMessage`; trigger push via Cloud Function. |
| `LeaveRepository.pendingCount` uses filtered list instead of `allRequests` | Leave Requests | **Medium** | Sidebar badge disappears when filtering leaves | Compute `pendingCount` from `allRequests`. |
| `EodReportsScreen` month dropdown doesn't filter; `employeeId` set to `uid` | EOD Reports | **Medium** | Wrong ID shown; month filter is non-functional | Read `employeeId`/`empId` properly; query/filter by `_selectedMonth`. |
| `TasksScreen` swallows CRUD errors silently; hardcoded fallback employee | Tasks | **Medium** | Failed saves look successful; crashes possible if roster empty | Show SnackBars on success/error; remove hardcoded `'Ritik Pawar'` fallback. |
| `NotificationsScreen` date filter row commented out; double broadcast write | Notifications | **Medium** | Date filtering inaccessible; duplicate broadcast entries | Uncomment/restore date chips; remove duplicate `admin_notifications` write. |
| 17+ overlapping Firestore listeners; unordered `.limit()`; unchunked `WriteBatch` | Repositories | **Medium** | Excessive reads, slow low-end performance, >500-op batch failures | Centralize shared streams; add `.orderBy()` before `.limit()`; chunk batches at 450 ops. |
| Base64 fallback photo written into 9 Firestore fields | Storage / Models | **Medium** | Risk of exceeding 1 MiB doc limit and bloating reads | Fix Firebase Storage bucket config; cap image size; stop writing 9 redundant base64 fields. |
| Release build signed with debug key; `com.example.*` package ID; Node 18 EOL | Build / Infra | **Medium** | Blocks store release & Cloud Function deployment | Configure release keystore, production `applicationId`, upgrade Functions to Node 20/22. |
| Hardcoded `'September 2026 Records'` mobile header subtitle | `AppHeader` | **Low** | Stale text displayed on mobile Attendance screen | Compute dynamically from selected month or use `'Monthly Records'`. |
| `DesktopSidebar` / `TabletSidebar` fail to render network/base64 avatars | Navigation | **Low** | Admin profile photo missing in sidebars | Reuse `EmployeeAvatar` widget. |
| `SearchInput` clear icon doesn't update; unused packages (`csv`, `share_plus`, `http`) | Common / Pubspec | **Low** | Minor UX glitch & extra dependency footprint | Add `setState`/`didUpdateWidget` in `SearchInput`; remove unused deps & pin `file_saver`. |
| Giant files (>1,000 lines), duplicate `generateInitials()`, dead widgets, 207 `debugPrint`s | Codebase | **Low** | High maintenance cost & noisy logs | Refactor into reusable components/utils; gate logs with `kDebugMode`. |
| `web/index.html` default title & deprecated `dart:html` | Web | **Low** | Unbranded browser tab & WASM incompatibility | Update title/meta; migrate to `package:web`. |

---

## M. Overall Application Health Scores

| Category | Score (/100) | Basis |
|---|---|---|
| **UI / UX** | **74 / 100** | Visually clean dark/light design, responsive layouts verified at mobile/tablet/desktop, good loading skeletons; docked for fake Settings/Export/Attachment UX, commented-out date filters, bottom giant spacers, hardcoded mobile subtitle, misleading ForgotPassword copy. |
| **Functionality** | **52 / 100** | Core read views work, real CSV/PDF export works in Attendance; docked for broken employee toggle/delete (`id` vs `uid`), broken signup, broken password reset, fake header export, fake Settings save, fake chat attachments, dead chat unread badge, swallowed task errors, non-functional EOD month filter. |
| **Security** | **22 / 100** | Severely impacted by committed Firebase Admin SDK private key (SEC-01), `manager` self-escalation in `firestore.rules`, open `admin_tokens`, missing `admin_leaves` rule, fail-open `'admin'` default in `UserModel`, offline auth bypass, forged notifications, debug release signing. |
| **Performance** | **58 / 100** | Uses `StreamSubscription.cancel()` properly and skeleton loaders; docked for 17+ redundant Firestore listeners, client-side event sync write storm, base64 × 9 Firestore bloat risk, `FocusNode` leak, non-virtualized tables, unchunked batches. |
| **Code Quality** | **55 / 100** | Zero analyzer issues and clear feature folders; docked for 9 files >1,000 lines (up to 2,791), no `PROJECT_CONTEXT.md`, GetX mismatch vs actual `ChangeNotifier` architecture, heavy duplication, unused files/packages, 207 `debugPrint`s, stale test script. |
| **Firebase Integration** | **48 / 100** | Good real-time foundation and Cloud Functions concept; docked for missing `admin_leaves` rule, duplicate client+server event syncing resetting `isRead`, Node 18 EOL, `users` 9-field photo bloat, inconsistent `uid`/`empId` usage, missing Auth user provisioning. |
| **Testing** | **42 / 100** | 50/50 existing tests pass and analyzer is clean; docked for zero tests on Employees, Attendance math, Leave decisions, Tasks, EOD, Chat, Login error handling, or Firestore rules, plus broken `scratch/test_cloud_functions.js`. |
| **Overall Application Health** | **50 / 100** | **Not production-ready yet.** Strong UI foundation, but requires Phase 1 security remediation and Phase 2 core bug fixes before deployment. |

---

## N. Final Recommendations & Prioritized Execution Plan

### Phase 1 – Critical Issues (Immediate Blockers)
1. **Rotate & Purge Compromised Service Account Key:**
   - Revoke the compromised key for `firebase-adminsdk-fbsvc@dotshot-digital-attendance.iam.gserviceaccount.com` in Google Cloud Console immediately.
   - Delete `lib/core/services/fcm_sender_service.dart`, remove `googleapis_auth` from `pubspec.yaml`, route all push notifications through Cloud Functions (`sendUserNotification` / `sendAdminNotification`), and scrub `fcm_sender_service.dart` from Git history (`git filter-repo` or fresh repo reset with team coordination).
   - *Files:* `lib/core/services/fcm_sender_service.dart`, `lib/core/services/firestore_service.dart`, `pubspec.yaml`, `functions/index.js`.
   - *Employee App impact:* None on Firestore schema (push notifications continue via `users/{uid}/notifications` trigger!).
2. **Harden `firestore.rules`:**
   - Lock `users/{userId}` create to `role == 'employee'` (only `isAdmin()` may create `admin`/`manager`).
   - Lock `admin_tokens` to `isAdmin()`.
   - Add `match /admin_leaves/{leaveId}` (`read: if isAuthenticated()`, `write: if isAdmin()`).
   - Restrict `users/{uid}/notifications` and `admin_notifications` creation to trusted backend/Cloud Functions (or strict schema checks).
   - Constrain employee updates on `attendance` and `tasks` using `affectedKeys().hasOnly(...)`.
   - Migrate `isAdmin()` from hardcoded email to Custom Claims.
   - *Files:* `firestore.rules`.
   - *Employee App impact:* **HIGH** — verify exact fields written by `dotshot_attendance` on `attendance`, `tasks`, `leave_requests`, and `users` before locking `affectedKeys()` and notification creates! Test with Firebase Emulator first.
3. **Fix Fail-Open Auth & Broken Auth Screens:**
   - Change `UserModel.fromMap()` default role from `'admin'` to `'employee'`.
   - Remove `'admin'` email substring auto-provisioning and gate offline mock fallback behind test-only injection.
   - Make `LoginScreen` display `authService.errorMessage` when `login()` returns `false`.
   - Fix `ForgotPasswordScreen` (remove new-password fields; update success copy).
   - Disable public admin self-signup or gate behind admin invite.
   - *Files:* `lib/models/user_model.dart`, `lib/core/services/auth_service.dart`, `lib/features/auth/screens/{login_screen,signup_screen,forgot_password_screen}.dart`.
   - *Employee App impact:* None.
4. **Fix Critical Data Integrity Bugs:**
   - Fix `EmployeesScreen` to pass `employee.uid` to `toggleEmployeeStatus()` and `deleteEmployee()`.
   - Fix `AttendanceRecord.fromFirestore()` live working-hour TZ bug and remove `|| true` on `faceVerified`.
   - Fix `AttendanceRepository.updateAttendanceTimes()` `< 60m => FULL DAY` bug and `_updateLocalRecord()` date matching.
   - Fix `FirestoreService.processLeaveDecision()` `targetUid` notification path and stop overwriting existing attendance as `Absent` on leave rejection.
   - Stop `NotificationRepository._syncAdminNotification()` from overwriting `isRead: false` (ideally remove redundant client-side `_initEventSync()` and let Cloud Functions be single source of truth).
   - *Files:* `lib/features/employees/screens/employees_screen.dart`, `lib/models/attendance_record.dart`, `lib/repositories/attendance_repository.dart`, `lib/core/services/firestore_service.dart`, `lib/repositories/notification_repository.dart`.
   - *Employee App impact:* Low–Positive (fixes corrupted shared `attendance` docs).

### Phase 2 – High Priority (Core Features & Infra)
1. **Employee Provisioning & Deletion via Cloud Functions:** Add callable HTTPS functions (with `isAdmin` check) to create/delete Firebase Auth users alongside Firestore docs, and enforce the chosen role dropdown in `AddEmployeeDialog`.
2. **Fix Remaining Feature Bugs:**
   - `AttendanceCorrectionDialog`: save updated `Timestamp`s, preserve `faceVerified`, safely handle all status values.
   - `LeaveRepository.pendingCount`: count from `allRequests`; pass `photoUrl` to `EmployeeAvatar`; fix `typeFilter` dropdown options.
   - `EodRepository` & `EodReportsScreen`: read `employeeId`/`empId`, filter by `_selectedMonth`, wire `reviewReport()`, remove bottom spacer.
   - `TasksScreen` & `AddTaskDialog`: surface error/success SnackBars, add error state, replace free-text due date with DatePicker, remove hardcoded `'Ritik Pawar'` fallback.
   - `ChatRepository` & `ChatScreen`: subscribe to `chats/{uid}` for real `unreadCount`/`lastMessage`, fix `FocusNode` leak, implement real attachment upload via `StorageService.uploadChatAttachment()`, show failed-send errors, trigger push notification on admin reply, update `lastMessage` on delete/edit, remove simulation stubs from `ChatHeader`.
   - `NotificationsScreen`: restore commented-out date filters, fix `'All Activities'` count, fix double broadcast write, mount `NotificationToastOverlay`.
   - `SettingsScreen` & `AppHeader`: persist Settings to a Firestore `settings` doc (coordinated with Employee App) or mark read-only; remove fake global CSV export SnackBar.
3. **Production Build & Cloud Functions Upgrade:** Upgrade `functions/package.json` from Node 18 to Node 20/22; configure production `applicationId` and release signing keystore in `android/app/build.gradle.kts`; configure Firebase Storage bucket to eliminate base64 fallback bloat.
   - *Employee App impact:* Coordinate `settings` schema and `chats/{uid}` `unreadCount` field naming with `dotshot_attendance`.

### Phase 3 – Medium Priority (Performance, Architecture & Testing)
1. **Consolidate Firestore Listeners:** Share `employees`, `leaves`, `adminLeaves`, and `attendance` streams across repositories instead of opening 17+ separate listeners.
2. **Add Pagination & Batch Chunking:** Bound `eod_reports`, `leave_requests`, `tasks`, `users` queries with `.orderBy()` + `.limit()`; chunk all `WriteBatch` operations at ≤450 ops.
3. **Reduce `toFirestore()` Field Bloat:** Stop writing 9 duplicate photo keys & 4 duplicate name keys once coordinated with Employee App (keep multi-key reads during transition).
4. **Add Missing Automated Tests:** Unit/widget tests for Auth error handling, `AttendanceRecord` TZ/hours math, `updateAttendanceTimes()`, `processLeaveDecision()`, `EmployeesScreen` `uid` usage, and Firestore Security Rules emulator tests. Fix stale `scratch/test_cloud_functions.js`.
5. **Refactor Oversized Files:** Break `attendance_screen.dart` (2,791 lines), `attendance_chart.dart`, `recent_activity_card.dart`, and `notification_repository.dart` into focused modules. Bundle `Manrope`/`Inter` font files locally for offline/low-end Android reliability.

### Phase 4 – Low Priority (Cleanup & Polish)
1. Remove unused packages (`csv`, `share_plus`, `http`), pin `file_saver`, and remove dead classes (`ResponsiveLayout`, `NotificationPermissionHandler`, `SkeletonLoader`, `UserAvatar`).
2. Extract shared `generateInitials()` and `_isExcludedRaw()` helpers; replace 207 raw `debugPrint()` calls with a `kDebugMode`-guarded logger.
3. Reuse `EmployeeAvatar` inside `DesktopSidebar` and `TabletSidebar`; fix dynamic mobile subtitle in `AppHeader`; fix `SearchInput` clear icon state; remove giant bottom `SizedBox` spacers.
4. Update `web/index.html` title/description; migrate `dart:html` usages to `package:web`.
5. Create `PROJECT_CONTEXT.md` documenting the **actual** `ChangeNotifier` architecture, shared Firestore schema contract with `dotshot_attendance`, and role/auth rules (avoiding confusion with GetX).
6. Add `Change Password` UI in `ProfileScreen` (with re-authentication) and align `AppColors` tokens with brand guidelines if `#090A0F` / `#131620` / `#FF6508` is strictly required.

---

**Awaiting your approval before making any code changes.**
