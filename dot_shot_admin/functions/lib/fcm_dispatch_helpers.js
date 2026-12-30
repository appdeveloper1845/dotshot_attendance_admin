/**
 * Pure backend helper module for hardened FCM dispatch & deduplication.
 */

const ALLOWED_NOTIFICATION_TYPES = new Set([
  "attendance",
  "break",
  "leave",
  "eod",
  "task",
  "profile",
  "login",
  "logout",
  "user",
  "system",
  "check_in",
  "check_out",
  "break_started",
  "work_resumed",
  "task_added",
  "task_updated",
  "leave_request",
  "leave_request_updated",
  "eod_updated",
  "eod_sent",
  "profile_updated",
  "face_registration",
  "signup",
]);

const STALE_TOKEN_ERROR_CODES = new Set([
  "messaging/invalid-registration-token",
  "messaging/registration-token-not-registered",
]);

function isValidNotificationType(type) {
  if (typeof type !== "string") return false;
  return ALLOWED_NOTIFICATION_TYPES.has(type.trim().toLowerCase());
}

function isValidFcmToken(token) {
  return typeof token === "string" && token.trim().length > 10;
}

function isStaleTokenError(errorCode) {
  return typeof errorCode === "string" && STALE_TOKEN_ERROR_CODES.has(errorCode);
}

function collectUniqueValidTokens(rawTokens) {
  const unique = new Set();
  if (!Array.isArray(rawTokens)) return [];
  for (const t of rawTokens) {
    if (isValidFcmToken(t)) {
      unique.add(t.trim());
    }
  }
  return Array.from(unique);
}

function shouldDispatchNotification(notificationId, dispatchedState) {
  if (!notificationId || typeof notificationId !== "string") return false;
  if (!notificationId.trim()) return false;
  if (!dispatchedState) return true;
  if (typeof dispatchedState.has === "function") {
    return !dispatchedState.has(notificationId.trim());
  }
  if (typeof dispatchedState === "object") {
    if (dispatchedState.fcmDispatchedAt) return false;
    const status = String(dispatchedState.fcmDispatchStatus || "").toLowerCase().trim();
    if (status === "sending" || status === "sent") return false;
  }
  return true;
}

function canClaimDispatch(notificationId, docData) {
  return shouldDispatchNotification(notificationId, docData);
}

function isAuthorizedLeaveReviewer(role) {
  if (typeof role !== "string") return false;
  const clean = role.trim().toLowerCase();
  return clean === "admin" || clean === "manager";
}

function canReviewLeave({ callerUid, callerRole, targetUid }) {
  if (!isAuthorizedLeaveReviewer(callerRole)) {
    return { allowed: false, reason: "Only admin or manager accounts can approve or reject leave requests." };
  }
  const cleanRole = String(callerRole).trim().toLowerCase();
  if (targetUid && callerUid && String(targetUid).trim() === String(callerUid).trim() && cleanRole !== "admin") {
    return { allowed: false, reason: "Managers cannot approve or reject their own leave request." };
  }
  return { allowed: true };
}

module.exports = {
  ALLOWED_NOTIFICATION_TYPES,
  STALE_TOKEN_ERROR_CODES,
  isValidNotificationType,
  isValidFcmToken,
  isStaleTokenError,
  collectUniqueValidTokens,
  shouldDispatchNotification,
  canClaimDispatch,
  isAuthorizedLeaveReviewer,
  canReviewLeave,
};
