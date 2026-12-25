const functions = require("firebase-functions");
const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp();
}

/**
 * Helper to calculate IST (Indian Standard Time: UTC+5:30) date key 'YYYY-MM-DD'.
 */
function getIstDateKey(dateObj) {
  const d = dateObj || new Date();
  const istOffset = 5.5 * 60 * 60 * 1000;
  const istDate = new Date(d.getTime() + istOffset);
  const y = istDate.getUTCFullYear();
  const m = String(istDate.getUTCMonth() + 1).padStart(2, "0");
  const day = String(istDate.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

/**
 * Format timestamp or Date into IST 'hh:mm AM/PM'.
 */
function formatIstTime(timestampOrDate) {
  if (!timestampOrDate) return "";
  let date;
  if (timestampOrDate.toDate && typeof timestampOrDate.toDate === "function") {
    date = timestampOrDate.toDate();
  } else if (timestampOrDate instanceof Date) {
    date = timestampOrDate;
  } else if (typeof timestampOrDate === "number" || typeof timestampOrDate === "string") {
    date = new Date(timestampOrDate);
  } else {
    return "";
  }

  const istOffset = 5.5 * 60 * 60 * 1000;
  const istDate = new Date(date.getTime() + istOffset);
  let hours = istDate.getUTCHours();
  const minutes = String(istDate.getUTCMinutes()).padStart(2, "0");
  const ampm = hours >= 12 ? "PM" : "AM";
  hours = hours % 12;
  hours = hours ? hours : 12;
  return `${String(hours).padStart(2, "0")}:${minutes} ${ampm}`;
}

/**
 * Excluded Employee IDs that must NEVER generate or receive administrative notifications.
 */
const EXCLUDED_EMPLOYEE_IDS = new Set(["DDRP145", "DDUS111"]);
const EXCLUDED_EMPLOYEE_NAMES = new Set([]);

/**
 * Checks if an employee ID, UID, or notification payload matches an excluded employee.
 */
function isExcludedEmployee(empId, userId, ...extraTexts) {
  if (empId && EXCLUDED_EMPLOYEE_IDS.has(String(empId).trim().toUpperCase())) return true;
  if (userId && EXCLUDED_EMPLOYEE_IDS.has(String(userId).trim().toUpperCase())) return true;
  for (const text of extraTexts) {
    if (text) {
      const upper = String(text).toUpperCase();
      for (const id of EXCLUDED_EMPLOYEE_IDS) {
        if (upper.includes(id)) return true;
      }
      for (const name of EXCLUDED_EMPLOYEE_NAMES) {
        if (upper.includes(name)) return true;
      }
    }
  }
  return false;
}

/**
 * Validates that a user record represents an active, non-admin employee account.
 * Rejects inactive, disabled, deactivated, deleted, or suspended accounts.
 */
function isUserActiveEmployee(userData) {
  if (!userData || typeof userData !== "object") return false;

  // 1. Check role - exclude administrative accounts
  const role = String(userData.role || userData.userRole || "").toLowerCase().trim();
  if (role === "admin" || role === "super_admin" || role === "administrator") {
    return false;
  }

  // 2. Check disabled / deactivated booleans
  if (
    userData.disabled === true ||
    userData.isActive === false ||
    userData.deactivated === true ||
    userData.isDeactivated === true ||
    userData.isDeleted === true
  ) {
    return false;
  }

  // 3. Check status string
  const status = String(userData.status || userData.userStatus || "active").toLowerCase().trim();
  if (
    status === "inactive" ||
    status === "disabled" ||
    status === "deactivated" ||
    status === "suspended" ||
    status === "blocked"
  ) {
    return false;
  }

  return true;
}

/**
 * Helper to record a permanent notification into Firestore `admin_notifications` collection
 * using deterministic/idempotent document IDs to prevent duplicates.
 */
async function recordAdminNotification({
  docId,
  type,
  eventType,
  title,
  message,
  userId,
  employeeId,
  employeeName,
  employeeEmail,
  profileImageUrl,
  targetPage,
  dateKey,
  metadata,
}) {
  if (isExcludedEmployee(employeeId, userId, docId, title, message)) {
    console.log(`[NOTIF-SYNC] Skipped excluded employee notification (${employeeId || userId}): ${docId}`);
    return;
  }

  const db = admin.firestore();
  const notifRef = db.collection("admin_notifications").doc(docId);

  const payload = {
    notificationId: docId,
    type: String(type || "system"),
    eventType: String(eventType || type || "system"),
    title: String(title).trim(),
    message: String(message).trim(),
    description: String(message).trim(),
    userId: String(userId || ""),
    employeeId: String(employeeId || ""),
    employeeName: String(employeeName || "Employee"),
    employeeEmail: String(employeeEmail || ""),
    profileImageUrl: profileImageUrl || null,
    targetPage: String(targetPage || type || "attendance"),
    isRead: false,
    read: false,
    dateKey: dateKey || getIstDateKey(),
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    ...(metadata ? { metadata } : {}),
  };

  await notifRef.set(payload, { merge: true });
  console.log(`[NOTIF-SYNC] Saved admin notification [${type}/${eventType}] doc: ${docId}`);
}

/**
 * Cloud Function triggered whenever a new administrative notification is recorded in Firestore.
 * Dispatches high-priority background FCM push notifications to all registered admin devices.
 */
exports.sendAdminNotification = functions.firestore
  .document("admin_notifications/{notificationId}")
  .onCreate(async (snap, context) => {
    const notificationId = context.params.notificationId;
    const data = snap.data();

    if (!data) {
      console.log(`[FCM] Notification ${notificationId} has empty data. Aborting.`);
      return null;
    }

    const title = data.title || "Admin Notification";
    const message = data.message || data.description || "New update in Attendance System";
    const type = data.type || "system";
    const eventType = data.eventType || type;
    const targetPage = data.targetPage || type;
    const userId = data.userId || "";
    const employeeId = data.employeeId || "";
    const employeeName = data.employeeName || "";

    if (isExcludedEmployee(employeeId, userId, notificationId, title, message)) {
      console.log(`[FCM] Notification ${notificationId} belongs to excluded employee (${employeeId || userId}). Skipping FCM dispatch.`);
      return null;
    }

    console.log(`[FCM] Processing new admin notification: [${type}/${eventType}] "${title}" (ID: ${notificationId})`);

    const db = admin.firestore();
    const tokenSet = new Set();
    const tokenDocRefs = new Map(); // token -> DocumentReference for cleanup

    try {
      // 1. Collect tokens from `admin_tokens` collection
      const adminTokensSnap = await db.collection("admin_tokens").get();
      for (const doc of adminTokensSnap.docs) {
        const tokenVal = doc.data().token;
        if (tokenVal && typeof tokenVal === "string" && tokenVal.trim().length > 10) {
          tokenSet.add(tokenVal.trim());
          tokenDocRefs.set(tokenVal.trim(), doc.ref);
        }
      }

      // 2. Collect tokens from `admin_users/{adminUid}/fcm_tokens` subcollections
      const adminUsersSnap = await db.collection("admin_users").get();
      for (const userDoc of adminUsersSnap.docs) {
        const tokensSnap = await userDoc.ref.collection("fcm_tokens").get();
        for (const tDoc of tokensSnap.docs) {
          const tVal = tDoc.data().token;
          if (tVal && typeof tVal === "string" && tVal.trim().length > 10) {
            tokenSet.add(tVal.trim());
            tokenDocRefs.set(tVal.trim(), tDoc.ref);
          }
        }
      }

      // 3. Collect tokens from `users` collection where role is 'admin' or 'manager'
      const usersSnap = await db.collection("users").where("role", "in", ["admin", "manager"]).get();
      for (const uDoc of usersSnap.docs) {
        const uData = uDoc.data();
        if (uData.fcmToken && typeof uData.fcmToken === "string") {
          tokenSet.add(uData.fcmToken.trim());
        }
        if (Array.isArray(uData.fcmTokens)) {
          for (const tok of uData.fcmTokens) {
            if (tok && typeof tok === "string") {
              tokenSet.add(tok.trim());
            }
          }
        }
      }

      const tokens = Array.from(tokenSet);

      if (tokens.length === 0) {
        console.log(`[FCM] No registered Admin FCM tokens found for notification: ${notificationId}. Ensure admin device is logged in.`);
        return null;
      }

      console.log(`[FCM] Found ${tokens.length} unique Admin tokens. Dispatching multicast message.`);

      // Construct Multicast FCM Payload
      const payload = {
        tokens: tokens,
        notification: {
          title: title,
          body: message,
        },
        data: {
          notificationId: String(notificationId),
          type: String(type),
          eventType: String(eventType),
          targetPage: String(targetPage),
          userId: String(userId),
          employeeId: String(employeeId),
          employeeName: String(employeeName),
          click_action: "FLUTTER_NOTIFICATION_CLICK",
        },
        android: {
          priority: "high",
          ttl: 86400000,
          notification: {
            channelId: "admin_notifications",
            sound: "default",
            priority: "max",
            defaultSound: true,
            defaultVibrateTimings: true,
            visibility: "public",
            clickAction: "FLUTTER_NOTIFICATION_CLICK",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              badge: 1,
              contentAvailable: true,
            },
          },
        },
        webpush: {
          notification: {
            title: title,
            body: message,
            icon: "/favicon.png",
            badge: "/favicon.png",
            tag: notificationId,
          },
          fcmOptions: {
            link: `/?targetPage=${encodeURIComponent(targetPage)}`,
          },
        },
      };

      // Send via Firebase Admin SDK
      const response = await admin.messaging().sendEachForMulticast(payload);

      console.log(`[FCM] Send result for ${notificationId}: ${response.successCount} succeeded, ${response.failureCount} failed.`);

      // Clean up invalid / unregistered tokens automatically
      if (response.failureCount > 0) {
        const cleanupPromises = [];
        response.responses.forEach((resp, idx) => {
          if (!resp.success) {
            const errCode = resp.error ? resp.error.code : "unknown";
            const failedToken = tokens[idx];
            console.warn(`[FCM] Failed to send to token index ${idx} (${errCode})`);

            if (
              errCode === "messaging/invalid-registration-token" ||
              errCode === "messaging/registration-token-not-registered"
            ) {
              const docRef = tokenDocRefs.get(failedToken);
              if (docRef) {
                console.log(`[FCM] Cleaning up stale token from Firestore.`);
                cleanupPromises.push(docRef.delete().catch(() => { }));
              }
            }
          }
        });
        await Promise.all(cleanupPromises);
      }

      return null;
    } catch (error) {
      console.error(`[FCM] Critical error during FCM dispatch for ${notificationId}:`, error);
      return null;
    }
  });

/**
 * Cloud Function triggered whenever a user notification is created in `users/{userId}/notifications/{notificationId}`.
 * Dispatches push notifications directly to the targeted employee's devices.
 */
exports.sendUserNotification = functions.firestore
  .document("users/{userId}/notifications/{notificationId}")
  .onCreate(async (snap, context) => {
    const { userId, notificationId } = context.params;
    const data = snap.data();

    if (!data) {
      console.log(`[FCM] User notification ${notificationId} for ${userId} is empty. Aborting.`);
      return null;
    }

    const title = data.title || "Attendance Notification";
    const message = data.message || data.body || "New update regarding your attendance or task";
    const type = data.type || "system";
    const targetPage = data.targetPage || (data.data && data.data.targetPage) || type;

    console.log(`[FCM] Processing user notification for ${userId}: [${type}] "${title}" (ID: ${notificationId})`);

    const db = admin.firestore();
    const tokenSet = new Set();
    const tokenDocRefs = new Map();

    try {
      // 1. Fetch user document for fcmToken / fcmTokens
      const userDoc = await db.collection("users").doc(userId).get();
      if (userDoc.exists) {
        const uData = userDoc.data();
        if (uData.fcmToken && typeof uData.fcmToken === "string" && uData.fcmToken.trim().length > 10) {
          tokenSet.add(uData.fcmToken.trim());
        }
        if (Array.isArray(uData.fcmTokens)) {
          for (const tok of uData.fcmTokens) {
            if (tok && typeof tok === "string" && tok.trim().length > 10) {
              tokenSet.add(tok.trim());
            }
          }
        }
      }

      // 2. Fetch from users/{userId}/fcm_tokens subcollection
      const userTokensSnap = await db.collection("users").doc(userId).collection("fcm_tokens").get();
      for (const tDoc of userTokensSnap.docs) {
        const tVal = tDoc.data().token;
        if (tVal && typeof tVal === "string" && tVal.trim().length > 10) {
          tokenSet.add(tVal.trim());
          tokenDocRefs.set(tVal.trim(), tDoc.ref);
        }
      }

      const tokens = Array.from(tokenSet);
      if (tokens.length === 0) {
        console.log(`[FCM] No active device tokens found for user ${userId}.`);
        return null;
      }

      console.log(`[FCM] Found ${tokens.length} tokens for user ${userId}. Dispatching multicast push.`);

      const payload = {
        tokens: tokens,
        notification: {
          title: title,
          body: message,
        },
        data: {
          notificationId: String(notificationId),
          type: String(type),
          targetPage: String(targetPage),
          userId: String(userId),
          click_action: "FLUTTER_NOTIFICATION_CLICK",
          ...(data.data ? Object.fromEntries(Object.entries(data.data).map(([k, v]) => [k, String(v)])) : {}),
        },
        android: {
          priority: "high",
          ttl: 86400000,
          notification: {
            channelId: "attendance_notifications",
            sound: "default",
            priority: "max",
            defaultSound: true,
            defaultVibrateTimings: true,
            visibility: "public",
            clickAction: "FLUTTER_NOTIFICATION_CLICK",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              badge: 1,
              contentAvailable: true,
            },
          },
        },
        webpush: {
          notification: {
            title: title,
            body: message,
            icon: "/favicon.png",
            badge: "/favicon.png",
            tag: notificationId,
          },
        },
      };

      const response = await admin.messaging().sendEachForMulticast(payload);
      console.log(`[FCM] User notification result for ${notificationId}: ${response.successCount} succeeded, ${response.failureCount} failed.`);

      // Clean up invalid tokens
      if (response.failureCount > 0) {
        const cleanupPromises = [];
        response.responses.forEach((resp, idx) => {
          if (!resp.success) {
            const errCode = resp.error ? resp.error.code : "unknown";
            const failedToken = tokens[idx];
            if (
              errCode === "messaging/invalid-registration-token" ||
              errCode === "messaging/registration-token-not-registered"
            ) {
              const docRef = tokenDocRefs.get(failedToken);
              if (docRef) cleanupPromises.push(docRef.delete().catch(() => { }));
            }
          }
        });
        await Promise.all(cleanupPromises);
      }

      return null;
    } catch (error) {
      console.error(`[FCM] Error dispatching user notification for ${userId}:`, error);
      return null;
    }
  });

/**
 * 1. Attendance Activity Trigger (Check-In, Check-Out, Break Start, Break End)
 * Runs on `attendance/{attendanceId}.onWrite`
 */
exports.onAttendanceWritten = functions.firestore
  .document("attendance/{attendanceId}")
  .onWrite(async (change, context) => {
    if (!change.after.exists) return null; // Ignore document deletion
    const data = change.after.data();
    const previous = change.before.exists ? change.before.data() : null;
    const docId = context.params.attendanceId;

    const date = data.date || getIstDateKey();
    const userId = data.uid || data.userId || "";
    const employeeId = data.employeeId || data.empId || "";
    const userKey = userId || employeeId || docId;
    const employeeName = data.employeeName || data.name || "Employee";
    const photoUrl = data.photoUrl || data.profileImage || null;

    if (isExcludedEmployee(employeeId, userId, docId, employeeName)) {
      console.log(`[NOTIF-SYNC] Skipped excluded employee in attendance trigger: ${docId}`);
      return null;
    }

    // A. Check-In Event
    const checkIn = data.checkInTime || data.checkIn || data.inTime || data.check_in_time;
    const prevCheckIn = previous ? (previous.checkInTime || previous.checkIn || previous.inTime || previous.check_in_time) : null;
    if (checkIn && !prevCheckIn) {
      const isLate = data.isLate === true || String(data.status || "").toUpperCase() === "HALF DAY";
      const timeStr = formatIstTime(checkIn);
      const eventKey = `attendance_in_${date}_${userKey}`;

      await recordAdminNotification({
        docId: eventKey,
        type: "attendance",
        eventType: "check_in",
        title: isLate ? "Late Check-In Alert" : `${employeeName} Checked In`,
        message: `${employeeName} checked in for ${date}${timeStr ? ` at ${timeStr}` : ""}${isLate ? " (Late Arrival)" : ""}.`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "attendance",
        dateKey: date,
        metadata: { date, action: "check_in", isLate: Boolean(isLate), status: data.status || "Working" },
      });
    }

    // B. Check-Out Event
    const checkOut = data.checkOutTime || data.checkOut || data.outTime || data.check_out_time;
    const prevCheckOut = previous ? (previous.checkOutTime || previous.checkOut || previous.outTime || previous.check_out_time) : null;
    if (checkOut && !prevCheckOut) {
      const timeStr = formatIstTime(checkOut);
      const eventKey = `attendance_out_${date}_${userKey}`;

      await recordAdminNotification({
        docId: eventKey,
        type: "attendance",
        eventType: "check_out",
        title: `${employeeName} Checked Out`,
        message: `${employeeName} checked out for ${date}${timeStr ? ` at ${timeStr}` : ""}.`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "attendance",
        dateKey: date,
        metadata: { date, action: "check_out", status: data.status || "Checked Out" },
      });
    }

    // C. Break Start Event
    const isOnBreak = data.isOnBreak === true || data.is_on_break === true;
    const prevIsOnBreak = previous ? (previous.isOnBreak === true || previous.is_on_break === true) : false;
    let breakStart = data.breakStartTime || data.lastBreakStart || data.breakStart;
    if (!breakStart && Array.isArray(data.breaks) && data.breaks.length > 0) {
      const lastB = data.breaks[data.breaks.length - 1];
      if (lastB && lastB.startTime) breakStart = lastB.startTime;
    }

    if (isOnBreak && !prevIsOnBreak && breakStart) {
      const breakClean = typeof breakStart === "object" && breakStart.toMillis ? breakStart.toMillis() : Date.now();
      const timeStr = formatIstTime(breakStart);
      const eventKey = `break_start_${date}_${userKey}_${breakClean}`;

      await recordAdminNotification({
        docId: eventKey,
        type: "break",
        eventType: "break_start",
        title: `${employeeName} On Break`,
        message: `${employeeName} started a break (${date}${timeStr ? ` at ${timeStr}` : ""}).`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "attendance",
        dateKey: date,
        metadata: { date, action: "break_start", status: "On Break" },
      });
    }

    // D. Break End Event
    let breakEnd = data.breakEndTime || data.resumeTime || data.resumedAt || data.breakEnd;
    if (!breakEnd && Array.isArray(data.breaks) && data.breaks.length > 0) {
      const lastB = data.breaks[data.breaks.length - 1];
      if (lastB && lastB.endTime) breakEnd = lastB.endTime;
    }

    if (!isOnBreak && prevIsOnBreak && breakEnd) {
      const breakClean = typeof breakEnd === "object" && breakEnd.toMillis ? breakEnd.toMillis() : Date.now();
      const timeStr = formatIstTime(breakEnd);
      const eventKey = `break_end_${date}_${userKey}_${breakClean}`;

      await recordAdminNotification({
        docId: eventKey,
        type: "break",
        eventType: "break_end",
        title: `${employeeName} Resumed Work`,
        message: `${employeeName} ended break and resumed work (${date}${timeStr ? ` at ${timeStr}` : ""}).`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "attendance",
        dateKey: date,
        metadata: { date, action: "break_end", status: "Working" },
      });
    }

    return null;
  });

/**
 * 2. Leave Request Activity Trigger (Leave Submitted, Approved, Rejected)
 * Runs on `leave_requests/{requestId}.onWrite`
 */
exports.onLeaveRequestWritten = functions.firestore
  .document("leave_requests/{requestId}")
  .onWrite(async (change, context) => {
    if (!change.after.exists) return null;
    const data = change.after.data();
    const previous = change.before.exists ? change.before.data() : null;
    const requestId = context.params.requestId;

    const userId = data.userId || data.uid || "";
    const employeeId = data.employeeId || data.empId || "";
    const employeeName = data.employeeName || data.name || "Employee";
    const photoUrl = data.photoUrl || null;
    const leaveType = data.leaveType || data.type || "Leave";

    if (isExcludedEmployee(employeeId, userId, requestId, employeeName)) {
      console.log(`[NOTIF-SYNC] Skipped excluded employee in leave trigger: ${requestId}`);
      return null;
    }
    const status = String(data.status || "").toLowerCase().trim();
    const prevStatus = previous ? String(previous.status || "").toLowerCase().trim() : "";

    const startDate = data.startDate || data.date || "";
    const endDate = data.endDate || startDate;
    const dateRange = startDate && endDate && startDate !== endDate
      ? ` (${startDate} – ${endDate})`
      : (startDate ? ` (${startDate})` : "");

    // A. New Leave Request (Submitted by employee)
    // ONLY when document is newly created with status 'pending'
    if (!previous && status === "pending") {
      const eventKey = `leave_req_${requestId}`;
      await recordAdminNotification({
        docId: eventKey,
        type: "leave",
        eventType: "leave_request",
        title: `New Leave Request: ${employeeName}`,
        message: `${employeeName} submitted a ${leaveType} request${dateRange}.`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "leave_requests",
        dateKey: getIstDateKey(),
        metadata: { leaveId: requestId, leaveType, status: "pending" },
      });
      return null;
    }

    // B. Leave Approved / Rejected
    // STRICT CONDITION: Previous status MUST have been explicitly 'pending' AND new status is 'approved' or 'rejected'.
    // Must NOT trigger if previous status was not pending (e.g. historical records, already approved/rejected docs, or unrelated field updates).
    if (previous && prevStatus === "pending") {
      if (status === "approved" || status === "rejected") {
        const eventKey = `leave_status_${requestId}_${status}`;
        const statusLabel = status === "approved" ? "Approved" : "Rejected";
        await recordAdminNotification({
          docId: eventKey,
          type: "leave",
          eventType: status === "approved" ? "leave_approved" : "leave_rejected",
          title: `Leave ${statusLabel}: ${employeeName}`,
          message: `${employeeName}'s ${leaveType} request was ${statusLabel.toLowerCase()}${dateRange}.`,
          userId,
          employeeId,
          employeeName,
          profileImageUrl: photoUrl,
          targetPage: "leave_requests",
          dateKey: getIstDateKey(),
          metadata: { leaveId: requestId, leaveType, status, actionBy: data.actionBy || "Admin" },
        });

        // Also notify the employee so sendUserNotification triggers an FCM push to their device
        if (userId) {
          const db = admin.firestore();
          await db
            .collection("users")
            .doc(userId)
            .collection("notifications")
            .doc(`user_leave_${requestId}_${status}`)
            .set({
              title: `Leave ${statusLabel}`,
              message: `Your ${leaveType} request has been ${statusLabel.toLowerCase()}${dateRange}.`,
              type: "leave",
              targetPage: "leave_requests",
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
              isRead: false,
              metadata: { leaveId: requestId, leaveType, status },
            }, { merge: true });
        }
        return null;
      }
    }

    return null;
  });

/**
 * 3. EOD Report Activity Trigger (EOD Submitted, Updated)
 * Runs on `eod_reports/{reportId}.onWrite`
 */
exports.onEodReportWritten = functions.firestore
  .document("eod_reports/{reportId}")
  .onWrite(async (change, context) => {
    if (!change.after.exists) return null;
    const data = change.after.data();
    const previous = change.before.exists ? change.before.data() : null;
    const reportId = context.params.reportId;

    const userId = data.uid || data.userId || "";
    const employeeId = data.employeeId || data.empId || "";
    const employeeName = data.employeeName || "Employee";
    const photoUrl = data.photoUrl || null;
    const date = data.date || getIstDateKey();

    if (isExcludedEmployee(employeeId, userId, reportId, employeeName)) {
      console.log(`[NOTIF-SYNC] Skipped excluded employee in EOD trigger: ${reportId}`);
      return null;
    }

    if (!previous) {
      // A. EOD Submitted
      const eventKey = `eod_${reportId}`;
      await recordAdminNotification({
        docId: eventKey,
        type: "eod",
        eventType: "eod_submit",
        title: `EOD Report: ${employeeName}`,
        message: `${employeeName} submitted their End-of-Day report for ${date}.`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "eod_reports",
        dateKey: date,
        metadata: { reportId, date, hoursWorked: data.hoursWorked || "" },
      });
    } else {
      // B. EOD Updated
      const timeClean = Date.now();
      const eventKey = `eod_update_${reportId}_${timeClean}`;
      await recordAdminNotification({
        docId: eventKey,
        type: "eod",
        eventType: "eod_update",
        title: `EOD Report Updated: ${employeeName}`,
        message: `${employeeName} updated their End-of-Day report for ${date}.`,
        userId,
        employeeId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "eod_reports",
        dateKey: date,
        metadata: { reportId, date },
      });
    }

    return null;
  });

/**
 * 4. Tasks Activity Trigger (Task Created, Task Completed, Task In Progress)
 * Runs on `tasks/{taskId}.onWrite`
 */
exports.onTaskWritten = functions.firestore
  .document("tasks/{taskId}")
  .onWrite(async (change, context) => {
    if (!change.after.exists) return null;
    const data = change.after.data();
    const previous = change.before.exists ? change.before.data() : null;
    const taskId = context.params.taskId;

    const title = data.title || "Task";
    const assignedUid = data.assignedToUid || data.assignedTo || "";
    const assignedEmpId = data.assignedEmployeeId || data.assignedEmpId || "";
    const assignedName = data.assignedEmployeeName || data.assignedToName || "Team Member";
    const photoUrl = data.photoUrl || null;
    const status = String(data.status || "pending").toLowerCase();

    if (isExcludedEmployee(assignedEmpId, assignedUid, taskId, assignedName)) {
      console.log(`[NOTIF-SYNC] Skipped excluded employee in task trigger: ${taskId}`);
      return null;
    }
    const prevStatus = previous ? String(previous.status || "").toLowerCase() : "";

    // A. Task Creation
    if (!previous) {
      const eventKey = `task_created_${taskId}`;
      await recordAdminNotification({
        docId: eventKey,
        type: "task",
        eventType: "task_create",
        title: `Task Assigned: ${assignedName}`,
        message: `"${title}" was assigned to ${assignedName}.`,
        userId: assignedUid,
        employeeId: assignedEmpId,
        employeeName: assignedName,
        profileImageUrl: photoUrl,
        targetPage: "tasks",
        metadata: { taskId, taskTitle: title, status: data.status || "Pending" },
      });
    } else if (status !== prevStatus && status && status !== "pending") {
      // B. Task Status Updates (Completed, In Progress, etc.)
      const statusClean = status.replace(/\s+/g, "_");
      const eventKey = `task_status_${taskId}_${statusClean}`;

      let notifTitle = `Task Updated: ${assignedName}`;
      let notifBody = `"${title}" status changed to ${status}.`;

      if (status === "completed") {
        notifTitle = `Task Completed: ${assignedName}`;
        notifBody = `${assignedName} completed "${title}".`;
      } else if (status === "in progress") {
        notifTitle = `Task In Progress: ${assignedName}`;
        notifBody = `${assignedName} started working on "${title}".`;
      }

      await recordAdminNotification({
        docId: eventKey,
        type: "task",
        eventType: "task_update",
        title: notifTitle,
        message: notifBody,
        userId: assignedUid,
        employeeId: assignedEmpId,
        employeeName: assignedName,
        profileImageUrl: photoUrl,
        targetPage: "tasks",
        metadata: { taskId, taskTitle: title, status },
      });
    }

    return null;
  });

/**
 * 5. Users Activity Trigger (Employee Enrollment, Profile Updated, Login, Logout)
 * Runs on `users/{userId}.onWrite`
 */
exports.onUserWritten = functions.firestore
  .document("users/{userId}")
  .onWrite(async (change, context) => {
    if (!change.after.exists) return null;
    const data = change.after.data();
    const previous = change.before.exists ? change.before.data() : null;
    const userId = context.params.userId;
    const employeeName = data.employeeName || data.Username || data.username || data.name || "Employee";
    const empId = data.empId || data.employeeId || "";
    const photoUrl = data.photoUrl || data.profileImage || null;

    // Filter 1: Exclude specific employee IDs
    if (isExcludedEmployee(empId, userId, employeeName)) {
      console.log(`[NOTIF-SYNC] Skipped excluded employee in user trigger: ${userId} (${empId})`);
      return null;
    }

    // Filter 2: Check active employee status (must be valid, active, non-admin)
    if (!isUserActiveEmployee(data)) {
      console.log(`[NOTIF-SYNC] Skipped non-active or admin user in user trigger: ${userId} (${empId})`);
      return null;
    }

    // A. New Employee Profile Created / Enrolled
    if (!previous) {
      const eventKey = `profile_created_${userId}`;
      await recordAdminNotification({
        docId: eventKey,
        type: "profile",
        eventType: "profile_create",
        title: `New Employee Enrolled: ${employeeName}`,
        message: `${employeeName}${empId ? ` (${empId})` : ""} was registered in the employee directory.`,
        userId,
        employeeId: empId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "employees",
        dateKey: getIstDateKey(),
        metadata: { action: "profile_created", empId },
      });
      return null;
    }

    // B. Employee Login Event
    const lastLogin = data.lastLogin || data.lastLoginAt || data.loginTime || data.last_login;
    const prevLogin = previous ? (previous.lastLogin || previous.lastLoginAt || previous.loginTime || previous.last_login) : null;
    if (lastLogin && JSON.stringify(lastLogin) !== JSON.stringify(prevLogin)) {
      const loginClean = typeof lastLogin === "object" && lastLogin.toMillis ? lastLogin.toMillis() : Date.now();
      const timeStr = formatIstTime(lastLogin);
      const eventKey = `login_${userId}_${loginClean}`;

      await recordAdminNotification({
        docId: eventKey,
        type: "login",
        eventType: "login",
        title: `${employeeName} Logged In`,
        message: `${employeeName}${empId ? ` (${empId})` : ""} logged in to the employee portal${timeStr ? ` at ${timeStr}` : ""}.`,
        userId,
        employeeId: empId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "employees",
        dateKey: getIstDateKey(typeof lastLogin === "object" && lastLogin.toDate ? lastLogin.toDate() : new Date()),
        metadata: { action: "login", empId },
      });
    }

    // C. Employee Logout Event (Only on explicit session logout timestamp update)
    const lastLogout = data.lastLogout || data.lastLogoutAt || data.logoutTime || data.last_logout;
    const prevLogout = previous ? (previous.lastLogout || previous.lastLogoutAt || previous.logoutTime || previous.last_logout) : null;
    if (lastLogout && JSON.stringify(lastLogout) !== JSON.stringify(prevLogout)) {
      const logoutClean = typeof lastLogout === "object" && lastLogout.toMillis ? lastLogout.toMillis() : Date.now();
      const timeStr = formatIstTime(lastLogout);
      const eventKey = `logout_${userId}_${logoutClean}`;

      await recordAdminNotification({
        docId: eventKey,
        type: "logout",
        eventType: "logout",
        title: `${employeeName} Logged Out`,
        message: `${employeeName}${empId ? ` (${empId})` : ""} logged out from the employee portal${timeStr ? ` at ${timeStr}` : ""}.`,
        userId,
        employeeId: empId,
        employeeName,
        profileImageUrl: photoUrl,
        targetPage: "employees",
        dateKey: getIstDateKey(typeof lastLogout === "object" && lastLogout.toDate ? lastLogout.toDate() : new Date()),
        metadata: { action: "logout", empId },
      });
    }

    // D. Profile Details Updated
    const updatedAt = data.updatedAt || data.profileUpdatedAt;
    const prevUpdatedAt = previous ? (previous.updatedAt || previous.profileUpdatedAt) : null;
    if (updatedAt && JSON.stringify(updatedAt) !== JSON.stringify(prevUpdatedAt)) {
      // Check if update is NOT just fcmToken or lastLogin/lastLogout
      const isLoginUpdate = JSON.stringify(lastLogin) !== JSON.stringify(prevLogin) || JSON.stringify(lastLogout) !== JSON.stringify(prevLogout);
      if (!isLoginUpdate) {
        const updateClean = typeof updatedAt === "object" && updatedAt.toMillis ? updatedAt.toMillis() : Date.now();
        const eventKey = `profile_updated_${userId}_${updateClean}`;

        await recordAdminNotification({
          docId: eventKey,
          type: "profile",
          eventType: "profile_update",
          title: `${employeeName} Updated Profile`,
          message: `${employeeName}${empId ? ` (${empId})` : ""} updated their employee profile information.`,
          userId,
          employeeId: empId,
          employeeName,
          profileImageUrl: photoUrl,
          targetPage: "employees",
          dateKey: getIstDateKey(),
          metadata: { action: "profile_updated", empId },
        });
      }
    }

    return null;
  });
